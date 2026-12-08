/**
 * Consultas D1 de cuentas y compras (migrations/). Las que van juntas en una
 * ruta se mandan en un solo `db.batch` (una ida y vuelta, en una transacción).
 */

export type Provider = "google" | "apple";
export type Store = "app_store" | "play";
/** Entorno de una compra según la tienda. */
export type StoreEnvironment = "Production" | "Sandbox";

export interface AccountRow {
  id: string;
  provider: Provider;
  sub: string;
  email: string | null;
  name: string | null;
  /** Cifrado con `sealSecret` (`enc1.…`); los guardados antes, en claro. */
  apple_refresh_token: string | null;
  apple_client_id: string | null;
  /** Época de las sesiones (0002); una sesión con otra época no vale. */
  session_epoch: number;
  /** 1 si Apple dejó de reenviar al correo de relevo (0002). */
  email_disabled: number;
  created_at: number;
  updated_at: number;
}

export interface PurchaseRow {
  purchase_key: string;
  account_id: string;
  store: Store;
  product_id: string;
  expires_at: number;
  lookup_id: string;
  /** Última vez que la tienda confirmó la compra (o que se le preguntó). */
  updated_at: number;
  /** `Production` o `Sandbox`; nulo en las guardadas antes de 0002. */
  environment: StoreEnvironment | null;
}

/** Id de cuenta: `acc_` y 32 hex. */
export const ACCOUNT_ID = /^acc_[0-9a-f]{32}$/;

export function newAccountId(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(16));
  return `acc_${Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("")}`;
}

export async function getAccount(db: D1Database, id: string): Promise<AccountRow | null> {
  return db.prepare("SELECT * FROM accounts WHERE id = ?").bind(id).first<AccountRow>();
}

export interface IdentityInput {
  provider: Provider;
  sub: string;
  email: string | null;
  name: string | null;
}

export interface AccountWithPurchases {
  account: AccountRow;
  purchases: PurchaseRow[];
}

const UPSERT_SQL = `INSERT INTO accounts (id, provider, sub, email, name, created_at, updated_at)
   VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?6)
   ON CONFLICT (provider, sub) DO UPDATE SET
     email = COALESCE(excluded.email, accounts.email),
     name = COALESCE(excluded.name, accounts.name),
     updated_at = excluded.updated_at
   RETURNING *`;

const PURCHASES_SQL = "SELECT * FROM purchases WHERE account_id = ? ORDER BY expires_at DESC";

const PURCHASES_BY_IDENTITY_SQL = `SELECT * FROM purchases
   WHERE account_id = (SELECT id FROM accounts WHERE provider = ? AND sub = ?)
   ORDER BY expires_at DESC`;

function upsertStatement(db: D1Database, identity: IdentityInput, now: number): D1PreparedStatement {
  return db
    .prepare(UPSERT_SQL)
    .bind(newAccountId(), identity.provider, identity.sub, identity.email, identity.name, now);
}

/**
 * Crea la cuenta de [identity] o la actualiza. El correo y el nombre nuevos
 * solo reemplazan los guardados si llegan (Apple manda el nombre una vez).
 */
export async function upsertAccount(
  db: D1Database,
  identity: IdentityInput,
  now: number,
): Promise<AccountRow> {
  const row = await upsertStatement(db, identity, now).first<AccountRow>();
  if (row === null) throw new Error("upsert sin fila");
  return row;
}

/** El token de Apple (cifrado) a guardar al entrar. */
export interface AppleTokenInput {
  sealed: string;
  clientId: string;
}

/**
 * Al entrar: crea o actualiza la cuenta, guarda el token de Apple si lo hay
 * y lee sus compras, todo en un `batch`.
 */
export async function signInAccount(
  db: D1Database,
  identity: IdentityInput,
  now: number,
  appleToken?: AppleTokenInput,
): Promise<AccountWithPurchases> {
  const statements = [upsertStatement(db, identity, now)];
  if (appleToken !== undefined) {
    statements.push(
      db
        .prepare(
          `UPDATE accounts SET apple_refresh_token = ?, apple_client_id = ?, updated_at = ?
           WHERE provider = ? AND sub = ?`,
        )
        .bind(appleToken.sealed, appleToken.clientId, now, identity.provider, identity.sub),
    );
  }
  statements.push(db.prepare(PURCHASES_BY_IDENTITY_SQL).bind(identity.provider, identity.sub));
  const results = await db.batch(statements);
  const account = (results[0].results as AccountRow[])[0];
  if (account === undefined) throw new Error("upsert sin fila");
  if (appleToken !== undefined) {
    account.apple_refresh_token = appleToken.sealed;
    account.apple_client_id = appleToken.clientId;
  }
  return { account, purchases: results[results.length - 1].results as PurchaseRow[] };
}

/** La cuenta [id] y sus compras en una sola ida y vuelta; nula si no existe. */
export async function accountWithPurchases(
  db: D1Database,
  id: string,
): Promise<AccountWithPurchases | null> {
  const [accounts, purchases] = await db.batch([
    db.prepare("SELECT * FROM accounts WHERE id = ?").bind(id),
    db.prepare(PURCHASES_SQL).bind(id),
  ]);
  const account = (accounts.results as AccountRow[])[0];
  if (account === undefined) return null;
  return { account, purchases: purchases.results as PurchaseRow[] };
}

/** Borra la cuenta y sus compras. */
export async function deleteAccount(db: D1Database, accountId: string): Promise<void> {
  await db.batch([
    db.prepare("DELETE FROM purchases WHERE account_id = ?").bind(accountId),
    db.prepare("DELETE FROM accounts WHERE id = ?").bind(accountId),
  ]);
}

export async function purchasesOf(db: D1Database, accountId: string): Promise<PurchaseRow[]> {
  const { results } = await db.prepare(PURCHASES_SQL).bind(accountId).all<PurchaseRow>();
  return results;
}

/** El dueño de alguna de [keys] que no sea [accountId], o `null`. */
export async function otherOwner(
  db: D1Database,
  keys: readonly string[],
  accountId: string,
): Promise<AccountRow | null> {
  return otherOwnerStatement(db, keys, accountId).first<AccountRow>();
}

function otherOwnerStatement(
  db: D1Database,
  keys: readonly string[],
  accountId: string,
): D1PreparedStatement {
  const marks = keys.map(() => "?").join(", ");
  return db
    .prepare(
      `SELECT a.* FROM purchases p JOIN accounts a ON a.id = p.account_id
       WHERE p.purchase_key IN (${marks}) AND p.account_id <> ? LIMIT 1`,
    )
    .bind(...keys, accountId);
}

export interface PurchaseInput {
  store: Store;
  productId: string;
  expiresAt: number;
  lookupId: string;
  environment?: StoreEnvironment;
}

export interface LinkResult {
  /** Otra cuenta que ya tiene alguna de las claves, o nula. */
  owner: AccountRow | null;
  /** Si se guardaron todas las claves en la cuenta. */
  saved: boolean;
  /** Las compras de la cuenta después de guardar. */
  purchases: PurchaseRow[];
}

/**
 * Guarda [purchase] en la cuenta con cada una de [keys], en un `batch`: si
 * alguna clave ya es de otra cuenta no guarda ninguna y devuelve su dueño.
 */
export async function linkPurchase(
  db: D1Database,
  accountId: string,
  keys: readonly string[],
  purchase: PurchaseInput,
  now: number,
): Promise<LinkResult> {
  const marks = keys.map(() => "?").join(", ");
  const inserts = keys.map((key) =>
    db
      .prepare(
        `INSERT INTO purchases (purchase_key, account_id, store, product_id, expires_at, lookup_id, updated_at, environment)
         SELECT ?, ?, ?, ?, ?, ?, ?, ?
         WHERE NOT EXISTS (
           SELECT 1 FROM purchases WHERE purchase_key IN (${marks}) AND account_id <> ?
         )
         ON CONFLICT (purchase_key) DO UPDATE SET
           store = excluded.store,
           product_id = excluded.product_id,
           expires_at = excluded.expires_at,
           lookup_id = excluded.lookup_id,
           updated_at = excluded.updated_at,
           environment = excluded.environment
         WHERE purchases.account_id = excluded.account_id`,
      )
      .bind(
        key,
        accountId,
        purchase.store,
        purchase.productId,
        purchase.expiresAt,
        purchase.lookupId,
        now,
        purchase.environment ?? null,
        ...keys,
        accountId,
      ),
  );
  const results = await db.batch([
    otherOwnerStatement(db, keys, accountId),
    ...inserts,
    db.prepare(PURCHASES_SQL).bind(accountId),
  ]);
  const owner = (results[0].results as AccountRow[])[0] ?? null;
  const saved = results.slice(1, 1 + keys.length).every((r) => r.meta.changes > 0);
  return { owner, saved, purchases: results[results.length - 1].results as PurchaseRow[] };
}

/** Actualiza las compras de la cuenta consultadas con [lookupId] (sentencia para un `batch`). */
export function updatePurchasesStatement(
  db: D1Database,
  accountId: string,
  lookupId: string,
  purchase: PurchaseInput,
  now: number,
): D1PreparedStatement {
  return db
    .prepare(
      `UPDATE purchases SET product_id = ?, expires_at = ?, updated_at = ?,
         environment = COALESCE(?, environment)
       WHERE account_id = ? AND lookup_id = ?`,
    )
    .bind(purchase.productId, purchase.expiresAt, now, purchase.environment ?? null, accountId, lookupId);
}

/**
 * Marca que se volvió a consultar la tienda; con [expireAt], adelanta además
 * el vencimiento (la tienda ya no reconoce una compra vigente).
 */
export function touchPurchasesStatement(
  db: D1Database,
  accountId: string,
  lookupId: string,
  now: number,
  expireAt?: number,
): D1PreparedStatement {
  return db
    .prepare(
      `UPDATE purchases SET updated_at = ?, expires_at = MIN(expires_at, COALESCE(?, expires_at))
       WHERE account_id = ? AND lookup_id = ?`,
    )
    .bind(now, expireAt ?? null, accountId, lookupId);
}

/**
 * Compras de [store] guardadas con alguno de [ids] como clave o como id de
 * consulta, de cualquier cuenta (avisos de las tiendas).
 */
export async function purchasesByStoreIds(
  db: D1Database,
  store: Store,
  ids: readonly string[],
): Promise<PurchaseRow[]> {
  const marks = ids.map(() => "?").join(", ");
  const { results } = await db
    .prepare(
      `SELECT * FROM purchases
       WHERE store = ? AND (purchase_key IN (${marks}) OR lookup_id IN (${marks}))`,
    )
    .bind(store, ...ids, ...ids)
    .all<PurchaseRow>();
  return results;
}

/** Ejecuta [statements] y relee las compras de la cuenta en el mismo `batch`. */
export async function applyAndReadPurchases(
  db: D1Database,
  accountId: string,
  statements: D1PreparedStatement[],
): Promise<PurchaseRow[]> {
  const results = await db.batch([...statements, db.prepare(PURCHASES_SQL).bind(accountId)]);
  return results[results.length - 1].results as PurchaseRow[];
}

// ── Notificaciones de Sign in with Apple ─────────────────────────────────

/** `account-delete`: borra la cuenta de Apple [sub] y sus compras. `true` si existía. */
export async function deleteAppleAccount(db: D1Database, sub: string): Promise<boolean> {
  const results = await db.batch([
    db
      .prepare(
        "DELETE FROM purchases WHERE account_id IN (SELECT id FROM accounts WHERE provider = 'apple' AND sub = ?)",
      )
      .bind(sub),
    db.prepare("DELETE FROM accounts WHERE provider = 'apple' AND sub = ?").bind(sub),
  ]);
  return results[1].meta.changes > 0;
}

/**
 * `consent-revoked`: cierra todas las sesiones (sube la época) y olvida el
 * token de Apple, que ya no vale. `true` si la cuenta existía.
 */
export async function revokeAppleSessions(db: D1Database, sub: string, now: number): Promise<boolean> {
  const result = await db
    .prepare(
      `UPDATE accounts SET session_epoch = session_epoch + 1, apple_refresh_token = NULL,
         apple_client_id = NULL, updated_at = ?
       WHERE provider = 'apple' AND sub = ?`,
    )
    .bind(now, sub)
    .run();
  return result.meta.changes > 0;
}

/**
 * `email-disabled` / `email-enabled`: marca si Apple reenvía al correo de
 * relevo; al reactivarlo guarda el correo que mande Apple. `true` si existía.
 */
export async function setAppleEmailForwarding(
  db: D1Database,
  sub: string,
  enabled: boolean,
  email: string | null,
  now: number,
): Promise<boolean> {
  const result = await db
    .prepare(
      `UPDATE accounts SET email_disabled = ?, email = COALESCE(?, email), updated_at = ?
       WHERE provider = 'apple' AND sub = ?`,
    )
    .bind(enabled ? 0 : 1, enabled ? email : null, now, sub)
    .run();
  return result.meta.changes > 0;
}

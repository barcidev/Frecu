/** Consultas D1 de cuentas y compras (migrations/0001_accounts.sql). */

export type Provider = "google" | "apple";
export type Store = "app_store" | "play";

export interface AccountRow {
  id: string;
  provider: Provider;
  sub: string;
  email: string | null;
  name: string | null;
  /** Cifrado con `sealSecret` (`enc1.…`); los guardados antes, en claro. */
  apple_refresh_token: string | null;
  apple_client_id: string | null;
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
  updated_at: number;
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

/**
 * Crea la cuenta de [identity] o la actualiza. El correo y el nombre nuevos
 * solo reemplazan los guardados si llegan (Apple manda el nombre una vez).
 */
export async function upsertAccount(
  db: D1Database,
  identity: IdentityInput,
  now: number,
): Promise<AccountRow> {
  const row = await db
    .prepare(
      `INSERT INTO accounts (id, provider, sub, email, name, created_at, updated_at)
       VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?6)
       ON CONFLICT (provider, sub) DO UPDATE SET
         email = COALESCE(excluded.email, accounts.email),
         name = COALESCE(excluded.name, accounts.name),
         updated_at = excluded.updated_at
       RETURNING *`,
    )
    .bind(newAccountId(), identity.provider, identity.sub, identity.email, identity.name, now)
    .first<AccountRow>();
  if (row === null) throw new Error("upsert sin fila");
  return row;
}

export async function setAppleRefreshToken(
  db: D1Database,
  accountId: string,
  token: string,
  clientId: string,
  now: number,
): Promise<void> {
  await db
    .prepare(
      "UPDATE accounts SET apple_refresh_token = ?, apple_client_id = ?, updated_at = ? WHERE id = ?",
    )
    .bind(token, clientId, now, accountId)
    .run();
}

/** Borra la cuenta y sus compras. */
export async function deleteAccount(db: D1Database, accountId: string): Promise<void> {
  await db.batch([
    db.prepare("DELETE FROM purchases WHERE account_id = ?").bind(accountId),
    db.prepare("DELETE FROM accounts WHERE id = ?").bind(accountId),
  ]);
}

export async function purchasesOf(db: D1Database, accountId: string): Promise<PurchaseRow[]> {
  const { results } = await db
    .prepare("SELECT * FROM purchases WHERE account_id = ? ORDER BY expires_at DESC")
    .bind(accountId)
    .all<PurchaseRow>();
  return results;
}

/** El dueño de alguna de [keys] que no sea [accountId], o `null`. */
export async function otherOwner(
  db: D1Database,
  keys: readonly string[],
  accountId: string,
): Promise<AccountRow | null> {
  const marks = keys.map(() => "?").join(", ");
  return db
    .prepare(
      `SELECT a.* FROM purchases p JOIN accounts a ON a.id = p.account_id
       WHERE p.purchase_key IN (${marks}) AND p.account_id <> ? LIMIT 1`,
    )
    .bind(...keys, accountId)
    .first<AccountRow>();
}

export interface PurchaseInput {
  store: Store;
  productId: string;
  expiresAt: number;
  lookupId: string;
}

/**
 * Guarda [purchase] en la cuenta con cada una de [keys]. No pisa claves de
 * otra cuenta: devuelve `false` si alguna ya era ajena (carrera con otro enlace).
 */
export async function savePurchase(
  db: D1Database,
  accountId: string,
  keys: readonly string[],
  purchase: PurchaseInput,
  now: number,
): Promise<boolean> {
  const results = await db.batch(
    keys.map((key) =>
      db
        .prepare(
          `INSERT INTO purchases (purchase_key, account_id, store, product_id, expires_at, lookup_id, updated_at)
           VALUES (?, ?, ?, ?, ?, ?, ?)
           ON CONFLICT (purchase_key) DO UPDATE SET
             store = excluded.store,
             product_id = excluded.product_id,
             expires_at = excluded.expires_at,
             lookup_id = excluded.lookup_id,
             updated_at = excluded.updated_at
           WHERE purchases.account_id = excluded.account_id`,
        )
        .bind(key, accountId, purchase.store, purchase.productId, purchase.expiresAt, purchase.lookupId, now),
    ),
  );
  return results.every((r) => r.meta.changes > 0);
}

/** Actualiza las compras de la cuenta consultadas con [lookupId]. */
export async function updatePurchasesByLookup(
  db: D1Database,
  accountId: string,
  lookupId: string,
  purchase: PurchaseInput,
  now: number,
): Promise<void> {
  await db
    .prepare(
      `UPDATE purchases SET product_id = ?, expires_at = ?, updated_at = ?
       WHERE account_id = ? AND lookup_id = ?`,
    )
    .bind(purchase.productId, purchase.expiresAt, now, accountId, lookupId)
    .run();
}

/** Marca que se volvió a consultar la tienda aunque nada cambiara. */
export async function touchPurchasesByLookup(
  db: D1Database,
  accountId: string,
  lookupId: string,
  now: number,
): Promise<void> {
  await db
    .prepare("UPDATE purchases SET updated_at = ? WHERE account_id = ? AND lookup_id = ?")
    .bind(now, accountId, lookupId)
    .run();
}

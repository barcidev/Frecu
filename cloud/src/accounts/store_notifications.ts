/**
 * Avisos de las tiendas sobre Frecu Pro (docs/cuentas.md):
 *
 * - `POST /store/apple/notifications`: App Store Server Notifications v2
 *   (`{"signedPayload": "<JWS>"}`).
 * - `POST /store/google/notifications`: notificaciones en tiempo real de
 *   Google Play por un envío push de Pub/Sub autenticado: Google firma cada
 *   envío con un token OIDC de la cuenta de servicio `PLAY_RTDN_SERVICE_ACCOUNT`
 *   y con la URL de la ruta como audiencia. Sin secreto compartido.
 *
 * Del aviso solo se toma el id de la compra: su estado se vuelve a pedir a la
 * tienda con su API autenticada. Así un aviso falso no da ni quita Pro, y un
 * reembolso o una cancelación llegan en segundos en vez de esperar a la
 * reconsulta diaria de `GET /account`.
 *
 * Responden 200 aunque la compra no esté ligada a ninguna cuenta (la tienda no
 * tiene que reintentar) y 502 si la tienda no contesta (sí reintenta).
 */
import {
  linkPurchase,
  type PurchaseRow,
  purchasesByStoreIds,
  type Store,
  touchPurchasesStatement,
} from "./db";
import { ApiError, json, readJson, requireConfig, requireString } from "./http";
import { GOOGLE_ISSUERS, GOOGLE_JWKS_URL } from "./google";
import { decodeJwsPayload, JwksUnavailable, JwtError, verifyJwt } from "./jwt";
import type { AccountDeps } from "./routes";
import type { StorePurchase } from "./store";
import { appleIapKey, lookupAppleSubscription } from "./store_apple";
import { googlePlayAccount, lookupGoogleSubscription } from "./store_google";

/**
 * Espera mínima entre dos consultas a la tienda por la misma compra desde un
 * aviso: la ruta de Apple no lleva secreto y no debe servir para gastar la
 * cuota de la API repitiendo un id conocido.
 */
export const NOTIFY_MIN_GAP_MS = 10_000;

/** `POST /store/apple/notifications`. */
export async function appleStoreNotifications(
  request: Request,
  env: Env,
  deps: AccountDeps,
): Promise<Response> {
  const key = appleIapKey(env);
  requireConfig(env.DB !== undefined && key !== undefined);
  const body = await readJson(request);
  const payload = claimsOf(requireString(body.signedPayload, 16_000));
  const data = record(payload.data);
  const type = typeof payload.notificationType === "string" ? payload.notificationType : "?";
  // TEST y avisos sin transacción (o de otra app): nada que actualizar.
  if (data.bundleId !== key!.bundleId || typeof data.signedTransactionInfo !== "string") {
    console.log(`Aviso de App Store ${type}: sin compra de Frecu`);
    return json({});
  }
  const transaction = claimsOf(data.signedTransactionInfo);
  const id = transaction.originalTransactionId;
  if (typeof id !== "string" || id.length === 0) throw new ApiError("bad_request");
  const updated = await refreshPurchase(env, deps, "app_store", id, false, () =>
    lookupAppleSubscription(key!, id, deps.fetch, deps.now()),
  );
  console.log(`Aviso de App Store ${type}: ${updated} cuenta(s) actualizada(s)`);
  return json({});
}

/** `POST /store/google/notifications`. */
export async function googleStoreNotifications(
  request: Request,
  env: Env,
  deps: AccountDeps,
): Promise<Response> {
  const account = googlePlayAccount(env);
  const pusher = env.PLAY_RTDN_SERVICE_ACCOUNT?.trim();
  requireConfig(env.DB !== undefined && account !== undefined && !!pusher);
  await requirePubSubPush(request, pusher!, deps);
  const body = await readJson(request);
  const notification = pubSubData(body);
  if (notification.packageName !== account!.packageName) {
    console.log("Aviso de Google Play de otro paquete: ignorado");
    return json({});
  }
  const sub = record(notification.subscriptionNotification);
  const voided = record(notification.voidedPurchaseNotification);
  const purchaseToken = sub.purchaseToken ?? voided.purchaseToken;
  if (typeof purchaseToken !== "string" || purchaseToken.length === 0) {
    console.log("Aviso de Google Play sin suscripción (prueba u otro tipo)");
    return json({});
  }
  // Con secreto, se consulta aunque el token sea nuevo: una resuscripción o un
  // cambio de plan trae un token nuevo enlazado al de la compra guardada.
  const updated = await refreshPurchase(env, deps, "play", purchaseToken, true, () =>
    lookupGoogleSubscription(account!, purchaseToken, deps.fetch, deps.now()),
  );
  const kind = typeof sub.notificationType === "number" ? `tipo ${sub.notificationType}` : "anulación";
  console.log(`Aviso de Google Play (${kind}): ${updated} cuenta(s) actualizada(s)`);
  return json({});
}

/**
 * Vuelve a consultar en la tienda la compra [id] y la guarda en cada cuenta
 * que ya la tenía. Con [lookupUnknown], consulta también una compra que no
 * está guardada y la liga si enlaza con una que sí. Devuelve cuántas cuentas
 * cambió.
 */
async function refreshPurchase(
  env: Env,
  deps: AccountDeps,
  store: Store,
  id: string,
  lookupUnknown: boolean,
  lookup: () => Promise<StorePurchase>,
): Promise<number> {
  const now = deps.now();
  let rows = await purchasesByStoreIds(env.DB, store, [id]);
  if (rows.length === 0 && !lookupUnknown) return 0;
  if (rows.length > 0 && rows.every((r) => now - r.updated_at < NOTIFY_MIN_GAP_MS)) return 0;
  let fresh: StorePurchase;
  try {
    fresh = await lookup();
  } catch (e) {
    if (!(e instanceof ApiError) || e.code !== "invalid_receipt") throw e;
    // La tienda ya no la reconoce: deja de dar Pro.
    if (rows.length === 0) return 0;
    await env.DB.batch(
      uniqueByAccount(rows).map((r) => touchPurchasesStatement(env.DB, r.account_id, r.lookup_id, now, now)),
    );
    return accountsOf(rows).length;
  }
  if (rows.length === 0) rows = await purchasesByStoreIds(env.DB, store, fresh.keys);
  let updated = 0;
  for (const accountId of accountsOf(rows)) {
    const result = await linkPurchase(env.DB, accountId, fresh.keys, fresh, now);
    if (result.saved) updated += 1;
    else console.warn(`Aviso de ${store}: la compra está en más de una cuenta; no se cambió`);
  }
  return updated;
}

function accountsOf(rows: readonly PurchaseRow[]): string[] {
  return [...new Set(rows.map((r) => r.account_id))];
}

function uniqueByAccount(rows: readonly PurchaseRow[]): PurchaseRow[] {
  const seen = new Set<string>();
  return rows.filter((r) => {
    const k = `${r.account_id}\u0000${r.lookup_id}`;
    if (seen.has(k)) return false;
    seen.add(k);
    return true;
  });
}

/** El contenido de un JWS sin comprobar la firma (el estado lo confirma la API). */
function claimsOf(jws: string): Record<string, unknown> {
  try {
    return decodeJwsPayload(jws);
  } catch {
    throw new ApiError("bad_request");
  }
}

/** El JSON de `message.data` (base64) de un envío push de Pub/Sub. */
function pubSubData(body: Record<string, unknown>): Record<string, unknown> {
  const data = record(body.message).data;
  if (typeof data !== "string" || data.length === 0 || data.length > 8192) {
    throw new ApiError("bad_request");
  }
  try {
    const bytes = Uint8Array.from(atob(data), (c) => c.charCodeAt(0));
    const value: unknown = JSON.parse(new TextDecoder().decode(bytes));
    return record(value);
  } catch {
    throw new ApiError("bad_request");
  }
}

function record(value: unknown): Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value)
    ? (value as Record<string, unknown>)
    : {};
}

/**
 * Exige el token OIDC con que Pub/Sub firma un envío push: emitido por Google,
 * para la URL de esta ruta y de la cuenta de servicio [serviceAccount]. Si no,
 * 401 (Pub/Sub reintenta; un tercero no puede hacerse pasar por Google).
 */
async function requirePubSubPush(request: Request, serviceAccount: string, deps: AccountDeps): Promise<void> {
  const auth = request.headers.get("Authorization") ?? "";
  const token = auth.startsWith("Bearer ") ? auth.slice(7).trim() : "";
  if (token.length === 0) throw new ApiError("invalid_token");
  const url = new URL(request.url);
  let claims: Record<string, unknown>;
  try {
    claims = await verifyJwt(token, {
      jwksUrl: GOOGLE_JWKS_URL,
      issuers: GOOGLE_ISSUERS,
      audiences: [`${url.origin}${url.pathname}`],
      fetch: deps.fetch,
      now: deps.now(),
    });
  } catch (e) {
    if (e instanceof JwksUnavailable) throw new ApiError("store_unavailable");
    if (e instanceof JwtError) throw new ApiError("invalid_token");
    throw e;
  }
  if (claims.email !== serviceAccount || claims.email_verified !== true) {
    throw new ApiError("invalid_token");
  }
}

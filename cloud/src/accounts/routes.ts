/**
 * Rutas de cuentas (docs/cuentas.md): `/auth/google`, `/auth/apple`,
 * `/auth/apple/callback`, `/auth/apple/notifications`, `/account` y
 * `/pro/link`.
 */
import { ipNetwork } from "../ip";
import { ipOf } from "../room_auth";
import {
  appleSigninKey,
  exchangeAppleCode,
  revokeAppleToken,
  verifyAppleIdentityToken,
  verifyAppleNotification,
} from "./apple";
import {
  type AccountRow,
  accountWithPurchases,
  type AppleTokenInput,
  applyAndReadPurchases,
  deleteAccount,
  deleteAppleAccount,
  linkPurchase,
  type PurchaseRow,
  revokeAppleSessions,
  setAppleEmailForwarding,
  signInAccount,
  touchPurchasesStatement,
  updatePurchasesStatement,
} from "./db";
import { verifyGoogleIdToken } from "./google";
import { ApiError, apiError, json } from "./http";
import { type FetchFn, JwksUnavailable, JwtError } from "./jwt";
import { openSecret, sealSecret } from "./secret_box";
import {
  accountFromRequest,
  createSession,
  sameEpoch,
  sessionFromRequest,
  sessionsConfigured,
} from "./session";
import { PRO_PLANS, isProProduct, storeAccountToken, type StorePurchase } from "./store";
import { appleIapKey, lookupAppleSubscription } from "./store_apple";
import { googlePlayAccount, lookupGoogleSubscription } from "./store_google";

/** Dependencias inyectables (las pruebas simulan la red y el reloj). */
export interface AccountDeps {
  fetch: FetchFn;
  now: () => number;
}

export const DEFAULT_DEPS: AccountDeps = {
  fetch: (input, init) => fetch(input, init),
  now: () => Date.now(),
};

/** Tope del cuerpo de una petición (JSON o formulario). */
const MAX_BODY_BYTES = 16 * 1024;

const HOUR_MS = 60 * 60 * 1000;
const DAY_MS = 24 * HOUR_MS;

/** Espera mínima entre consultas a la tienda por un Pro recién vencido (`GET /account`). */
export const PRO_RECHECK_MS = HOUR_MS;

/**
 * Cada cuánto se vuelve a confirmar con la tienda un Pro vigente: así un
 * reembolso o una revocación lo quitan en un día como mucho.
 */
export const PRO_VERIFY_MS = DAY_MS;

/** Compras que se vuelven a consultar como mucho en un `GET /account`. */
export const MAX_RECHECKS = 2;

/**
 * Espera entre consultas a la tienda por [purchase]: un día si está vigente;
 * si venció, cada vez más espaciadas (una hora los primeros dos días, un día
 * hasta el mes, una semana hasta el año) y nunca más después de un año.
 */
export function recheckWait(purchase: PurchaseRow, now: number): number {
  if (purchase.expires_at > now) return PRO_VERIFY_MS;
  const expiredFor = now - purchase.expires_at;
  if (expiredFor < 2 * DAY_MS) return PRO_RECHECK_MS;
  if (expiredFor < 30 * DAY_MS) return DAY_MS;
  if (expiredFor < 365 * DAY_MS) return 7 * DAY_MS;
  return Number.POSITIVE_INFINITY;
}

type Handler = (request: Request, env: Env, deps: AccountDeps) => Promise<Response>;

interface Endpoint {
  methods: Record<string, Handler>;
  /** Sin `AUTH_LIMITER`: lo llama Apple, no la app (y va firmado). */
  unlimited?: boolean;
}

const ENDPOINTS: Record<string, Endpoint> = {
  "auth/google": { methods: { POST: googleSignIn } },
  "auth/apple": { methods: { POST: appleSignIn } },
  "auth/apple/callback": { methods: { POST: appleCallback } },
  "auth/apple/notifications": { methods: { POST: appleNotifications }, unlimited: true },
  account: { methods: { GET: getAccountRoute, DELETE: deleteAccountRoute } },
  "pro/link": { methods: { POST: linkPro } },
};

/** Atiende una ruta de cuentas, o `undefined` si [parts] no es una de ellas (404). */
export async function accountsRoute(
  request: Request,
  env: Env,
  parts: string[],
  deps: AccountDeps = DEFAULT_DEPS,
): Promise<Response | undefined> {
  const endpoint = ownValue(ENDPOINTS, parts.join("/"));
  if (endpoint === undefined) return undefined;
  const handler = ownValue(endpoint.methods, request.method);
  if (handler === undefined) return methodNotAllowed(Object.keys(endpoint.methods).join(", "));
  if (!endpoint.unlimited && !(await allowRate(env, request))) return apiError("rate_limited");
  try {
    return await handler(request, env, deps);
  } catch (e) {
    if (e instanceof ApiError) return e.response();
    throw e;
  }
}

// ── Inicio de sesión ─────────────────────────────────────────────────────

/** `POST /auth/google` `{idToken, nonce?}`. */
async function googleSignIn(request: Request, env: Env, deps: AccountDeps): Promise<Response> {
  const clientIds = csv(env.GOOGLE_CLIENT_IDS);
  requireConfig(sessionsConfigured(env) && clientIds.length > 0);
  const body = await readJson(request);
  const idToken = requireString(body.idToken, 4096);
  const nonce = optionalString(body.nonce, 256);
  const identity = await verifyToken(() => verifyGoogleIdToken(idToken, clientIds, deps.fetch, deps.now()));
  await checkNonce(env, identity.nonce, nonce);
  const { account, purchases } = await signInAccount(env.DB, identity, deps.now());
  return signedIn(env, deps, account, purchases);
}

/** `POST /auth/apple` `{identityToken, authorizationCode?, givenName?, familyName?, nonce?}`. */
async function appleSignIn(request: Request, env: Env, deps: AccountDeps): Promise<Response> {
  const clientIds = csv(env.APPLE_CLIENT_IDS);
  requireConfig(sessionsConfigured(env) && clientIds.length > 0);
  const body = await readJson(request);
  const identityToken = requireString(body.identityToken, 4096);
  const code = optionalString(body.authorizationCode, 1024);
  const name = joinName(optionalString(body.givenName, 100), optionalString(body.familyName, 100));
  const nonce = optionalString(body.nonce, 256);
  const identity = await verifyToken(() =>
    verifyAppleIdentityToken(identityToken, clientIds, deps.fetch, deps.now()),
  );
  await checkNonce(env, identity.nonce, nonce);
  const refreshToken = await tryExchangeAppleCode(request, env, deps, identity.clientId, code);
  const appleToken: AppleTokenInput | undefined =
    refreshToken === undefined
      ? undefined
      : { sealed: await sealSecret(env.SESSION_SECRET!, refreshToken), clientId: identity.clientId };
  const { account, purchases } = await signInAccount(env.DB, { ...identity, name }, deps.now(), appleToken);
  return signedIn(env, deps, account, purchases);
}

/**
 * El `nonce` del token debe ser el SHA-256 (hex) del que manda la app. Un
 * token sin `nonce` (versiones de la app anteriores) solo se acepta mientras
 * `REQUIRE_SIGNIN_NONCE` no sea `"1"`.
 */
async function checkNonce(env: Env, claim: string | null, nonce: string | undefined): Promise<void> {
  if (claim === null) {
    if (env.REQUIRE_SIGNIN_NONCE?.trim() === "1") throw new ApiError("invalid_token");
    return;
  }
  if (nonce === undefined || (await sha256Hex(nonce)) !== claim.toLowerCase()) {
    throw new ApiError("invalid_token");
  }
}

async function sha256Hex(text: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
}

/** Canjea el código de Apple si hay clave; si falla, la sesión se crea igual. */
async function tryExchangeAppleCode(
  request: Request,
  env: Env,
  deps: AccountDeps,
  clientId: string,
  code: string | undefined,
): Promise<string | undefined> {
  const key = appleSigninKey(env);
  if (key === undefined || code === undefined) return undefined;
  // El flujo web (Services ID, Android) volvió por /auth/apple/callback.
  const redirectUri =
    clientId === env.APPLE_BUNDLE_ID?.trim()
      ? undefined
      : `${new URL(request.url).origin}/auth/apple/callback`;
  try {
    return await exchangeAppleCode(key, clientId, code, redirectUri, deps.fetch);
  } catch (e) {
    console.warn("No se pudo canjear el código de Apple", e);
    return undefined;
  }
}

/** Traduce los fallos de verificación a errores de la API. */
async function verifyToken<T>(verify: () => Promise<T>): Promise<T> {
  try {
    return await verify();
  } catch (e) {
    if (e instanceof JwtError) throw new ApiError("invalid_token");
    if (e instanceof JwksUnavailable) throw new ApiError("store_unavailable");
    throw e;
  }
}

async function signedIn(
  env: Env,
  deps: AccountDeps,
  account: AccountRow,
  purchases: readonly PurchaseRow[],
): Promise<Response> {
  const session = await createSession(env.SESSION_SECRET!, account.id, deps.now(), account.session_epoch);
  return json({ session, account: await accountJson(account, purchases, deps.now()) });
}

/**
 * `POST /auth/apple/callback`: retorno del flujo web de Apple en Android
 * (`form_post`). Reenvía el formulario a la app (paquete `sign_in_with_apple`).
 */
async function appleCallback(request: Request, env: Env): Promise<Response> {
  const pkg = env.ANDROID_PACKAGE?.trim();
  requireConfig(pkg !== undefined && pkg.length > 0);
  const type = request.headers.get("Content-Type") ?? "";
  if (!type.toLowerCase().startsWith("application/x-www-form-urlencoded")) {
    throw new ApiError("bad_request");
  }
  const params = new URLSearchParams(await readBody(request));
  const location = `intent://callback?${params.toString()}#Intent;package=${pkg};scheme=signinwithapple;end`;
  return new Response(null, {
    status: 307,
    headers: { Location: location, "Cache-Control": "no-store" },
  });
}

/**
 * `POST /auth/apple/notifications`: notificaciones servidor a servidor de
 * Sign in with Apple (`{"payload": "<JWT>"}`). `account-delete` borra la
 * cuenta; `consent-revoked` cierra todas sus sesiones; `email-disabled` y
 * `email-enabled` marcan si Apple reenvía al correo de relevo. Responde 200
 * aunque la cuenta no exista (Apple no tiene que reintentar).
 */
async function appleNotifications(request: Request, env: Env, deps: AccountDeps): Promise<Response> {
  const clientIds = csv(env.APPLE_CLIENT_IDS);
  requireConfig(env.DB !== undefined && clientIds.length > 0);
  const body = await readJson(request);
  const payload = requireString(body.payload, 8192);
  const event = await verifyToken(() => verifyAppleNotification(payload, clientIds, deps.fetch, deps.now()));
  if (event === undefined) return json({});
  const now = deps.now();
  let found: boolean;
  switch (event.type) {
    case "account-delete":
      found = await deleteAppleAccount(env.DB, event.sub);
      break;
    case "consent-revoked":
      found = await revokeAppleSessions(env.DB, event.sub, now);
      break;
    case "email-disabled":
      found = await setAppleEmailForwarding(env.DB, event.sub, false, null, now);
      break;
    case "email-enabled":
      found = await setAppleEmailForwarding(env.DB, event.sub, true, event.email, now);
      break;
  }
  console.log(`Notificación de Apple ${event.type}: ${found ? "cuenta actualizada" : "sin cuenta"}`);
  return json({});
}

// ── Cuenta ───────────────────────────────────────────────────────────────

/**
 * `GET /account`: vuelve a confirmar con la tienda las compras que toca
 * (`recheckWait`) antes de responder. Devuelve además una sesión nueva (90
 * días más), que la app guarda en lugar de la vieja. La cuenta y sus compras
 * se leen en una sola ida y vuelta.
 */
async function getAccountRoute(request: Request, env: Env, deps: AccountDeps): Promise<Response> {
  requireConfig(sessionsConfigured(env));
  const claims = await sessionFromRequest(request, env, deps.now());
  const found = claims && (await accountWithPurchases(env.DB, claims.accountId));
  if (!claims || !found || !sameEpoch(claims, found.account)) throw new ApiError("no_session");
  const { account } = found;
  const purchases = await recheckPurchases(env, deps, account.id, found.purchases);
  const session = await createSession(env.SESSION_SECRET!, account.id, deps.now(), account.session_epoch);
  return json({ session, account: await accountJson(account, purchases, deps.now()) });
}

/** `DELETE /account`: revoca Apple si hay token y borra la cuenta con sus compras. */
async function deleteAccountRoute(request: Request, env: Env, deps: AccountDeps): Promise<Response> {
  const account = await requireSession(request, env, deps);
  const key = appleSigninKey(env);
  const refreshToken = account.apple_refresh_token
    ? await openSecret(env.SESSION_SECRET!, account.apple_refresh_token)
    : undefined;
  if (account.apple_refresh_token && refreshToken === undefined) {
    console.warn("No se pudo descifrar el token de Apple; la cuenta se borra igual");
  }
  if (refreshToken !== undefined && key !== undefined) {
    try {
      await revokeAppleToken(
        key,
        account.apple_client_id ?? csv(env.APPLE_CLIENT_IDS)[0],
        refreshToken,
        deps.fetch,
      );
    } catch (e) {
      console.warn("No se pudo revocar el token de Apple", e);
    }
  }
  await deleteAccount(env.DB, account.id);
  return new Response(null, { status: 204, headers: { "Cache-Control": "no-store" } });
}

async function requireSession(request: Request, env: Env, deps: AccountDeps): Promise<AccountRow> {
  requireConfig(sessionsConfigured(env));
  const account = await accountFromRequest(request, env, deps.now());
  if (account === undefined) throw new ApiError("no_session");
  return account;
}

// ── Frecu Pro ────────────────────────────────────────────────────────────

/** `POST /pro/link`: valida la compra con la tienda y la guarda en la cuenta. */
async function linkPro(request: Request, env: Env, deps: AccountDeps): Promise<Response> {
  const account = await requireSession(request, env, deps);
  const body = await readJson(request);
  if (!isProProduct(body.productId)) throw new ApiError("invalid_receipt");
  const purchase = await lookupFromBody(body, env, deps);

  // Comprada con otra cuenta de Frecu (appAccountToken / obfuscatedAccountId).
  // Las compras sin ese dato (anteriores, o sin sesión al comprar) valen igual.
  if (
    purchase.accountToken !== undefined &&
    purchase.accountToken !== (await storeAccountToken(account.provider, account.sub))
  ) {
    console.warn(`Compra de ${purchase.store} hecha con otra cuenta de Frecu`);
    throw new ApiError("taken", { hint: null });
  }
  if (purchase.environment === "Sandbox") {
    // Se acepta (App Review compra en sandbox contra producción); queda
    // marcada en D1 (`environment`) para auditar.
    console.log(`Compra de prueba (Sandbox) ligada: ${purchase.store} ${purchase.productId}`);
  }
  const result = await linkPurchase(env.DB, account.id, purchase.keys, purchase, deps.now());
  if (result.owner !== null) throw taken(result.owner);
  if (!result.saved) throw new ApiError("store_unavailable");
  return json({ account: await accountJson(account, result.purchases, deps.now()) });
}

async function lookupFromBody(
  body: Record<string, unknown>,
  env: Env,
  deps: AccountDeps,
): Promise<StorePurchase> {
  if (body.platform === "ios") {
    const transactionId = requireString(body.transactionId, 64);
    if (!/^[0-9]+$/.test(transactionId)) throw new ApiError("bad_request");
    const key = appleIapKey(env);
    requireConfig(key !== undefined);
    return lookupAppleSubscription(key!, transactionId, deps.fetch, deps.now());
  }
  if (body.platform === "android") {
    const purchaseToken = requireString(body.purchaseToken, 1024);
    if (/\s/.test(purchaseToken)) throw new ApiError("bad_request");
    const account = googlePlayAccount(env);
    requireConfig(account !== undefined);
    return lookupGoogleSubscription(account!, purchaseToken, deps.fetch, deps.now());
  }
  throw new ApiError("bad_request");
}

function taken(owner: AccountRow): ApiError {
  return new ApiError("taken", { hint: maskEmail(owner.email) });
}

/**
 * Vuelve a consultar la tienda por las compras que toca según `recheckWait`:
 * las vigentes una vez al día (un reembolso o una revocación quita el Pro) y,
 * la de vencimiento más lejano si ya venció, con esperas crecientes
 * (renovaciones). Como mucho `MAX_RECHECKS`. Devuelve las compras al día.
 */
async function recheckPurchases(
  env: Env,
  deps: AccountDeps,
  accountId: string,
  purchases: PurchaseRow[],
): Promise<PurchaseRow[]> {
  const now = deps.now();
  const best = bestPurchase(purchases);
  const seen = new Set<string>();
  const due: PurchaseRow[] = [];
  for (const p of purchases) {
    if (!isProProduct(p.product_id) || seen.has(p.lookup_id)) continue;
    seen.add(p.lookup_id);
    const relevant = p.expires_at > now || p === best;
    if (relevant && now - p.updated_at >= recheckWait(p, now)) due.push(p);
    if (due.length >= MAX_RECHECKS) break;
  }
  const statements: D1PreparedStatement[] = [];
  for (const p of due) {
    try {
      const fresh = await lookupStored(env, deps, p);
      if (fresh === undefined) continue;
      if (fresh.expiresAt < p.expires_at && p.expires_at > now) {
        console.log(`Pro de ${p.store} adelantado por la tienda (reembolso, revocación o pausa)`);
      }
      statements.push(updatePurchasesStatement(env.DB, accountId, p.lookup_id, fresh, now));
    } catch (e) {
      if (!(e instanceof ApiError)) throw e;
      if (e.code !== "invalid_receipt") continue;
      // La tienda ya no la reconoce: deja de dar Pro y se espera a la próxima.
      statements.push(touchPurchasesStatement(env.DB, accountId, p.lookup_id, now, now));
    }
  }
  if (statements.length === 0) return purchases;
  return applyAndReadPurchases(env.DB, accountId, statements);
}

async function lookupStored(
  env: Env,
  deps: AccountDeps,
  purchase: PurchaseRow,
): Promise<StorePurchase | undefined> {
  if (purchase.store === "app_store") {
    const key = appleIapKey(env);
    return key && lookupAppleSubscription(key, purchase.lookup_id, deps.fetch, deps.now());
  }
  const account = googlePlayAccount(env);
  return account && lookupGoogleSubscription(account, purchase.lookup_id, deps.fetch, deps.now());
}

// ── Objeto `account` ─────────────────────────────────────────────────────

export interface AccountJson {
  id: string;
  provider: "google" | "apple";
  email: string | null;
  name: string | null;
  /** UUID para `appAccountToken` (iOS) y `obfuscatedAccountId` (Play) al comprar. */
  storeAccountToken: string;
  pro: {
    plan: "monthly" | "annual";
    store: "app_store" | "play";
    expiresAt: string;
    active: boolean;
  } | null;
}

export async function accountJson(
  account: AccountRow,
  purchases: readonly PurchaseRow[],
  now: number,
): Promise<AccountJson> {
  const best = bestPurchase(purchases);
  return {
    id: account.id,
    provider: account.provider,
    email: account.email,
    name: account.name,
    storeAccountToken: await storeAccountToken(account.provider, account.sub),
    pro:
      best === undefined
        ? null
        : {
            plan: ownValue(PRO_PLANS, best.product_id) ?? "monthly",
            store: best.store,
            expiresAt: isoSeconds(best.expires_at),
            active: best.expires_at > now,
          },
  };
}

/** La compra de Pro con el vencimiento más lejano. */
function bestPurchase(purchases: readonly PurchaseRow[]): PurchaseRow | undefined {
  let best: PurchaseRow | undefined;
  for (const p of purchases) {
    if (isProProduct(p.product_id) && (best === undefined || p.expires_at > best.expires_at)) best = p;
  }
  return best;
}

/** `2027-12-03T15:04:05Z` (sin milisegundos). */
function isoSeconds(ms: number): string {
  return new Date(ms).toISOString().replace(/\.\d{3}Z$/, "Z");
}

/** `jorge.p@gmail.com` → `j•••@gmail.com`; `null` sin correo. */
export function maskEmail(email: string | null): string | null {
  if (email === null) return null;
  const at = email.lastIndexOf("@");
  if (at < 1 || at === email.length - 1) return null;
  return `${Array.from(email)[0]}•••${email.slice(at)}`;
}

// ── Utilidades ───────────────────────────────────────────────────────────

function csv(value: string | undefined): string[] {
  return (value ?? "")
    .split(",")
    .map((s) => s.trim())
    .filter((s) => s.length > 0);
}

function requireConfig(ok: boolean): void {
  if (!ok) throw new ApiError("not_configured");
}

async function readBody(request: Request): Promise<string> {
  const length = Number(request.headers.get("Content-Length") ?? "0");
  if (length > MAX_BODY_BYTES) throw new ApiError("bad_request");
  const bytes = await request.arrayBuffer();
  if (bytes.byteLength > MAX_BODY_BYTES) throw new ApiError("bad_request");
  return new TextDecoder().decode(bytes);
}

async function readJson(request: Request): Promise<Record<string, unknown>> {
  const text = await readBody(request);
  try {
    const value: unknown = JSON.parse(text);
    if (typeof value === "object" && value !== null && !Array.isArray(value)) {
      return value as Record<string, unknown>;
    }
  } catch {
    // Cae al 400.
  }
  throw new ApiError("bad_request");
}

function requireString(value: unknown, max: number): string {
  if (typeof value !== "string" || value.length === 0 || value.length > max) {
    throw new ApiError("bad_request");
  }
  return value;
}

function optionalString(value: unknown, max: number): string | undefined {
  if (value === undefined || value === null) return undefined;
  if (typeof value !== "string" || value.length > max) throw new ApiError("bad_request");
  const trimmed = value.trim();
  return trimmed.length > 0 ? trimmed : undefined;
}

function joinName(given: string | undefined, family: string | undefined): string | null {
  const name = [given, family].filter((p) => p !== undefined).join(" ");
  return name.length > 0 ? name : null;
}

async function allowRate(env: Env, request: Request): Promise<boolean> {
  if (env.AUTH_LIMITER === undefined) return true;
  const { success } = await env.AUTH_LIMITER.limit({ key: ipNetwork(ipOf(request)).key });
  return success;
}

/**
 * El valor propio de [key] en [record]: `Object.hasOwn` evita que una clave
 * como `constructor` o `__proto__` (método HTTP o ruta del cliente) encuentre
 * algo heredado del prototipo.
 */
export function ownValue<T>(record: Readonly<Record<string, T>>, key: string): T | undefined {
  return Object.hasOwn(record, key) ? record[key] : undefined;
}

function methodNotAllowed(allow: string): Response {
  return new Response("Método no permitido", {
    status: 405,
    headers: { Allow: allow, "Cache-Control": "no-store" },
  });
}

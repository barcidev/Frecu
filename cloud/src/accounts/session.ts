/**
 * Sesiones firmadas con HMAC-SHA256 (`SESSION_SECRET`):
 * `v1.<payload base64url>.<firma base64url>`, payload `{sub, iat, ep}` con
 * `sub` = id de cuenta y `ep` = época de las sesiones de la cuenta. Además de
 * la firma, la cuenta debe seguir existiendo en D1 con la misma época (subirla
 * cierra todas sus sesiones; una sesión sin `ep`, emitida antes, cuenta como
 * 0) y la sesión no puede tener más de `SESSION_MAX_AGE_MS` (90 días): la app
 * la renueva con `GET /account` cada vez que abre.
 */
import { ACCOUNT_ID, getAccount, type AccountRow } from "./db";
import { base64UrlDecode, base64UrlDecodeText, base64UrlEncode, base64UrlEncodeText } from "./jwt";

export const SESSION_HEADER = "X-Frecu-Session";

const VERSION = "v1";
const MAX_SESSION_LENGTH = 512;

/** Vida de una sesión: 90 días desde que se emitió. */
export const SESSION_MAX_AGE_MS = 90 * 24 * 60 * 60 * 1000;

/** Margen para relojes adelantados al validar `iat`. */
const CLOCK_SKEW_MS = 5 * 60 * 1000;

/** `true` si el Worker puede firmar y validar sesiones. */
export function sessionsConfigured(env: Env): boolean {
  return typeof env.SESSION_SECRET === "string" && env.SESSION_SECRET.length > 0 && env.DB !== undefined;
}

export async function createSession(
  secret: string,
  accountId: string,
  now = Date.now(),
  epoch = 0,
): Promise<string> {
  const payload = base64UrlEncodeText(
    JSON.stringify({ sub: accountId, iat: Math.floor(now / 1000), ep: epoch }),
  );
  const signature = await crypto.subtle.sign("HMAC", await hmacKey(secret), encode(`${VERSION}.${payload}`));
  return `${VERSION}.${payload}.${base64UrlEncode(new Uint8Array(signature))}`;
}

/**
 * El id de cuenta de una sesión con firma válida y vigente, o `undefined`.
 * No mira D1 (ni la época).
 */
export async function verifySessionToken(
  secret: string,
  token: string,
  now = Date.now(),
): Promise<string | undefined> {
  return (await verifySession(secret, token, now))?.accountId;
}

export interface SessionClaims {
  accountId: string;
  /** Época firmada; 0 en las sesiones emitidas antes de existir. */
  epoch: number;
}

/** Id de cuenta y época de una sesión con firma válida y vigente, o `undefined`. */
export async function verifySession(
  secret: string,
  token: string,
  now = Date.now(),
): Promise<SessionClaims | undefined> {
  if (token.length > MAX_SESSION_LENGTH) return undefined;
  const parts = token.split(".");
  if (parts.length !== 3 || parts[0] !== VERSION) return undefined;
  try {
    const ok = await crypto.subtle.verify(
      "HMAC",
      await hmacKey(secret),
      base64UrlDecode(parts[2]),
      encode(`${VERSION}.${parts[1]}`),
    );
    if (!ok) return undefined;
    const payload = JSON.parse(base64UrlDecodeText(parts[1])) as {
      sub?: unknown;
      iat?: unknown;
      ep?: unknown;
    } | null;
    const sub = payload?.sub;
    const iat = payload?.iat;
    const ep = payload?.ep ?? 0;
    if (typeof ep !== "number" || !Number.isInteger(ep) || ep < 0) return undefined;
    if (typeof sub !== "string" || !ACCOUNT_ID.test(sub)) return undefined;
    if (typeof iat !== "number" || !Number.isFinite(iat)) return undefined;
    const issuedAt = iat * 1000;
    if (issuedAt > now + CLOCK_SKEW_MS || now - issuedAt > SESSION_MAX_AGE_MS) return undefined;
    return { accountId: sub, epoch: ep };
  } catch {
    return undefined;
  }
}

/** La sesión firmada en `X-Frecu-Session` de [request], sin mirar D1. */
export async function sessionFromRequest(
  request: Request,
  env: Env,
  now = Date.now(),
): Promise<SessionClaims | undefined> {
  if (!sessionsConfigured(env)) return undefined;
  const token = request.headers.get(SESSION_HEADER)?.trim();
  if (!token) return undefined;
  return verifySession(env.SESSION_SECRET!, token, now);
}

/** Si la época de [claims] es la vigente de [account]. */
export function sameEpoch(claims: SessionClaims, account: AccountRow): boolean {
  return claims.epoch === (account.session_epoch ?? 0);
}

/**
 * La cuenta de la sesión en `X-Frecu-Session`, o `undefined` si falta, es
 * inválida, se revocó (otra época) o la cuenta ya no existe. También la usa
 * el Durable Object `Room`.
 */
export async function accountFromRequest(
  request: Request,
  env: Env,
  now = Date.now(),
): Promise<AccountRow | undefined> {
  const claims = await sessionFromRequest(request, env, now);
  if (claims === undefined) return undefined;
  const account = await getAccount(env.DB, claims.accountId);
  return account !== null && sameEpoch(claims, account) ? account : undefined;
}

function hmacKey(secret: string): Promise<CryptoKey> {
  return crypto.subtle.importKey("raw", encode(secret), { name: "HMAC", hash: "SHA-256" }, false, [
    "sign",
    "verify",
  ]);
}

function encode(text: string): Uint8Array {
  return new TextEncoder().encode(text);
}

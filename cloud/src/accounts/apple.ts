/**
 * Inicio de sesión con Apple: verificación del `identityToken`, canje del
 * `authorizationCode` por un token de actualización y su revocación.
 */
import { stringClaim, type VerifiedIdentity } from "./google";
import { type FetchFn, JwtError, signEs256, verifyJwt } from "./jwt";

export const APPLE_ISSUER = "https://appleid.apple.com";
export const APPLE_JWKS_URL = "https://appleid.apple.com/auth/keys";
export const APPLE_TOKEN_URL = "https://appleid.apple.com/auth/token";
export const APPLE_REVOKE_URL = "https://appleid.apple.com/auth/revoke";

/** Vida del `client_secret` que firmamos para cada llamada (5 min). */
const CLIENT_SECRET_TTL_S = 300;

export interface AppleIdentity extends VerifiedIdentity {
  /** El `aud` del token: bundle (iOS) o Services ID (Android). */
  clientId: string;
}

export async function verifyAppleIdentityToken(
  identityToken: string,
  clientIds: readonly string[],
  fetchFn: FetchFn,
  now?: number,
): Promise<AppleIdentity> {
  const claims = await verifyJwt(identityToken, {
    jwksUrl: APPLE_JWKS_URL,
    issuers: [APPLE_ISSUER],
    audiences: clientIds,
    fetch: fetchFn,
    now,
  });
  const aud = Array.isArray(claims.aud)
    ? (claims.aud as unknown[]).find((a): a is string => typeof a === "string" && clientIds.includes(a))
    : (claims.aud as string);
  return {
    provider: "apple",
    sub: claims.sub as string,
    email: stringClaim(claims.email),
    name: null,
    nonce: stringClaim(claims.nonce, 512),
    clientId: aud ?? clientIds[0],
  };
}

/** Tipos de notificación servidor a servidor de Sign in with Apple. */
export type AppleEventType = "email-disabled" | "email-enabled" | "consent-revoked" | "account-delete";

export interface AppleEvent {
  type: AppleEventType;
  sub: string;
  email: string | null;
}

const APPLE_EVENT_TYPES: readonly string[] = [
  "email-disabled",
  "email-enabled",
  "consent-revoked",
  "account-delete",
];

/** Antigüedad máxima (`iat`) de una notificación de Apple que se acepta. */
export const APPLE_EVENT_MAX_AGE_MS = 7 * 24 * 60 * 60 * 1000;

/**
 * El evento de una notificación servidor a servidor de Sign in with Apple
 * (`{"payload": "<JWT>"}`): JWT firmado con las mismas claves que el
 * `identityToken`, `aud` = nuestro bundle o Services ID y el evento en el
 * claim `events` (JSON en texto). Lanza `JwtError` si no vale; `undefined`
 * si es un tipo de evento que no conocemos.
 */
export async function verifyAppleNotification(
  payload: string,
  clientIds: readonly string[],
  fetchFn: FetchFn,
  now = Date.now(),
): Promise<AppleEvent | undefined> {
  const claims = await verifyJwt(payload, {
    jwksUrl: APPLE_JWKS_URL,
    // Los ejemplos de Apple muestran el emisor con y sin barra final.
    issuers: [APPLE_ISSUER, `${APPLE_ISSUER}/`],
    audiences: clientIds,
    fetch: fetchFn,
    now,
    requireExp: false,
    requireSub: false,
  });
  if (typeof claims.iat !== "number" || now - claims.iat * 1000 > APPLE_EVENT_MAX_AGE_MS) {
    throw new JwtError("notificación vieja");
  }
  let events: unknown = claims.events;
  if (typeof events === "string") {
    try {
      events = JSON.parse(events);
    } catch {
      throw new JwtError("events inválido");
    }
  }
  if (typeof events !== "object" || events === null) throw new JwtError("sin events");
  const { type, sub, email } = events as Record<string, unknown>;
  if (typeof sub !== "string" || sub.length === 0) throw new JwtError("events sin sub");
  if (typeof type !== "string" || !APPLE_EVENT_TYPES.includes(type)) return undefined;
  return { type: type as AppleEventType, sub, email: stringClaim(email) };
}

export interface AppleSigninKey {
  teamId: string;
  keyId: string;
  privateKey: string;
}

/** La clave «Sign in with Apple» del entorno, o `undefined` si falta algo. */
export function appleSigninKey(env: Env): AppleSigninKey | undefined {
  const teamId = env.APPLE_TEAM_ID?.trim();
  const keyId = env.APPLE_SIGNIN_KEY_ID?.trim();
  const privateKey = env.APPLE_SIGNIN_PRIVATE_KEY;
  if (!teamId || !keyId || !privateKey) return undefined;
  return { teamId, keyId, privateKey };
}

/** El `client_secret` (JWT ES256) que Apple pide en /auth/token y /auth/revoke. */
export async function appleClientSecret(
  key: AppleSigninKey,
  clientId: string,
  now = Date.now(),
): Promise<string> {
  const iat = Math.floor(now / 1000);
  return signEs256(
    { kid: key.keyId },
    { iss: key.teamId, iat, exp: iat + CLIENT_SECRET_TTL_S, aud: APPLE_ISSUER, sub: clientId },
    key.privateKey,
  );
}

/**
 * Canjea [code] por un token de actualización. `redirectUri` va solo en el
 * flujo web (Services ID). `undefined` si Apple no lo entrega.
 */
export async function exchangeAppleCode(
  key: AppleSigninKey,
  clientId: string,
  code: string,
  redirectUri: string | undefined,
  fetchFn: FetchFn,
): Promise<string | undefined> {
  const form = new URLSearchParams({
    client_id: clientId,
    client_secret: await appleClientSecret(key, clientId),
    code,
    grant_type: "authorization_code",
  });
  if (redirectUri !== undefined) form.set("redirect_uri", redirectUri);
  const res = await fetchFn(APPLE_TOKEN_URL, formPost(form));
  if (!res.ok) {
    console.warn(`Apple /auth/token respondió ${res.status}`);
    return undefined;
  }
  const body = (await res.json()) as { refresh_token?: unknown };
  return typeof body.refresh_token === "string" ? body.refresh_token : undefined;
}

/** Revoca un token de actualización; `true` si Apple lo aceptó. */
export async function revokeAppleToken(
  key: AppleSigninKey,
  clientId: string,
  refreshToken: string,
  fetchFn: FetchFn,
): Promise<boolean> {
  const form = new URLSearchParams({
    client_id: clientId,
    client_secret: await appleClientSecret(key, clientId),
    token: refreshToken,
    token_type_hint: "refresh_token",
  });
  const res = await fetchFn(APPLE_REVOKE_URL, formPost(form));
  if (!res.ok) console.warn(`Apple /auth/revoke respondió ${res.status}`);
  return res.ok;
}

function formPost(form: URLSearchParams): RequestInit {
  return {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: form.toString(),
  };
}

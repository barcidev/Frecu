/**
 * Inicio de sesión con Apple: verificación del `identityToken`, canje del
 * `authorizationCode` por un token de actualización y su revocación.
 */
import type { IdentityInput } from "./db";
import { stringClaim } from "./google";
import { type FetchFn, signEs256, verifyJwt } from "./jwt";

export const APPLE_ISSUER = "https://appleid.apple.com";
export const APPLE_JWKS_URL = "https://appleid.apple.com/auth/keys";
export const APPLE_TOKEN_URL = "https://appleid.apple.com/auth/token";
export const APPLE_REVOKE_URL = "https://appleid.apple.com/auth/revoke";

/** Vida del `client_secret` que firmamos para cada llamada (5 min). */
const CLIENT_SECRET_TTL_S = 300;

export interface AppleIdentity extends IdentityInput {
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
    clientId: aud ?? clientIds[0],
  };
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

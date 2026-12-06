/** Inicio de sesión con Google: verificación del `idToken`. */
import type { IdentityInput } from "./db";
import { type FetchFn, verifyJwt } from "./jwt";

export const GOOGLE_JWKS_URL = "https://www.googleapis.com/oauth2/v3/certs";
export const GOOGLE_ISSUERS = ["accounts.google.com", "https://accounts.google.com"] as const;

/** Identidad verificada de un token de Google o Apple, con su `nonce`. */
export interface VerifiedIdentity extends IdentityInput {
  /** El claim `nonce` del token (el SHA-256 en hex del nonce de la app), o nulo. */
  nonce: string | null;
}

/** La identidad de un `idToken` de Google; lanza `JwtError` si no vale. */
export async function verifyGoogleIdToken(
  idToken: string,
  clientIds: readonly string[],
  fetchFn: FetchFn,
  now?: number,
): Promise<VerifiedIdentity> {
  const claims = await verifyJwt(idToken, {
    jwksUrl: GOOGLE_JWKS_URL,
    issuers: GOOGLE_ISSUERS,
    audiences: clientIds,
    fetch: fetchFn,
    now,
  });
  // El correo solo se guarda si Google lo da por verificado.
  const verified = claims.email_verified === true || claims.email_verified === "true";
  return {
    provider: "google",
    sub: claims.sub as string,
    email: verified ? stringClaim(claims.email) : null,
    name: stringClaim(claims.name),
    nonce: stringClaim(claims.nonce, 512),
  };
}

export function stringClaim(value: unknown, max = 200): string | null {
  if (typeof value !== "string") return null;
  const trimmed = value.trim().slice(0, max);
  return trimmed.length > 0 ? trimmed : null;
}

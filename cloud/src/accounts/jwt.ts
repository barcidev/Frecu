/**
 * JWT con WebCrypto: verificar RS256/ES256 contra un JWKS (con caché en
 * memoria) y firmar ES256/RS256 para hablar con Apple y Google.
 */

/** `fetch` inyectable (las pruebas simulan la red). */
export type FetchFn = (input: string, init?: RequestInit) => Promise<Response>;

/** Vida del JWKS en caché. */
const JWKS_TTL_MS = 6 * 60 * 60 * 1000;

/** Espera mínima entre recargas del JWKS cuando llega un `kid` desconocido. */
const JWKS_REFRESH_MIN_MS = 60 * 1000;

/** Tolerancia de reloj para `exp`/`iat`, en segundos. */
const CLOCK_SKEW_S = 60;

export type JwtClaims = Record<string, unknown>;

export class JwtError extends Error {}

interface Jwk extends JsonWebKey {
  kid?: string;
}

interface CachedJwks {
  keys: Jwk[];
  at: number;
}

const jwksCache = new Map<string, CachedJwks>();

/** Vacía la caché del JWKS (pruebas). */
export function clearJwksCache(): void {
  jwksCache.clear();
}

export interface VerifyOptions {
  jwksUrl: string;
  issuers: readonly string[];
  audiences: readonly string[];
  fetch: FetchFn;
  now?: number;
  /** Exigir `exp` (por defecto sí; las notificaciones de Apple no lo traen). */
  requireExp?: boolean;
  /** Exigir `sub` (por defecto sí; las notificaciones de Apple lo traen en `events`). */
  requireSub?: boolean;
}

/** Los claims de [token] si la firma, `iss`, `aud` y `exp` son válidos; si no, lanza [JwtError]. */
export async function verifyJwt(token: string, opts: VerifyOptions): Promise<JwtClaims> {
  const { header, claims, signingInput, signature } = decodeJwt(token);
  const alg = header.alg;
  if (alg !== "RS256" && alg !== "ES256") throw new JwtError("alg no admitido");
  if (typeof header.kid !== "string") throw new JwtError("sin kid");
  const now = opts.now ?? Date.now();
  const jwk = await findKey(opts.jwksUrl, header.kid, opts.fetch, now);
  if (jwk === undefined) throw new JwtError("kid desconocido");
  const key = await importVerifyKey(jwk, alg);
  const ok = await crypto.subtle.verify(
    alg === "RS256" ? "RSASSA-PKCS1-v1_5" : { name: "ECDSA", hash: "SHA-256" },
    key,
    signature,
    new TextEncoder().encode(signingInput),
  );
  if (!ok) throw new JwtError("firma inválida");
  checkClaims(claims, opts, now);
  return claims;
}

function checkClaims(claims: JwtClaims, opts: VerifyOptions, now: number): void {
  if (typeof claims.iss !== "string" || !opts.issuers.includes(claims.iss)) {
    throw new JwtError("iss inválido");
  }
  const aud = claims.aud;
  const auds = Array.isArray(aud) ? aud : [aud];
  if (!auds.some((a) => typeof a === "string" && opts.audiences.includes(a))) {
    throw new JwtError("aud inválido");
  }
  const nowS = Math.floor(now / 1000);
  const exp = claims.exp;
  if (exp === undefined && opts.requireExp === false) {
    // Sin vencimiento: lo cuida quien llama (p. ej. con `iat`).
  } else if (typeof exp !== "number" || exp + CLOCK_SKEW_S < nowS) {
    throw new JwtError("vencido");
  }
  if (typeof claims.iat === "number" && claims.iat - CLOCK_SKEW_S > nowS) {
    throw new JwtError("iat en el futuro");
  }
  if (opts.requireSub !== false && (typeof claims.sub !== "string" || claims.sub.length === 0)) {
    throw new JwtError("sin sub");
  }
}

interface DecodedJwt {
  header: Record<string, unknown>;
  claims: JwtClaims;
  signingInput: string;
  signature: Uint8Array<ArrayBuffer>;
}

/** Separa un JWS compacto sin verificarlo. */
export function decodeJwt(token: string): DecodedJwt {
  const parts = token.split(".");
  if (parts.length !== 3) throw new JwtError("formato inválido");
  try {
    return {
      header: parseJsonObject(base64UrlDecodeText(parts[0])),
      claims: parseJsonObject(base64UrlDecodeText(parts[1])),
      signingInput: `${parts[0]}.${parts[1]}`,
      signature: base64UrlDecode(parts[2]),
    };
  } catch {
    throw new JwtError("formato inválido");
  }
}

/** El payload JSON de un JWS sin verificar la firma (respuestas firmadas de la tienda). */
export function decodeJwsPayload(jws: string): JwtClaims {
  return decodeJwt(jws).claims;
}

function parseJsonObject(text: string): Record<string, unknown> {
  const value: unknown = JSON.parse(text);
  if (typeof value !== "object" || value === null || Array.isArray(value)) {
    throw new Error("no es un objeto");
  }
  return value as Record<string, unknown>;
}

async function findKey(
  url: string,
  kid: string,
  fetchFn: FetchFn,
  now: number,
): Promise<Jwk | undefined> {
  let cached = jwksCache.get(url);
  if (cached === undefined || now - cached.at > JWKS_TTL_MS) {
    cached = await loadJwks(url, fetchFn, now);
  }
  let key = cached.keys.find((k) => k.kid === kid);
  if (key === undefined && now - cached.at > JWKS_REFRESH_MIN_MS) {
    cached = await loadJwks(url, fetchFn, now);
    key = cached.keys.find((k) => k.kid === kid);
  }
  return key;
}

async function loadJwks(url: string, fetchFn: FetchFn, now: number): Promise<CachedJwks> {
  const res = await fetchFn(url);
  if (!res.ok) throw new JwksUnavailable(`JWKS ${res.status}`);
  const body = (await res.json()) as { keys?: unknown };
  if (!Array.isArray(body.keys)) throw new JwksUnavailable("JWKS sin keys");
  const entry = { keys: body.keys as Jwk[], at: now };
  jwksCache.set(url, entry);
  return entry;
}

/** El proveedor no entregó sus claves públicas (no es culpa del token). */
export class JwksUnavailable extends Error {}

async function importVerifyKey(jwk: Jwk, alg: "RS256" | "ES256"): Promise<CryptoKey> {
  const { kty, n, e, crv, x, y } = jwk;
  const clean: JsonWebKey = alg === "RS256" ? { kty, n, e } : { kty, crv, x, y };
  try {
    return await crypto.subtle.importKey(
      "jwk",
      clean,
      alg === "RS256"
        ? { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }
        : { name: "ECDSA", namedCurve: "P-256" },
      false,
      ["verify"],
    );
  } catch {
    throw new JwtError("clave inválida");
  }
}

/** Firma un JWT ES256 con una clave PKCS#8 en PEM (.p8 de Apple). */
export async function signEs256(
  header: Record<string, unknown>,
  claims: JwtClaims,
  pem: string,
): Promise<string> {
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(pem),
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["sign"],
  );
  return sign({ ...header, alg: "ES256" }, claims, (data) =>
    crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, data),
  );
}

/** Firma un JWT RS256 con una clave PKCS#8 en PEM (cuenta de servicio de Google). */
export async function signRs256(
  header: Record<string, unknown>,
  claims: JwtClaims,
  pem: string,
): Promise<string> {
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(pem),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  return sign({ ...header, alg: "RS256" }, claims, (data) =>
    crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, data),
  );
}

async function sign(
  header: Record<string, unknown>,
  claims: JwtClaims,
  signer: (data: Uint8Array) => Promise<ArrayBuffer>,
): Promise<string> {
  const input = `${base64UrlEncodeText(JSON.stringify({ typ: "JWT", ...header }))}.${base64UrlEncodeText(JSON.stringify(claims))}`;
  const signature = await signer(new TextEncoder().encode(input));
  return `${input}.${base64UrlEncode(new Uint8Array(signature))}`;
}

/** DER de un PEM; acepta `\n` escritos literalmente (secretos pegados en una línea). */
export function pemToDer(pem: string): Uint8Array<ArrayBuffer> {
  const body = pem
    .replace(/\\n/g, "\n")
    .replace(/-----(BEGIN|END) [A-Z ]+-----/g, "")
    .replace(/\s+/g, "");
  return base64Decode(body);
}

export function base64UrlEncode(bytes: Uint8Array): string {
  let bin = "";
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

export function base64UrlEncodeText(text: string): string {
  return base64UrlEncode(new TextEncoder().encode(text));
}

export function base64UrlDecode(text: string): Uint8Array<ArrayBuffer> {
  if (!/^[A-Za-z0-9_-]*$/.test(text)) throw new Error("base64url inválido");
  const b64 = text.replace(/-/g, "+").replace(/_/g, "/");
  return base64Decode(b64 + "=".repeat((4 - (b64.length % 4)) % 4));
}

export function base64UrlDecodeText(text: string): string {
  return new TextDecoder().decode(base64UrlDecode(text));
}

function base64Decode(b64: string): Uint8Array<ArrayBuffer> {
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

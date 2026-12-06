/**
 * Cifrado de datos sensibles guardados en D1 (hoy, el token de actualización
 * de Apple). AES-256-GCM con una clave derivada de `SESSION_SECRET` por HKDF
 * (etiqueta propia, así no es la misma clave que firma las sesiones):
 * `enc1.<iv base64url>.<cifrado base64url>`. Quien lea D1 sin los secretos del
 * Worker no puede usar el token.
 */
import { base64UrlDecode, base64UrlEncode } from "./jwt";

const PREFIX = "enc1";
const INFO = "frecu/d1-secret/v1";
const IV_BYTES = 12;

export async function sealSecret(secret: string, plain: string): Promise<string> {
  const iv = crypto.getRandomValues(new Uint8Array(IV_BYTES));
  const sealed = await crypto.subtle.encrypt(
    { name: "AES-GCM", iv },
    await boxKey(secret),
    new TextEncoder().encode(plain),
  );
  return `${PREFIX}.${base64UrlEncode(iv)}.${base64UrlEncode(new Uint8Array(sealed))}`;
}

/**
 * El texto de [stored]. Un valor sin el prefijo `enc1.` se devuelve tal cual
 * (guardado antes del cifrado); uno cifrado que no se puede abrir (otra clave,
 * alterado) da `undefined`.
 */
export async function openSecret(secret: string, stored: string): Promise<string | undefined> {
  const parts = stored.split(".");
  if (parts[0] !== PREFIX) return stored;
  if (parts.length !== 3) return undefined;
  try {
    const plain = await crypto.subtle.decrypt(
      { name: "AES-GCM", iv: base64UrlDecode(parts[1]) },
      await boxKey(secret),
      base64UrlDecode(parts[2]),
    );
    return new TextDecoder().decode(plain);
  } catch {
    return undefined;
  }
}

async function boxKey(secret: string): Promise<CryptoKey> {
  const base = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), "HKDF", false, [
    "deriveKey",
  ]);
  return crypto.subtle.deriveKey(
    { name: "HKDF", hash: "SHA-256", salt: new Uint8Array(0), info: new TextEncoder().encode(INFO) },
    base,
    { name: "AES-GCM", length: 256 },
    false,
    ["encrypt", "decrypt"],
  );
}

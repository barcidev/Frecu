/**
 * App Store Server API: `GET /inApps/v1/subscriptions/{transactionId}` en
 * producción y, si no la conoce, en sandbox (compras de prueba y App Review).
 */
import { ApiError } from "./http";
import { decodeJwsPayload, type FetchFn, signEs256 } from "./jwt";
import { isProProduct, type StorePurchase, storeFetch } from "./store";

export const APP_STORE_API = "https://api.storekit.itunes.apple.com";
export const APP_STORE_SANDBOX_API = "https://api.storekit-sandbox.itunes.apple.com";

/** Vida del JWT para App Store Server API (máximo 60 min; usamos 10). */
const TOKEN_TTL_S = 600;

export interface AppleIapKey {
  issuerId: string;
  keyId: string;
  privateKey: string;
  bundleId: string;
}

/** La clave de compras dentro de la app del entorno, o `undefined` si falta algo. */
export function appleIapKey(env: Env): AppleIapKey | undefined {
  const issuerId = env.APPLE_IAP_ISSUER_ID?.trim();
  const keyId = env.APPLE_IAP_KEY_ID?.trim();
  const privateKey = env.APPLE_IAP_PRIVATE_KEY;
  const bundleId = env.APPLE_BUNDLE_ID?.trim();
  if (!issuerId || !keyId || !privateKey || !bundleId) return undefined;
  return { issuerId, keyId, privateKey, bundleId };
}

export async function appStoreToken(key: AppleIapKey, now = Date.now()): Promise<string> {
  const iat = Math.floor(now / 1000);
  return signEs256(
    { kid: key.keyId },
    { iss: key.issuerId, iat, exp: iat + TOKEN_TTL_S, aud: "appstoreconnect-v1", bid: key.bundleId },
    key.privateKey,
  );
}

interface SubscriptionStatuses {
  bundleId?: unknown;
  data?: Array<{ lastTransactions?: Array<{ signedTransactionInfo?: unknown }> }>;
}

/** La suscripción de Frecu Pro de [transactionId]; lanza `ApiError` si no vale. */
export async function lookupAppleSubscription(
  key: AppleIapKey,
  transactionId: string,
  fetchFn: FetchFn,
  now = Date.now(),
): Promise<StorePurchase> {
  const token = await appStoreToken(key, now);
  const path = `/inApps/v1/subscriptions/${encodeURIComponent(transactionId)}`;
  for (const base of [APP_STORE_API, APP_STORE_SANDBOX_API]) {
    const res = await storeFetch(fetchFn, `${base}${path}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    if (res.status === 404 || res.status === 400) continue;
    if (!res.ok) {
      console.warn(`App Store Server API respondió ${res.status}`);
      throw new ApiError("store_unavailable");
    }
    const environment = base === APP_STORE_API ? "Production" : "Sandbox";
    return { ...pickSubscription((await res.json()) as SubscriptionStatuses, key.bundleId), environment };
  }
  throw new ApiError("invalid_receipt");
}

type AppleTransaction = Omit<StorePurchase, "environment">;

function pickSubscription(body: SubscriptionStatuses, bundleId: string): AppleTransaction {
  if (body.bundleId !== bundleId) throw new ApiError("invalid_receipt");
  let best: AppleTransaction | undefined;
  for (const group of body.data ?? []) {
    for (const last of group.lastTransactions ?? []) {
      const purchase = parseTransaction(last.signedTransactionInfo, bundleId);
      if (purchase !== undefined && (best === undefined || purchase.expiresAt > best.expiresAt)) {
        best = purchase;
      }
    }
  }
  if (best === undefined) throw new ApiError("invalid_receipt");
  return best;
}

function parseTransaction(signed: unknown, bundleId: string): AppleTransaction | undefined {
  if (typeof signed !== "string") return undefined;
  let info: Record<string, unknown>;
  try {
    info = decodeJwsPayload(signed);
  } catch {
    return undefined;
  }
  const { productId, originalTransactionId, expiresDate, revocationDate, appAccountToken } = info;
  if (info.bundleId !== bundleId || !isProProduct(productId)) return undefined;
  if (typeof originalTransactionId !== "string" || typeof expiresDate !== "number") return undefined;
  // Un reembolso corta el Pro en la fecha de revocación.
  const expiresAt =
    typeof revocationDate === "number" ? Math.min(expiresDate, revocationDate) : expiresDate;
  return {
    store: "app_store",
    productId,
    expiresAt,
    keys: [originalTransactionId],
    lookupId: originalTransactionId,
    ...(typeof appAccountToken === "string" && appAccountToken.length > 0
      ? { accountToken: appAccountToken.toLowerCase() }
      : {}),
  };
}

/**
 * Google Play Developer API: `purchases.subscriptionsv2.get` con un token
 * OAuth2 de la cuenta de servicio (JWT RS256 → `oauth2.googleapis.com/token`).
 */
import { ApiError } from "./http";
import { type FetchFn, signRs256 } from "./jwt";
import { isProProduct, type StorePurchase, storeFetch } from "./store";

export const GOOGLE_OAUTH_TOKEN_URL = "https://oauth2.googleapis.com/token";
export const ANDROID_PUBLISHER_API = "https://androidpublisher.googleapis.com/androidpublisher/v3";
const SCOPE = "https://www.googleapis.com/auth/androidpublisher";

/** Margen para renovar el token de acceso antes de que venza. */
const TOKEN_MARGIN_MS = 60 * 1000;

export interface GooglePlayAccount {
  clientEmail: string;
  privateKey: string;
  tokenUri: string;
  packageName: string;
}

/** La cuenta de servicio y el paquete del entorno, o `undefined` si falta algo o el JSON no vale. */
export function googlePlayAccount(env: Env): GooglePlayAccount | undefined {
  const raw = env.GOOGLE_PLAY_SERVICE_ACCOUNT;
  const packageName = env.ANDROID_PACKAGE?.trim();
  if (!raw || !packageName) return undefined;
  try {
    const parsed = JSON.parse(raw) as Record<string, unknown>;
    const { client_email, private_key, token_uri } = parsed;
    if (typeof client_email !== "string" || typeof private_key !== "string") return undefined;
    return {
      clientEmail: client_email,
      privateKey: private_key,
      tokenUri: typeof token_uri === "string" ? token_uri : GOOGLE_OAUTH_TOKEN_URL,
      packageName,
    };
  } catch {
    console.warn("GOOGLE_PLAY_SERVICE_ACCOUNT no es JSON válido");
    return undefined;
  }
}

let cachedToken: { email: string; token: string; expiresAt: number } | undefined;

/** Vacía el token de acceso en caché (pruebas). */
export function clearGoogleTokenCache(): void {
  cachedToken = undefined;
}

async function accessToken(account: GooglePlayAccount, fetchFn: FetchFn, now: number): Promise<string> {
  if (cachedToken?.email === account.clientEmail && cachedToken.expiresAt - TOKEN_MARGIN_MS > now) {
    return cachedToken.token;
  }
  const iat = Math.floor(now / 1000);
  const assertion = await signRs256(
    {},
    { iss: account.clientEmail, scope: SCOPE, aud: account.tokenUri, iat, exp: iat + 3600 },
    account.privateKey,
  );
  const res = await storeFetch(fetchFn, account.tokenUri, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }).toString(),
  });
  const body = (await res.json().catch(() => ({}))) as { access_token?: unknown; expires_in?: unknown };
  if (!res.ok || typeof body.access_token !== "string") {
    console.warn(`OAuth de Google respondió ${res.status}`);
    throw new ApiError("store_unavailable");
  }
  const ttl = typeof body.expires_in === "number" ? body.expires_in : 3600;
  cachedToken = { email: account.clientEmail, token: body.access_token, expiresAt: now + ttl * 1000 };
  return body.access_token;
}

interface SubscriptionPurchaseV2 {
  subscriptionState?: unknown;
  linkedPurchaseToken?: unknown;
  /** Presente en las compras de testers de licencia (sin cobro). */
  testPurchase?: unknown;
  externalAccountIdentifiers?: { obfuscatedExternalAccountId?: unknown };
  lineItems?: Array<{ productId?: unknown; expiryTime?: unknown }>;
}

/** La suscripción de Frecu Pro de [purchaseToken]; lanza `ApiError` si no vale. */
export async function lookupGoogleSubscription(
  account: GooglePlayAccount,
  purchaseToken: string,
  fetchFn: FetchFn,
  now = Date.now(),
): Promise<StorePurchase> {
  const token = await accessToken(account, fetchFn, now);
  const url =
    `${ANDROID_PUBLISHER_API}/applications/${encodeURIComponent(account.packageName)}` +
    `/purchases/subscriptionsv2/tokens/${encodeURIComponent(purchaseToken)}`;
  const res = await storeFetch(fetchFn, url, { headers: { Authorization: `Bearer ${token}` } });
  if (res.status === 400 || res.status === 404 || res.status === 410) {
    throw new ApiError("invalid_receipt");
  }
  if (!res.ok) {
    if (res.status === 401) clearGoogleTokenCache();
    console.warn(`Google Play Developer API respondió ${res.status}`);
    throw new ApiError("store_unavailable");
  }
  return parseSubscription((await res.json()) as SubscriptionPurchaseV2, purchaseToken, now);
}

/**
 * Estados en que la suscripción ya no da Pro aunque `expiryTime` siga en el
 * futuro: vencida o revocada (reembolso con revocación), suspendida por pago
 * (`ON_HOLD`) o pausada.
 */
const NOT_ENTITLED = new Set([
  "SUBSCRIPTION_STATE_EXPIRED",
  "SUBSCRIPTION_STATE_ON_HOLD",
  "SUBSCRIPTION_STATE_PAUSED",
]);

function parseSubscription(body: SubscriptionPurchaseV2, purchaseToken: string, now: number): StorePurchase {
  // Una compra pendiente de pago todavía no da Pro.
  if (body.subscriptionState === "SUBSCRIPTION_STATE_PENDING") throw new ApiError("invalid_receipt");
  let best: { productId: string; expiresAt: number } | undefined;
  for (const item of body.lineItems ?? []) {
    const expiresAt = typeof item.expiryTime === "string" ? Date.parse(item.expiryTime) : NaN;
    if (!isProProduct(item.productId) || Number.isNaN(expiresAt)) continue;
    if (best === undefined || expiresAt > best.expiresAt) {
      best = { productId: item.productId, expiresAt };
    }
  }
  if (best === undefined) throw new ApiError("invalid_receipt");
  if (typeof body.subscriptionState === "string" && NOT_ENTITLED.has(body.subscriptionState)) {
    best.expiresAt = Math.min(best.expiresAt, now);
  }
  const linked = body.linkedPurchaseToken;
  const keys =
    typeof linked === "string" && linked.length > 0 && linked !== purchaseToken
      ? [purchaseToken, linked]
      : [purchaseToken];
  const obfuscated = body.externalAccountIdentifiers?.obfuscatedExternalAccountId;
  return {
    store: "play",
    ...best,
    keys,
    lookupId: purchaseToken,
    environment: body.testPurchase !== undefined && body.testPurchase !== null ? "Sandbox" : "Production",
    ...(typeof obfuscated === "string" && obfuscated.length > 0
      ? { accountToken: obfuscated.toLowerCase() }
      : {}),
  };
}

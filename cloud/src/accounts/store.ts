/** Lo común a las dos tiendas: productos de Frecu Pro y el resultado de una consulta. */
import type { Provider, Store, StoreEnvironment } from "./db";
import { ApiError } from "./http";
import type { FetchFn } from "./jwt";

export type ProPlan = "monthly" | "annual";

/** Productos de Frecu Pro y su plan. Cualquier otro → 422 `invalid_receipt`. */
export const PRO_PLANS: Readonly<Record<string, ProPlan>> = {
  frecu_pro_monthly: "monthly",
  frecu_pro_annual: "annual",
};

export function isProProduct(productId: unknown): productId is string {
  return typeof productId === "string" && Object.hasOwn(PRO_PLANS, productId);
}

/** Una suscripción tal como la confirma la tienda. */
export interface StorePurchase {
  store: Store;
  productId: string;
  expiresAt: number;
  /** Claves con que se guarda (la primera es la principal). */
  keys: string[];
  /** Id con que se vuelve a consultar la tienda (renovaciones). */
  lookupId: string;
  /** `Sandbox` para compras de prueba (App Review, TestFlight, testers de Play). */
  environment: StoreEnvironment;
  /**
   * La cuenta de Frecu con que se compró, si la app la informó:
   * `appAccountToken` (App Store) u `obfuscatedExternalAccountId` (Play).
   */
  accountToken?: string;
}

/**
 * El UUID que liga las compras a una cuenta de Frecu: la app lo pasa como
 * `appAccountToken` (iOS) y `obfuscatedAccountId` (Play) al comprar. Sale de
 * `provider` + `sub` (no del id de cuenta): quien borra la cuenta y vuelve a
 * entrar con el mismo Google o Apple recupera el mismo token.
 */
export async function storeAccountToken(provider: Provider, sub: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(`frecu-store-account:v1:${provider}:${sub}`),
  );
  const b = new Uint8Array(digest).slice(0, 16);
  b[6] = (b[6] & 0x0f) | 0x50; // versión 5 (derivado de un hash)
  b[8] = (b[8] & 0x3f) | 0x80; // variante RFC 4122
  const hex = Array.from(b, (x) => x.toString(16).padStart(2, "0")).join("");
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
}

/** `fetch` que convierte fallas de red en 502 `store_unavailable`. */
export async function storeFetch(fetchFn: FetchFn, url: string, init?: RequestInit): Promise<Response> {
  try {
    return await fetchFn(url, init);
  } catch (e) {
    console.warn(`Tienda sin respuesta: ${url}`, e);
    throw new ApiError("store_unavailable");
  }
}

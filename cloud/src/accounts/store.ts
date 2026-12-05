/** Lo común a las dos tiendas: productos de Frecu Pro y el resultado de una consulta. */
import type { Store } from "./db";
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

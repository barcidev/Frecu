/** Respuestas JSON de la API de cuentas (docs/cuentas.md): siempre `no-store`. */

export type ErrorCode =
  | "bad_request"
  | "invalid_token"
  | "no_session"
  | "taken"
  | "invalid_receipt"
  | "rate_limited"
  | "not_configured"
  | "store_unavailable";

const STATUS: Record<ErrorCode, number> = {
  bad_request: 400,
  invalid_token: 401,
  no_session: 401,
  taken: 409,
  invalid_receipt: 422,
  rate_limited: 429,
  not_configured: 503,
  store_unavailable: 502,
};

export function json(body: unknown, status = 200, headers: Record<string, string> = {}): Response {
  return Response.json(body, {
    status,
    headers: { "Cache-Control": "no-store", ...headers },
  });
}

export function apiError(code: ErrorCode, extra: Record<string, unknown> = {}): Response {
  const headers: Record<string, string> = code === "rate_limited" ? { "Retry-After": "60" } : {};
  return json({ error: code, ...extra }, STATUS[code], headers);
}

/** Error que corta una ruta con su respuesta de la API. */
export class ApiError extends Error {
  constructor(
    readonly code: ErrorCode,
    readonly extra: Record<string, unknown> = {},
  ) {
    super(code);
  }

  response(): Response {
    return apiError(this.code, this.extra);
  }
}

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

/** Tope del cuerpo de una petición (JSON o formulario). */
const MAX_BODY_BYTES = 16 * 1024;

export function requireConfig(ok: boolean): void {
  if (!ok) throw new ApiError("not_configured");
}

export async function readBody(request: Request): Promise<string> {
  const length = Number(request.headers.get("Content-Length") ?? "0");
  if (length > MAX_BODY_BYTES) throw new ApiError("bad_request");
  const bytes = await request.arrayBuffer();
  if (bytes.byteLength > MAX_BODY_BYTES) throw new ApiError("bad_request");
  return new TextDecoder().decode(bytes);
}

export async function readJson(request: Request): Promise<Record<string, unknown>> {
  const text = await readBody(request);
  try {
    const value: unknown = JSON.parse(text);
    if (typeof value === "object" && value !== null && !Array.isArray(value)) {
      return value as Record<string, unknown>;
    }
  } catch {
    // Cae al 400.
  }
  throw new ApiError("bad_request");
}

export function requireString(value: unknown, max: number): string {
  if (typeof value !== "string" || value.length === 0 || value.length > max) {
    throw new ApiError("bad_request");
  }
  return value;
}

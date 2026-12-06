/**
 * Credenciales de Cloudflare Realtime TURN para `POST /rooms/<id>/turn`.
 *
 * Viven fuera de `index.ts` porque workerd solo admite como exportaciones del
 * módulo principal los manejadores y las clases (P244).
 */

export const TURN_API = "https://rtc.live.cloudflare.com/v1/turn/keys";
export const CLOUDFLARE_STUN = "stun:stun.cloudflare.com:3478";
/**
 * Vida de las credenciales si `TURN_TTL_SECONDS` falta o no vale: 15 min. La
 * app y el invitado web las renuevan cada 10 min.
 */
export const DEFAULT_TURN_TTL_SECONDS = 15 * 60;
/** Tiempo máximo de espera a Cloudflare Realtime TURN (4 s). */
export const TURN_FETCH_TIMEOUT_MS = 4_000;
const MIN_TURN_TTL_SECONDS = 60;
const MAX_TURN_TTL_SECONDS = 24 * 60 * 60;

/** La vida de las credenciales: `TURN_TTL_SECONDS`, acotada entre 60 s y 24 h. */
export function turnTtl(env: Pick<Env, "TURN_TTL_SECONDS">): number {
  const raw = Number(env.TURN_TTL_SECONDS);
  if (!Number.isInteger(raw) || raw <= 0) return DEFAULT_TURN_TTL_SECONDS;
  return Math.min(Math.max(raw, MIN_TURN_TTL_SECONDS), MAX_TURN_TTL_SECONDS);
}

export async function turnCredentials(env: Env): Promise<Response> {
  if (!env.TURN_KEY_ID || !env.TURN_KEY) {
    return new Response("TURN no configurado", { status: 503 });
  }
  let upstream: Response;
  try {
    upstream = await fetch(
      `${TURN_API}/${encodeURIComponent(env.TURN_KEY_ID)}/credentials/generate`,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${env.TURN_KEY}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({ ttl: turnTtl(env) }),
        signal: AbortSignal.timeout(TURN_FETCH_TIMEOUT_MS),
      },
    );
  } catch {
    return new Response("TURN no disponible", { status: 502 });
  }
  if (!upstream.ok) {
    return new Response("TURN no disponible", { status: 502 });
  }

  let body: { iceServers?: unknown };
  try {
    body = await upstream.json();
  } catch {
    return new Response("TURN no disponible", { status: 502 });
  }
  // Cloudflare puede responder un objeto o una lista; la app recibe lista.
  const raw = body.iceServers;
  const iceServers: unknown[] = Array.isArray(raw)
    ? [...raw]
    : raw !== undefined && raw !== null
      ? [raw]
      : [];
  if (!iceServers.some(hasCloudflareStun)) {
    iceServers.push({ urls: [CLOUDFLARE_STUN] });
  }
  return Response.json(
    { iceServers },
    { headers: { "Cache-Control": "no-store" } },
  );
}

function hasCloudflareStun(server: unknown): boolean {
  if (typeof server !== "object" || server === null) return false;
  const urls = (server as { urls?: unknown }).urls;
  const list = Array.isArray(urls) ? urls : [urls];
  return list.some(
    (u) => typeof u === "string" && u.split("?")[0] === CLOUDFLARE_STUN,
  );
}

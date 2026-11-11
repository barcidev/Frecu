/**
 * Credenciales de Cloudflare Realtime TURN para `POST /rooms/<id>/turn`.
 *
 * Viven fuera de `index.ts` porque workerd solo admite como exportaciones del
 * módulo principal los manejadores y las clases (P244).
 */

export const TURN_API = "https://rtc.live.cloudflare.com/v1/turn/keys";
export const CLOUDFLARE_STUN = "stun:stun.cloudflare.com:3478";
const TURN_TTL_SECONDS = 86400;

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
        body: JSON.stringify({ ttl: TURN_TTL_SECONDS }),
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

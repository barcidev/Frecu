export { Alias } from "./alias";
export { Room } from "./room";
import { turnCredentials } from "./turn";

/** Id de sala: 32 hex (128 bits). */
const ROOM_ID = /^[0-9a-f]{32}$/;


export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    const parts = url.pathname.split("/").filter((p) => p.length > 0);

    if (parts[0] === "j" && parts.length === 2) {
      if (request.method !== "GET" && request.method !== "HEAD") {
        return methodNotAllowed("GET");
      }
      const id = parts[1];
      if (!ROOM_ID.test(id)) return badRequest();
      return guestPage(request, env);
    }

    if (parts[0] === "rooms" && parts.length === 3) {
      const [, id, action] = parts;
      if (!ROOM_ID.test(id)) return badRequest();
      const room = env.ROOMS.get(env.ROOMS.idFromName(id));

      if (action === "host" || action === "guest") {
        if (request.method !== "GET") return methodNotAllowed("GET");
        if (request.headers.get("Upgrade")?.toLowerCase() !== "websocket") {
          return new Response("Se esperaba un WebSocket", { status: 426 });
        }
        return room.fetch(request);
      }

      if (action === "turn") {
        if (request.method !== "POST") return methodNotAllowed("POST");
        if (!(await room.hasHost())) {
          return new Response("La sala no tiene anfitrión", { status: 404 });
        }
        return turnCredentials(env);
      }
    }

    return new Response("No encontrado", { status: 404 });
  },
} satisfies ExportedHandler<Env>;

/**
 * Página del invitado web (`build/public/invitado.html`). La página lee el id
 * de la ruta y el código del fragmento (`#c=…`), que el navegador nunca manda
 * al servidor: aquí no se toca, solo se le ponen sus cabeceras.
 */
async function guestPage(request: Request, env: Env): Promise<Response> {
  const url = new URL(request.url);
  const asset = await env.ASSETS.fetch(new URL("/invitado.html", url), {
    method: request.method,
  });
  if (!asset.ok) return new Response("No encontrado", { status: 404 });
  const ws = `${url.protocol === "http:" ? "ws" : "wss"}://${url.host}`;
  return new Response(request.method === "HEAD" ? null : asset.body, {
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      "Cache-Control": "public, max-age=300",
      "Referrer-Policy": "no-referrer",
      "X-Content-Type-Options": "nosniff",
      "Permissions-Policy": "microphone=(self), camera=(), geolocation=()",
      "Content-Security-Policy": [
        "default-src 'none'",
        "script-src 'self'",
        // Las pantallas del prototipo usan atributos style=; los scripts, nunca en línea.
        "style-src 'self' 'unsafe-inline'",
        "img-src 'self' data:",
        "font-src 'self'",
        `connect-src 'self' ${ws}`,
        "media-src 'self' blob:",
        "base-uri 'none'",
        "form-action 'none'",
        "frame-ancestors 'none'",
      ].join("; "),
    },
  });
}

function badRequest(): Response {
  return new Response("Id de sala inválido", { status: 400 });
}

function methodNotAllowed(allow: string): Response {
  return new Response("Método no permitido", {
    status: 405,
    headers: { Allow: allow },
  });
}

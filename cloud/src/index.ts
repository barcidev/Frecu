export { Alias } from "./alias";
export { Room } from "./room";
import { esc, noteFromSemitone } from "../guest/invite";
import { normalizeAlias, releaseAlias } from "./alias";
import { wellKnownRoute } from "./app_links";
import { ipOf, type Room, type RoomInfo } from "./room";
import { turnCredentials } from "./turn";
import type { IpFamily } from "./ip";

/** Id de sala: 32 hex (128 bits). */
const ROOM_ID = /^[0-9a-f]{32}$/;

/** Vista previa de los enlaces en los chats (Open Graph). */
const OG_DESCRIPTION =
  "Te invitaron a una frecu. Entra desde el navegador o con la app Frecu.";
const OG_IMAGE = "https://frecu.app/og.png";
/** Tipo y tamaño de [OG_IMAGE], para que el chat no tenga que bajarla para medirla. */
const OG_IMAGE_TYPE = "image/png";
const OG_IMAGE_WIDTH = "1200";
const OG_IMAGE_HEIGHT = "630";
const OG_FALLBACK_TITLE = "Frecu";


export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const parts = new URL(request.url).pathname.split("/").filter((p) => p.length > 0);
    const route = ROUTES[`${parts[0]}/${parts.length}`];
    // Las rutas fijas (`j`, `a`, `rooms`) van antes que el enlace corto.
    const response = route
      ? await route(request, env, parts)
      : await shortLinkRoute(request, env, parts);
    return response ?? new Response("No encontrado", { status: 404 });
  },
} satisfies ExportedHandler<Env>;

/** Una ruta fija; `undefined` si no aplica (404). */
type Route = (request: Request, env: Env, parts: string[]) => Promise<Response | undefined>;

/** Rutas fijas por «primer segmento/número de segmentos». */
const ROUTES: Record<string, Route> = {
  "j/2": guestRoute,
  "a/2": aliasRoute,
  "rooms/3": roomsRoute,
  ".well-known/2": wellKnownRoute,
};

/** `GET /j/<id>`: la página del invitado. */
async function guestRoute(request: Request, env: Env, parts: string[]): Promise<Response> {
  if (!isRead(request)) return methodNotAllowed("GET");
  if (!ROOM_ID.test(parts[1])) return badRequest();
  return guestPage(request, env);
}

/** `GET /a/<alias>`: los datos públicos de la frecu. */
async function aliasRoute(request: Request, env: Env, parts: string[]): Promise<Response> {
  if (!isRead(request)) return methodNotAllowed("GET");
  const alias = normalizeAlias(parts[1]);
  if (alias === undefined) return new Response("Alias inválido", { status: 400 });
  return aliasInfo(alias, env);
}

/** `/rooms/<id>/host|guest` (WebSocket) y `POST /rooms/<id>/turn`. */
async function roomsRoute(
  request: Request,
  env: Env,
  parts: string[],
): Promise<Response | undefined> {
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

  if (action === "turn") return turnRoute(request, env, room);
  return undefined;
}

/**
 * `POST /rooms/<id>/turn`: credenciales solo para quien tiene un socket en la
 * sala, con un límite por IP que se comprueba antes de despertarla.
 */
async function turnRoute(
  request: Request,
  env: Env,
  room: DurableObjectStub<Room>,
): Promise<Response> {
  if (request.method !== "POST") return methodNotAllowed("POST");
  const ip = ipOf(request);
  // El límite va antes de despertar a la sala.
  const { success } = await env.TURN_LIMITER.limit({ key: ip });
  if (!success) {
    return new Response("Demasiadas peticiones", {
      status: 429,
      headers: { "Retry-After": "60" },
    });
  }
  const access = await room.turnAccess(ip);
  if (access.kind === "no_host") {
    return new Response("La sala no tiene anfitrión", { status: 404 });
  }
  if (access.kind === "stranger") {
    // Sin la IP: mide cuántos miembros llegan por una familia con su socket
    // en la otra (IPv4↔IPv6), que la regla del /64 no cubre.
    console.warn(strangerLog(access.family, access.otherFamilyInRoom));
    return new Response("Solo para quien está en la frecu", { status: 403 });
  }
  return turnCredentials(env);
}

/** El `console.warn` de un `403` en `/turn`: familia de la petición, nunca la IP. */
function strangerLog(family: IpFamily | undefined, otherFamilyInRoom: boolean): string {
  const base = "TURN negado: la IP no tiene socket en la sala";
  if (family === undefined) return `${base} (petición con IP ilegible)`;
  const other = family === 4 ? 6 : 4;
  return `${base} (petición IPv${family}; la sala tiene sockets IPv${other}: ${otherFamilyInRoom ? "sí" : "no"})`;
}

/** `GET /<alias>`: el enlace corto, con la vista previa de la frecu. */
async function shortLinkRoute(
  request: Request,
  env: Env,
  parts: string[],
): Promise<Response | undefined> {
  const alias = parts.length === 1 ? normalizeAlias(parts[0]) : undefined;
  if (alias === undefined) return undefined;
  if (!isRead(request)) return methodNotAllowed("GET");
  const info = await lookupAlias(alias, env);
  return guestPage(request, env, previewTitle(info));
}

function isRead(request: Request): boolean {
  return request.method === "GET" || request.method === "HEAD";
}

/** Datos públicos de la frecu que tiene [alias] ahora. */
interface AliasInfo extends RoomInfo {
  room: string;
}

/**
 * La frecu que tiene [alias], o `undefined` si está libre. Si la sala ya no
 * lo reconoce (se cerró o nunca lo guardó), lo libera.
 */
async function lookupAlias(alias: string, env: Env): Promise<AliasInfo | undefined> {
  const roomId = await env.ALIAS.get(env.ALIAS.idFromName(alias)).roomId();
  if (roomId === null) return undefined;
  const info = await env.ROOMS.get(env.ROOMS.idFromName(roomId)).publicInfo();
  if (info?.alias !== alias) {
    await releaseAlias(env.ALIAS, alias, roomId);
    return undefined;
  }
  return {
    room: info.room,
    ...(info.name === undefined ? {} : { name: info.name }),
    ...(info.n === undefined ? {} : { n: info.n }),
  };
}

/** `GET /a/<alias>`: `{room, name?, n?}` sin caché, o 404. Nunca el código. */
async function aliasInfo(alias: string, env: Env): Promise<Response> {
  const info = await lookupAlias(alias, env);
  if (info === undefined) {
    return new Response("Esta frecu no está al aire", {
      status: 404,
      headers: { "Cache-Control": "no-store" },
    });
  }
  return Response.json(info, {
    headers: { "Cache-Control": "no-store", "X-Content-Type-Options": "nosniff" },
  });
}

/** «<nombre> · <nota>» (Mi₅) para la vista previa; «Frecu» sin datos. */
export function previewTitle(info: RoomInfo | undefined): string {
  const note = info?.n === undefined ? undefined : noteLabel(info.n);
  const parts = [info?.name, note].filter((p): p is string => p !== undefined);
  return parts.length === 0 ? OG_FALLBACK_TITLE : parts.join(" · ");
}

/** La nota en español con la octava en subíndice: Mi₅. */
function noteLabel(semitone: number): string {
  const note = noteFromSemitone(semitone, "es");
  const octave = String(note.oct).replace(/[0-9]/g, (d) =>
    String.fromCharCode(0x2080 + Number(d)),
  );
  return `${note.name}${octave}`;
}

/** Pone el título y las metas Open Graph de la vista previa, escapados. */
function withPreview(page: Response, title: string): Response {
  const metas = [
    ["og:type", "website"],
    ["og:site_name", "Frecu"],
    ["og:title", title],
    ["og:description", OG_DESCRIPTION],
    ["og:image", OG_IMAGE],
    ["og:image:type", OG_IMAGE_TYPE],
    ["og:image:width", OG_IMAGE_WIDTH],
    ["og:image:height", OG_IMAGE_HEIGHT],
  ]
    .map(([property, content]) => `<meta property="${property}" content="${esc(content)}">`)
    .concat('<meta name="twitter:card" content="summary_large_image">')
    .join("\n");
  return new HTMLRewriter()
    .on("title", { element: (el) => void el.setInnerContent(esc(title), { html: true }) })
    .on("head", { element: (el) => void el.append(`${metas}\n`, { html: true }) })
    .transform(page);
}

/**
 * Página del invitado web (`build/public/invitado.html`). La página lee el id
 * (o el alias) de la ruta y el código del fragmento (`#c=…`), que el navegador
 * nunca manda al servidor. Siempre lleva el título y las metas Open Graph: con
 * [aliasTitle] (enlace corto), el de la frecu y sin caché; sin él (`/j/<id>`,
 * donde el servidor no sabe nada de la frecu), «Frecu» y caché pública.
 */
async function guestPage(request: Request, env: Env, aliasTitle?: string): Promise<Response> {
  const url = new URL(request.url);
  const asset = await env.ASSETS.fetch(new URL("/invitado.html", url), {
    method: request.method,
  });
  if (!asset.ok) return new Response("No encontrado", { status: 404 });
  const ws = `${url.protocol === "http:" ? "ws" : "wss"}://${url.host}`;
  const body =
    request.method === "HEAD"
      ? null
      : withPreview(new Response(asset.body, asset), aliasTitle ?? OG_FALLBACK_TITLE).body;
  return new Response(body, {
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      // Un alias cambia de frecu: su vista previa no se guarda.
      "Cache-Control": aliasTitle === undefined ? "public, max-age=300" : "no-store",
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

export { Alias } from "./alias";
export { Room } from "./room";
import { esc, noteFromSemitone } from "../guest/invite";
import { accountsRoute, ownValue } from "./accounts/routes";
import { normalizeAlias, releaseAlias } from "./alias";
import { appConfigRoute } from "./app_config";
import { wellKnownRoute } from "./app_links";
import { ipNetwork, type IpFamily } from "./ip";
import { ipOf, type Room, type RoomInfo } from "./room";
import { turnCredentials } from "./turn";

/** Id de sala: 32 hex (128 bits). */
const ROOM_ID = /^[0-9a-f]{32}$/;

/** Semver `major.minor.patch` con sufijo opcional (`+build` o `-pre`). */
const SEMVER = /^(\d+)\.(\d+)\.(\d+)(?:[-+].*)?$/;

/** Orígenes permitidos para upgrades WebSocket (además del propio origen y ausencia de `Origin`). */
const ALLOWED_WS_ORIGINS = new Set([
  "https://join.frecu.app",
  "https://staging-join.frecu.app",
]);

/** Cabeceras de seguridad aplicadas a toda respuesta HTTP del Worker. */
const HSTS_VALUE = "max-age=31536000; includeSubDomains";

/** TTL de caché breve en edge (`caches.default`) para `GET /<alias>`. */
const SHORT_LINK_CACHE_TTL = 5;

/** Vista previa de los enlaces en los chats (Open Graph). */
const OG_DESCRIPTION =
  "Te invitaron a una frecu. Entra desde el navegador o con la app Frecu.";
const OG_IMAGE = "https://frecu.app/og.png";
const OG_IMAGE_TYPE = "image/png";
const OG_IMAGE_WIDTH = "1200";
const OG_IMAGE_HEIGHT = "630";
const OG_FALLBACK_TITLE = "Frecu";

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const response = await handleRequest(request, env);
    return withSecurityHeaders(response);
  },
} satisfies ExportedHandler<Env>;

async function handleRequest(request: Request, env: Env): Promise<Response> {
  const parts = new URL(request.url).pathname.split("/").filter((p) => p.length > 0);
  if (parts.length === 1 && parts[0] === "healthz") return healthzRoute(request);

  const upgradeNeeded = checkAppVersion(request, env.MIN_APP_VERSION);
  if (upgradeNeeded !== undefined) return upgradeNeeded;

  const route = ownValue(ROUTES, `${parts[0]}/${parts.length}`);
  const response = route
    ? await route(request, env, parts)
    : await shortLinkRoute(request, env, parts);
  return response ?? new Response("No encontrado", { status: 404 });
}

type Route = (request: Request, env: Env, parts: string[]) => Promise<Response | undefined>;

const ROUTES: Record<string, Route> = {
  "j/2": guestRoute,
  "a/2": aliasRoute,
  "rooms/3": roomsRoute,
  ".well-known/2": wellKnownRoute,
  // Configuración remota de la app (src/app_config.ts).
  "config/1": appConfigRoute,
  "invitado.html/1": async () => new Response("No encontrado", { status: 404 }),
  // Cuentas y Frecu Pro (src/accounts/routes.ts, docs/cuentas.md).
  "auth/2": accountsRoute,
  "auth/3": accountsRoute,
  "account/1": accountsRoute,
  "pro/2": accountsRoute,
  "store/3": accountsRoute,
};

/** `GET /healthz`: comprobación ligera sin despertar Durable Objects. */
function healthzRoute(request: Request): Response {
  if (!isRead(request)) return methodNotAllowed("GET, HEAD");
  const body = request.method === "HEAD" ? null : JSON.stringify({ ok: true });
  return new Response(body, {
    status: 200,
    headers: {
      "Content-Type": "application/json",
      "Cache-Control": "no-store",
    },
  });
}

/** `GET /j/<id>`: la página del invitado. */
async function guestRoute(request: Request, env: Env, parts: string[]): Promise<Response> {
  if (!isRead(request)) return methodNotAllowed("GET");
  if (!ROOM_ID.test(parts[1])) return badRequest();
  return guestPage(request, env);
}

/** `GET /a/<alias>`: los datos públicos de la frecu, con límite por red/IP. */
async function aliasRoute(request: Request, env: Env, parts: string[]): Promise<Response> {
  if (!isRead(request)) return methodNotAllowed("GET");
  const alias = normalizeAlias(parts[1]);
  if (alias === undefined) return new Response("Alias inválido", { status: 400 });
  if (!(await allowRate(env.ALIAS_LIMITER, request))) return tooManyRequests();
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

  if (action === "host" || action === "guest") {
    if (request.method !== "GET") return methodNotAllowed("GET");
    if (request.headers.get("Upgrade")?.toLowerCase() !== "websocket") {
      return new Response("Se esperaba un WebSocket", { status: 426 });
    }
    if (!isAllowedWsOrigin(request)) {
      return new Response("Origen no permitido", { status: 403 });
    }
    if (!(await allowRate(env.ROOM_LIMITER, request))) return tooManyRequests();
    const room = env.ROOMS.get(env.ROOMS.idFromName(id));
    return room.fetch(request);
  }

  if (action === "turn") return turnRoute(request, env, id);
  return undefined;
}

/**
 * `POST /rooms/<id>/turn`: credenciales solo para miembros admitidos, con
 * límite por red (la IPv4 exacta o el /64 de IPv6, como la sala reconoce a
 * sus miembros) y una cuota por sala ([Room.turnAccess]).
 */
async function turnRoute(request: Request, env: Env, roomId: string): Promise<Response> {
  if (request.method !== "POST") return methodNotAllowed("POST");
  if (!(await allowRate(env.TURN_LIMITER, request))) return tooManyRequests();
  const room = env.ROOMS.get(env.ROOMS.idFromName(roomId));
  const access = await room.turnAccess(ipOf(request));
  if (access.kind === "no_host") {
    return new Response("La sala no tiene anfitrión", { status: 404 });
  }
  if (access.kind === "quota") {
    console.warn("TURN negado: la sala agotó su cuota de credenciales por hora");
    return tooManyRequests(access.retryAfter);
  }
  if (access.kind === "stranger") {
    console.warn(strangerLog(access.family, access.otherFamilyInRoom));
    return new Response("Solo para quien está en la frecu", { status: 403 });
  }
  return turnCredentials(env);
}

function strangerLog(family: IpFamily | undefined, otherFamilyInRoom: boolean): string {
  const base = "TURN negado: la IP no tiene socket en la sala";
  if (family === undefined) return `${base} (petición con IP ilegible)`;
  const other = family === 4 ? 6 : 4;
  return `${base} (petición IPv${family}; la sala tiene sockets IPv${other}: ${otherFamilyInRoom ? "sí" : "no"})`;
}

/** `GET /<alias>`: enlace corto con vista previa, caché breve de 5 s y 404 si no existe. */
async function shortLinkRoute(
  request: Request,
  env: Env,
  parts: string[],
): Promise<Response | undefined> {
  const alias = parts.length === 1 ? normalizeAlias(parts[0]) : undefined;
  if (alias === undefined) return undefined;
  if (!isRead(request)) return methodNotAllowed("GET");
  if (!(await allowRate(env.ALIAS_LIMITER, request))) return tooManyRequests();

  const cacheKey = shortLinkCacheKey(request, alias);
  if (request.method === "GET") {
    const cached = await readShortLinkCache(cacheKey);
    if (cached !== undefined) return cached;
  }

  const info = await lookupAlias(alias, env);
  const missing = info === undefined;
  const page = await guestPage(request, env, {
    aliasTitle: previewTitle(info),
    status: missing ? 404 : 200,
    cacheControl: missing ? "public, max-age=10" : "no-store",
  });
  if (request.method === "GET") await writeShortLinkCache(cacheKey, page);
  return page;
}

function shortLinkCacheKey(request: Request, alias: string): Request {
  return new Request(`${new URL(request.url).origin}/${alias}`, { method: "GET" });
}

async function readShortLinkCache(cacheKey: Request): Promise<Response | undefined> {
  try {
    const hit = await caches.default.match(cacheKey);
    if (!hit) return undefined;
    const headers = new Headers(hit.headers);
    headers.set("Cache-Control", hit.status === 404 ? "public, max-age=10" : "no-store");
    return new Response(hit.body, { status: hit.status, headers });
  } catch {
    return undefined;
  }
}

async function writeShortLinkCache(cacheKey: Request, response: Response): Promise<void> {
  try {
    const clone = response.clone();
    const headers = new Headers(clone.headers);
    headers.set("Cache-Control", `public, max-age=${SHORT_LINK_CACHE_TTL}`);
    await caches.default.put(
      cacheKey,
      new Response(clone.body, { status: clone.status, headers }),
    );
  } catch {
    // En entornos sin Cache API o con restricciones de origen, continúa sin caché.
  }
}

async function allowRate(limiter: RateLimit, request: Request): Promise<boolean> {
  const key = ipNetwork(ipOf(request)).key;
  const { success } = await limiter.limit({ key });
  return success;
}

function isRead(request: Request): boolean {
  return request.method === "GET" || request.method === "HEAD";
}

interface AliasInfo extends RoomInfo {
  room: string;
}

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
    headers: { "Cache-Control": "no-store" },
  });
}

/** «<nombre> · <nota>» (Mi₅) para la vista previa; «Frecu» sin datos. */
export function previewTitle(info: RoomInfo | undefined): string {
  const note = info?.n === undefined ? undefined : noteLabel(info.n);
  const parts = [info?.name, note].filter((p): p is string => p !== undefined);
  return parts.length === 0 ? OG_FALLBACK_TITLE : parts.join(" · ");
}

function noteLabel(semitone: number): string {
  const note = noteFromSemitone(semitone, "es");
  const octave = String(note.oct).replace(/[0-9]/g, (d) =>
    String.fromCharCode(0x2080 + Number(d)),
  );
  return `${note.name}${octave}`;
}

function withPreview(page: Response, title: string, allowDebug: boolean): Response {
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
  const rewriter = new HTMLRewriter()
    .on("title", { element: (el) => void el.setInnerContent(esc(title), { html: true }) })
    .on("head", { element: (el) => void el.append(`${metas}\n`, { html: true }) });
  if (allowDebug) {
    rewriter.on("html", { element: (el) => void el.setAttribute("data-debug", "1") });
  }
  return rewriter.transform(page);
}

interface GuestPageOptions {
  aliasTitle?: string;
  status?: number;
  cacheControl?: string;
}

async function guestPage(
  request: Request,
  env: Env,
  opts: GuestPageOptions = {},
): Promise<Response> {
  const url = new URL(request.url);
  const asset = await env.ASSETS.fetch(new URL("/invitado.html", url), {
    method: request.method,
  });
  if (!asset.ok) return new Response("No encontrado", { status: 404 });
  const ws = `${url.protocol === "http:" ? "ws" : "wss"}://${url.host}`;
  const allowDebug = String(env.ALLOW_DIAG) === "1";
  const body =
    request.method === "HEAD"
      ? null
      : withPreview(
          new Response(asset.body, asset),
          opts.aliasTitle ?? OG_FALLBACK_TITLE,
          allowDebug,
        ).body;
  const cacheControl =
    opts.cacheControl ?? (opts.aliasTitle === undefined ? "public, max-age=300" : "no-store");
  return new Response(body, {
    status: opts.status ?? 200,
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      "Cache-Control": cacheControl,
      "Referrer-Policy": "no-referrer",
      "Permissions-Policy": "microphone=(self), camera=(), geolocation=()",
      "Content-Security-Policy": [
        "default-src 'none'",
        "script-src 'self'",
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

/** Valida `Origin` en upgrades WebSocket: ausente (nativo), propio origen, dominios Frecu o localhost en pruebas. */
function isAllowedWsOrigin(request: Request): boolean {
  const origin = request.headers.get("Origin");
  if (origin === null) return true;
  const reqUrl = new URL(request.url);
  if (origin === reqUrl.origin || ALLOWED_WS_ORIGINS.has(origin)) return true;
  return isLocalTestOrigin(origin, reqUrl.hostname);
}

function isLocalTestOrigin(origin: string, requestHost: string): boolean {
  if (!isTestHost(requestHost)) return false;
  try {
    const host = new URL(origin).hostname;
    return host === "localhost" || host === "127.0.0.1";
  } catch {
    return false;
  }
}

function isTestHost(host: string): boolean {
  return host === "localhost" || host === "127.0.0.1" || host.endsWith(".test");
}

/** Si `X-Frecu-App-Version` viene presente y es menor a `minVersion`, responde `426`. */
function checkAppVersion(request: Request, minVersion: string | undefined): Response | undefined {
  const clientRaw = request.headers.get("X-Frecu-App-Version")?.trim();
  if (!clientRaw || !minVersion) return undefined;
  const client = parseSemver(clientRaw);
  const min = parseSemver(minVersion);
  if (!client || !min || compareSemver(client, min) >= 0) return undefined;
  return Response.json(
    { error: "upgrade_required", minVersion },
    { status: 426, headers: { "Cache-Control": "no-store" } },
  );
}

function parseSemver(version: string): [number, number, number] | undefined {
  const m = SEMVER.exec(version);
  return m ? [Number(m[1]), Number(m[2]), Number(m[3])] : undefined;
}

function compareSemver(a: [number, number, number], b: [number, number, number]): number {
  for (let i = 0; i < 3; i++) {
    if (a[i] !== b[i]) return a[i] - b[i];
  }
  return 0;
}

/** Añade HSTS y X-Content-Type-Options a toda respuesta HTTP (salvo 101 WebSocket). */
function withSecurityHeaders(response: Response): Response {
  if (response.status === 101) return response;
  const headers = new Headers(response.headers);
  headers.set("Strict-Transport-Security", HSTS_VALUE);
  headers.set("X-Content-Type-Options", "nosniff");
  return new Response(response.body, {
    status: response.status,
    statusText: response.statusText,
    headers,
  });
}

function tooManyRequests(retryAfterSeconds = 60): Response {
  return new Response("Demasiadas peticiones", {
    status: 429,
    headers: { "Retry-After": String(retryAfterSeconds) },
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

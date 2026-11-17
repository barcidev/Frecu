import { DurableObject } from "cloudflare:workers";
import { releaseAlias, reserveAlias } from "./alias";
import { type IpFamily, ipNetwork } from "./ip";

/** Tamaño máximo de un mensaje de texto, en bytes. */
export const MAX_MESSAGE_BYTES = 64 * 1024;

/** Tope de invitados con `join` simultáneos por sala. */
export const MAX_GUESTS = 16;

/** Tope de sockets de invitado que aún no enviaron su `join`. */
export const MAX_PENDING_GUESTS = 16;

/** Plazo para que un socket de invitado envíe su `join`; si no, se cierra. */
export const JOIN_TIMEOUT_MS = 10 * 1000;

/** Cierre de un socket de invitado que no empezó con un `join` a tiempo. */
const NO_JOIN_CODE = 1008;

/** Cierre de un `join` que llega con la sala ya llena. */
const FULL_CODE = 1013;

/**
 * Latido corto de los invitados: el Durable Object lo responde solo
 * ([BEAT_ACK]) sin despertar ni llegar al anfitrión.
 */
export const BEAT = '{"type":"beat"}';
export const BEAT_ACK = '{"type":"beat_ack"}';

/** Tiempo sin anfitrión tras el cual la sala olvida su secreto. */
export const IDLE_CLEANUP_MS = 24 * 60 * 60 * 1000;

/**
 * Gracia tras caer un anfitrión con turno: los invitados siguen abiertos
 * mientras el sucesor toma la sala.
 */
export const HOST_GRACE_MS = 10 * 1000;

/**
 * Código con que el anfitrión cierra su socket al cerrar la frecu a propósito:
 * la sala se cierra sin gracia ni traspaso.
 */
export const HOST_CLOSED_CODE = 4001;

/** Aviso a los invitados de que el anfitrión se cayó y empieza la gracia. */
const HOST_LOST = JSON.stringify({ t: "host_lost" });

/** Largo máximo del nombre público de la frecu (`room_info`). */
export const ROOM_INFO_NAME_MAX = 60;

/** Semitonos de la nota de la frecu (0–23 desde Do4), como `RoomNote`. */
const NOTE_SEMITONES = 24;

/** Turno: entero de 1 en adelante. */
const TERM = /^[1-9][0-9]{0,8}$/;

const HOST_TAG = "host";
const GUEST_TAG = "guest";
const SECRET_KEY = "secretHash";
const TERM_KEY = "term";
const GRACE_KEY = "grace";
const ROOM_ID_KEY = "roomId";
const ALIAS_KEY = "alias";
const INFO_KEY = "info";
/** La frecu se cerró a propósito: no la retoma nadie. */
const CLOSED_KEY = "closed";

/** Lo que cualquiera con el alias puede ver de la frecu (sin el código). */
export interface RoomInfo {
  name?: string;
  /** Semitonos de la nota (0–23 desde Do4). */
  n?: number;
}

/** Datos públicos de la sala para `GET /a/<alias>`. */
export interface PublicRoomInfo extends RoomInfo {
  room: string;
  alias?: string;
}

/**
 * `k`: hash de la IP exacta del socket ([ipKey]), el del sobre `open`. `n`:
 * hash de su red ([ipNetwork]: la IPv4 exacta o el /64 de la IPv6) y `f`: su
 * familia, para `POST /turn`; nunca se guarda la IP en claro. Un invitado
 * está `pending` desde que llega (`at`) hasta su `join`: no ocupa plaza ni
 * el anfitrión sabe de él.
 */
type Attachment =
  | ({ role: "host"; retired?: boolean; term?: number } & IpKeys)
  | ({ role: "guest"; c: string; closing?: boolean; pending?: boolean; at?: number } & IpKeys);

/** Los hashes de la IP de un socket ([ipKeys]). */
interface IpKeys {
  k?: string;
  n?: string;
  f?: IpFamily;
}

/**
 * Quién pide `POST /turn`: alguien de la sala, una sala sin anfitrión o un
 * extraño, con su familia de IP y si la sala tiene sockets de la otra (para
 * medir a los miembros que llegan por IPv4 con socket IPv6 o al revés).
 */
export type TurnAccess =
  | { kind: "member" }
  | { kind: "no_host" }
  | { kind: "stranger"; family?: IpFamily; otherFamilyInRoom: boolean };

/**
 * Una sala: relé en estrella entre un anfitrión y sus invitados.
 *
 * El anfitrión es la autoridad de la frecu (valida el código, asigna ids,
 * enruta). Aquí solo se guarda el SHA-256 del secreto del anfitrión y se
 * pasan sobres `open` / `msg` / `close`. Los invitados nunca se hablan entre
 * sí.
 *
 * El anfitrión que se conecta con su turno (`term`) admite traspaso: si se
 * cae, sus invitados esperan [HOST_GRACE_MS] a que otro con el mismo secreto
 * y un turno mayor tome la sala. Un turno menor que el vigente se rechaza.
 *
 * Mientras está al aire, la sala tiene un alias corto (`7KQ2X9`) reservado en
 * el Durable Object `Alias`: se le manda al anfitrión al conectar (el mismo al
 * reconectar o en un traspaso) y se libera cuando la frecu se cierra. El
 * anfitrión publica el nombre y la nota con `room_info`, que no se reenvía.
 */
export class Room extends DurableObject<Env> {
  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env);
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair(BEAT, BEAT_ACK));
  }

  /**
   * Si [ip] es de la red de un socket abierto en la sala (el anfitrión vigente
   * o un invitado que no se fue): la misma IPv4 o el mismo /64 de IPv6. Así
   * solo los miembros reciben credenciales TURN. Un socket sin `n` (abierto
   * antes de guardarlo) se compara por la IP exacta.
   */
  async turnAccess(ip: string): Promise<TurnAccess> {
    const host = this.currentHost();
    if (host === undefined) return { kind: "no_host" };
    const keys = await ipKeys(ip);
    const sockets = [host, ...this.openGuests()].map(attachmentOf);
    const member = sockets.some((att) =>
      att?.n === undefined ? att?.k === keys.k : att.n === keys.n,
    );
    if (member) return { kind: "member" };
    const otherFamilyInRoom =
      keys.f !== undefined && sockets.some((att) => att?.f !== undefined && att.f !== keys.f);
    return { kind: "stranger", family: keys.f, otherFamilyInRoom };
  }

  /** El id, el alias y los datos públicos de la sala (`undefined` si no tiene id). */
  async publicInfo(): Promise<PublicRoomInfo | undefined> {
    const room = await this.ctx.storage.get<string>(ROOM_ID_KEY);
    if (room === undefined) return undefined;
    const alias = await this.ctx.storage.get<string>(ALIAS_KEY);
    const info = (await this.ctx.storage.get<RoomInfo>(INFO_KEY)) ?? {};
    return { room, ...(alias === undefined ? {} : { alias }), ...info };
  }

  override async fetch(request: Request): Promise<Response> {
    const role = new URL(request.url).pathname.split("/").pop();
    if (role === "host") return this.acceptHost(request);
    if (role === "guest") return this.acceptGuest(request);
    return new Response("No encontrado", { status: 404 });
  }

  private async acceptHost(request: Request): Promise<Response> {
    const params = new URL(request.url).searchParams;
    const claim = parseHostClaim(params.get("secret"), params.get("term"));
    if (claim instanceof Response) return claim;
    if (await this.ctx.storage.get<boolean>(CLOSED_KEY)) {
      return new Response("Frecu cerrada", { status: 410 });
    }
    const refused =
      (await this.checkSecret(claim.secret)) ?? (await this.checkTerm(claim.term));
    if (refused !== undefined) return refused;

    // Un anfitrión que reconecta, o el sucesor que toma la sala, reemplaza
    // la conexión anterior; los invitados se cierran (volverán a entrar).
    for (const old of this.ctx.getWebSockets(HOST_TAG)) {
      old.serializeAttachment({ role: "host", retired: true });
      safeClose(old, 4000, "Anfitrión reemplazado");
    }
    this.closeAllGuests(1012, "Anfitrión reconectado");

    const [client, server] = Object.values(new WebSocketPair());
    this.ctx.acceptWebSocket(server, [HOST_TAG]);
    server.serializeAttachment({
      role: "host",
      term: claim.term,
      ...(await ipKeys(ipOf(request))),
    } satisfies Attachment);
    await this.ctx.storage.delete(GRACE_KEY);
    await this.ctx.storage.deleteAlarm();
    const alias = await this.ensureAlias(roomIdOf(request));
    if (alias !== undefined) server.send(JSON.stringify({ t: "alias", alias }));
    return new Response(null, { status: 101, webSocket: client });
  }

  /**
   * El alias de la sala: el que ya tiene o uno nuevo reservado. Si la reserva
   * falla, el anfitrión entra igual, sin alias.
   */
  private async ensureAlias(roomId: string): Promise<string | undefined> {
    await this.ctx.storage.put(ROOM_ID_KEY, roomId);
    const current = await this.ctx.storage.get<string>(ALIAS_KEY);
    if (current !== undefined) return current;
    try {
      const alias = await reserveAlias(this.env.ALIAS, roomId);
      if (alias !== undefined) await this.ctx.storage.put(ALIAS_KEY, alias);
      else console.warn("Sin alias libre para la sala");
      return alias;
    } catch (e) {
      console.error("No se pudo reservar el alias", e);
      return undefined;
    }
  }

  /** La frecu se cerró: libera su alias y olvida sus datos públicos. */
  private async releaseAlias(): Promise<void> {
    const alias = await this.ctx.storage.get<string>(ALIAS_KEY);
    const roomId = await this.ctx.storage.get<string>(ROOM_ID_KEY);
    await this.ctx.storage.delete([ALIAS_KEY, INFO_KEY]);
    if (alias === undefined || roomId === undefined) return;
    try {
      await releaseAlias(this.env.ALIAS, alias, roomId);
    } catch (e) {
      // `GET /a/<alias>` lo libera al ver que la sala ya no lo reconoce.
      console.error("No se pudo liberar el alias", e);
    }
  }

  /** El primero reclama la sala con su secreto; otro secreto → 403. */
  private async checkSecret(secret: string): Promise<Response | undefined> {
    const hash = await sha256Hex(secret);
    const stored = await this.ctx.storage.get<string>(SECRET_KEY);
    if (stored === undefined) {
      await this.ctx.storage.put(SECRET_KEY, hash);
    } else if (stored !== hash) {
      return new Response("La sala pertenece a otro anfitrión", {
        status: 403,
      });
    }
    return undefined;
  }

  /**
   * Un turno menor que el vigente → 409; uno mayor pasa a ser el vigente.
   * Sin turno (app anterior) cuenta como 0.
   */
  private async checkTerm(term: number | undefined): Promise<Response | undefined> {
    const current = (await this.ctx.storage.get<number>(TERM_KEY)) ?? 0;
    if ((term ?? 0) < current) {
      return new Response("Otro anfitrión lleva la sala con un turno mayor", {
        status: 409,
      });
    }
    if (term !== undefined && term > current) {
      await this.ctx.storage.put(TERM_KEY, term);
    }
    return undefined;
  }

  private async acceptGuest(request: Request): Promise<Response> {
    const host = this.currentHost();
    if (host === undefined) {
      return new Response("La sala no tiene anfitrión", { status: 404 });
    }
    if (this.openGuests().length >= MAX_GUESTS) {
      return new Response("Sala llena", { status: 503 });
    }
    if (this.pendingGuests().length >= MAX_PENDING_GUESTS) {
      return new Response("Demasiadas conexiones sin join", { status: 503 });
    }

    const c = randomId();
    const keys = await ipKeys(ipOf(request));
    const at = Date.now();

    const [client, server] = Object.values(new WebSocketPair());
    this.ctx.acceptWebSocket(server, [GUEST_TAG, guestTag(c)]);
    server.serializeAttachment({ role: "guest", c, ...keys, pending: true, at } satisfies Attachment);
    await this.scheduleJoinDeadline(at + JOIN_TIMEOUT_MS);
    return new Response(null, { status: 101, webSocket: client });
  }

  /** La alarma suena a [deadline] salvo que ya haya una antes. */
  private async scheduleJoinDeadline(deadline: number): Promise<void> {
    const current = await this.ctx.storage.getAlarm();
    if (current === null || current > deadline) await this.ctx.storage.setAlarm(deadline);
  }

  /**
   * El primer mensaje de un invitado pendiente: con un `join` y plaza, el
   * anfitrión recibe `open` y ese `join`; si no, se cierra sin avisarle.
   */
  private admit(ws: WebSocket, att: Extract<Attachment, { role: "guest" }>, message: string): void {
    if (parseEnvelope(message)?.type !== "join") {
      this.dropGuest(ws, NO_JOIN_CODE, "Se esperaba join");
      return;
    }
    const host = this.currentHost();
    if (host === undefined || this.openGuests().length >= MAX_GUESTS) {
      this.dropGuest(ws, FULL_CODE, "Sala llena");
      return;
    }
    const { c, k, n, f } = att;
    ws.serializeAttachment({ role: "guest", c, k, n, f } satisfies Attachment);
    host.send(JSON.stringify({ t: "open", c, k }));
    host.send(JSON.stringify({ t: "msg", c, d: message }));
  }

  /** Cierra a los pendientes sin `join` en plazo y programa al siguiente. */
  private async expirePending(): Promise<void> {
    const now = Date.now();
    let next: number | undefined;
    for (const ws of this.pendingGuests()) {
      const att = attachmentOf(ws);
      if (att?.role !== "guest") continue;
      const deadline = (att.at ?? 0) + JOIN_TIMEOUT_MS;
      if (deadline <= now) this.dropGuest(ws, NO_JOIN_CODE, "Sin join a tiempo");
      else next = Math.min(next ?? deadline, deadline);
    }
    if (next !== undefined) await this.ctx.storage.setAlarm(next);
  }

  override async webSocketMessage(
    ws: WebSocket,
    message: string | ArrayBuffer,
  ): Promise<void> {
    const att = attachmentOf(ws);
    if (att === undefined) return;

    if (typeof message !== "string") {
      // Solo texto: el protocolo de Frecu es JSON.
      if (att.role === "guest") this.dropGuest(ws, 1003, "Solo texto");
      return;
    }
    if (utf8Length(message) > MAX_MESSAGE_BYTES) {
      if (att.role === "guest") this.dropGuest(ws, 1009, "Mensaje demasiado grande");
      return;
    }

    if (att.role === "guest") {
      if (att.closing) return;
      if (att.pending) return this.admit(ws, att, message);
      this.currentHost()?.send(JSON.stringify({ t: "msg", c: att.c, d: message }));
      return;
    }

    if (att.retired) return;
    await this.onHostEnvelope(parseEnvelope(message));
  }

  /** Un sobre del anfitrión: `room_info`, o `msg` / `close` hacia un invitado. */
  private async onHostEnvelope(envelope: Record<string, unknown> | undefined): Promise<void> {
    if (envelope === undefined) return;
    const { t, c, d } = envelope;
    if (t === "room_info") {
      await this.ctx.storage.put(INFO_KEY, parseRoomInfo(envelope));
      return;
    }
    if (typeof c !== "string") return;
    const guest = this.guestById(c);
    if (guest === undefined) return;
    if (t === "msg" && typeof d === "string") {
      try {
        guest.send(d);
      } catch {
        // El invitado ya se fue; su cierre llegará por webSocketClose.
      }
    } else if (t === "close") {
      this.dropGuest(guest, 1000, "Cerrado por el anfitrión", false);
    }
  }

  override async webSocketClose(
    ws: WebSocket,
    code: number,
    reason: string,
  ): Promise<void> {
    safeClose(ws, code === 1005 || code === 1006 ? 1000 : code, reason);
    await this.onGone(ws, code);
  }

  override async webSocketError(ws: WebSocket): Promise<void> {
    safeClose(ws, 1011, "Error");
    await this.onGone(ws);
  }

  override async alarm(): Promise<void> {
    if (this.currentHost() !== undefined) return this.expirePending();
    if (await this.ctx.storage.get<boolean>(GRACE_KEY)) {
      // Nadie tomó la sala en la gracia: se cierra como sin traspaso.
      await this.ctx.storage.delete(GRACE_KEY);
      this.closeAllGuests(1001, "El anfitrión no volvió");
      await this.releaseAlias();
      await this.ctx.storage.setAlarm(Date.now() + IDLE_CLEANUP_MS);
      return;
    }
    await this.releaseAlias();
    await this.ctx.storage.deleteAll();
  }

  private async onGone(ws: WebSocket, code?: number): Promise<void> {
    const att = attachmentOf(ws);
    if (att === undefined) return;
    if (att.role === "guest") {
      if (att.closing) return;
      ws.serializeAttachment({ ...att, closing: true } satisfies Attachment);
      if (!att.pending) this.currentHost()?.send(JSON.stringify({ t: "close", c: att.c }));
      return;
    }
    if (att.retired) return;
    ws.serializeAttachment({ ...att, retired: true } satisfies Attachment);
    if (code === HOST_CLOSED_CODE) {
      // Cierre a propósito: sin gracia, y nadie la retoma por traspaso.
      await this.ctx.storage.put(CLOSED_KEY, true);
      await this.ctx.storage.delete(GRACE_KEY);
      this.closeAllGuests(1000, "Frecu cerrada");
      await this.releaseAlias();
      await this.ctx.storage.setAlarm(Date.now() + IDLE_CLEANUP_MS);
      return;
    }
    if (att.term === undefined) {
      this.closeAllGuests(1001, "El anfitrión se desconectó");
      await this.releaseAlias();
      await this.ctx.storage.setAlarm(Date.now() + IDLE_CLEANUP_MS);
      return;
    }
    // Con turno hay traspaso: los invitados esperan al sucesor.
    for (const guest of this.openGuests()) {
      try {
        guest.send(HOST_LOST);
      } catch {
        // El invitado ya se fue; su cierre llegará por webSocketClose.
      }
    }
    await this.ctx.storage.put(GRACE_KEY, true);
    await this.ctx.storage.setAlarm(Date.now() + HOST_GRACE_MS);
  }

  /** El anfitrión vigente (no reemplazado y con el socket abierto). */
  private currentHost(): WebSocket | undefined {
    return this.ctx.getWebSockets(HOST_TAG).find((ws) => {
      const att = attachmentOf(ws);
      return att?.role === "host" && !att.retired && ws.readyState === WebSocket.OPEN;
    });
  }

  /** Los invitados con `join` y el socket abierto: ocupan plaza. */
  private openGuests(): WebSocket[] {
    return this.liveGuests(false);
  }

  /** Los sockets de invitado abiertos que aún no enviaron su `join`. */
  private pendingGuests(): WebSocket[] {
    return this.liveGuests(true);
  }

  private liveGuests(pending: boolean): WebSocket[] {
    return this.ctx.getWebSockets(GUEST_TAG).filter((ws) => {
      const att = attachmentOf(ws);
      return (
        att?.role === "guest" &&
        !att.closing &&
        (att.pending ?? false) === pending &&
        ws.readyState === WebSocket.OPEN
      );
    });
  }

  private guestById(c: string): WebSocket | undefined {
    return this.ctx.getWebSockets(guestTag(c)).find((ws) => {
      const att = attachmentOf(ws);
      return att?.role === "guest" && !att.closing && !att.pending;
    });
  }

  private closeAllGuests(code: number, reason: string): void {
    for (const ws of this.ctx.getWebSockets(GUEST_TAG)) {
      this.dropGuest(ws, code, reason, false);
    }
  }

  /**
   * Cierra a un invitado. Con [notifyHost] avisa al anfitrión con un sobre
   * `close`; si el cierre lo pidió el anfitrión (o se fue), no hace falta.
   */
  private dropGuest(ws: WebSocket, code: number, reason: string, notifyHost = true): void {
    const att = attachmentOf(ws);
    if (att?.role !== "guest" || att.closing) return;
    ws.serializeAttachment({ ...att, closing: true } satisfies Attachment);
    safeClose(ws, code, reason);
    if (notifyHost && !att.pending) {
      this.currentHost()?.send(JSON.stringify({ t: "close", c: att.c }));
    }
  }
}

/** El secreto y el turno de un anfitrión que llega, o el 400 si no valen. */
function parseHostClaim(
  secret: string | null,
  term: string | null,
): { secret: string; term?: number } | Response {
  if (secret === null || secret.length === 0 || secret.length > 256) {
    return new Response("Secreto inválido", { status: 400 });
  }
  if (term !== null && !TERM.test(term)) {
    return new Response("Turno inválido", { status: 400 });
  }
  return { secret, term: term === null ? undefined : Number(term) };
}

/**
 * Los datos públicos de un `room_info`: el nombre recortado (sin vacíos) y la
 * nota si es un semitono válido. Lo demás se descarta.
 */
export function parseRoomInfo(message: Record<string, unknown>): RoomInfo {
  const info: RoomInfo = {};
  if (typeof message.name === "string") {
    const name = Array.from(message.name.trim()).slice(0, ROOM_INFO_NAME_MAX).join("").trim();
    if (name.length > 0) info.name = name;
  }
  const n = message.n;
  if (typeof n === "number" && Number.isInteger(n) && n >= 0 && n < NOTE_SEMITONES) {
    info.n = n;
  }
  return info;
}

/** El objeto JSON de [message], o `undefined` si no lo es. */
function parseEnvelope(message: string): Record<string, unknown> | undefined {
  try {
    const envelope: unknown = JSON.parse(message);
    if (typeof envelope === "object" && envelope !== null) {
      return envelope as Record<string, unknown>;
    }
  } catch {
    // No es JSON: se descarta.
  }
  return undefined;
}

/** El id de sala de la ruta `/rooms/<id>/host` (ya validado en el Worker). */
function roomIdOf(request: Request): string {
  const parts = new URL(request.url).pathname.split("/");
  return parts[parts.length - 2];
}

function guestTag(c: string): string {
  return `c:${c}`;
}

function attachmentOf(ws: WebSocket): Attachment | undefined {
  return (ws.deserializeAttachment() as Attachment | null) ?? undefined;
}

function safeClose(ws: WebSocket, code: number, reason: string): void {
  try {
    ws.close(code, reason);
  } catch {
    // Ya estaba cerrado.
  }
}

function randomId(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(8));
  return toHex(bytes);
}

function utf8Length(text: string): number {
  // Atajo: cada unidad UTF-16 ocupa a lo sumo 3 bytes en UTF-8.
  if (text.length * 3 <= MAX_MESSAGE_BYTES) return text.length;
  return new TextEncoder().encode(text).byteLength;
}

/** La IP de quien llega (`CF-Connecting-IP`), o vacía. */
export function ipOf(request: Request): string {
  return request.headers.get("CF-Connecting-IP") ?? "";
}

/** Hash corto de una IP (16 hex de SHA-256): el `k` de `open` y de `/turn`. */
export async function ipKey(ip: string): Promise<string> {
  return (await sha256Hex(ip)).slice(0, 16);
}

/** Los hashes de [ip] para el `Attachment`: IP exacta, red y familia. */
async function ipKeys(ip: string): Promise<IpKeys> {
  const network = ipNetwork(ip);
  return {
    k: await ipKey(ip),
    n: await ipKey(network.key),
    ...(network.family === undefined ? {} : { f: network.family }),
  };
}

export async function sha256Hex(text: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(text),
  );
  return toHex(new Uint8Array(digest));
}

function toHex(bytes: Uint8Array): string {
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}

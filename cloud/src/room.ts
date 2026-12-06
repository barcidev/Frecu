import { DurableObject } from "cloudflare:workers";
import { accountFromRequest, sessionsConfigured } from "./accounts/session";
import { apiError } from "./accounts/http";
import { releaseAlias, reserveAlias } from "./alias";
import type { IpFamily } from "./ip";
import {
  MAX_MESSAGE_BYTES,
  MAX_RETURN_TICKETS,
  MAX_SUCCESSORS,
  ROOM_INFO_NAME_MAX,
  ROOM_LOCKOUT_MS,
  ROOM_NETWORK_REJECT_LIMIT,
  ROOM_REJECT_LIMIT,
  ROOM_REJECT_WINDOW_MS,
  evaluateHostAuth,
  ipKey,
  ipKeys,
  ipOf,
  lockoutRemainingSeconds,
  matchesAnyHash,
  nextLockoutState,
  nextNetworkLockouts,
  parseEnvelope,
  parseHandoverEnvelope,
  parseHostClaim,
  parseRoomInfo,
  parseSuccessorsEnvelope,
  randomId,
  roomIdOf,
  seatOf,
  seatTicket,
  sha256Hex,
  timingSafeHexEqual,
  utf8Length,
  welcomeSeat,
  type GuestLockout,
  type HandoverGrant,
  type IpKeys,
  type RoomInfo,
} from "./room_auth";

export {
  MAX_MESSAGE_BYTES,
  MAX_SUCCESSORS,
  ROOM_INFO_NAME_MAX,
  ROOM_LOCKOUT_MS,
  ROOM_NETWORK_REJECT_LIMIT,
  ROOM_REJECT_LIMIT,
  ROOM_REJECT_WINDOW_MS,
  ipKey,
  ipOf,
  parseRoomInfo,
  sha256Hex,
  timingSafeHexEqual,
  type RoomInfo,
};

export const MAX_GUESTS = 16;
export const MAX_PENDING_GUESTS = 16;
export const LOCKOUT_CODE = 4029;
export const JOIN_TIMEOUT_MS = 10 * 1000;
export const BEAT = '{"type":"beat"}';
export const BEAT_ACK = '{"type":"beat_ack"}';
export const IDLE_CLEANUP_MS = 24 * 60 * 60 * 1000;
export const HOST_GRACE_MS = 10 * 1000;
export const HOST_CLOSED_CODE = 4001;

/**
 * Credenciales TURN por persona de la sala y por hora. La cuota de la sala es
 * (anfitrión + invitados admitidos + 1) × 12 en la última hora: 204 con 16
 * invitados, 24 con el anfitrión solo. Vencen a los 15 min
 * (`TURN_TTL_SECONDS = 900`) y la app y el invitado web piden una al entrar,
 * otra en cada `welcome` (reconexión o traspaso) y otra cada 10 min (6 por
 * hora), así que caben unas 5 reconexiones por persona y hora.
 */
export const TURN_GRANTS_PER_MEMBER = 12;

/** Ventana de la cuota de credenciales TURN por sala (1 h). */
export const TURN_GRANT_WINDOW_MS = 60 * 60 * 1000;

const NO_JOIN_CODE = 1008;
const FULL_CODE = 1013;
const HOST_LOST = JSON.stringify({ t: "host_lost" });
const HOST_TAG = "host";
const GUEST_TAG = "guest";
const SECRET_KEY = "secretHash";
const TERM_KEY = "term";
const GRACE_KEY = "grace";
const HANDOVER_KEY = "handover";
const SUCCESSORS_KEY = "successors";
const LOCKOUT_KEY = "guestLockout";
const NET_LOCKOUT_KEY = "netLockouts";
const TICKETS_KEY = "returnTickets";
const TURN_GRANTS_KEY = "turnGrants";
const ROOM_ID_KEY = "roomId";
const ALIAS_KEY = "alias";
const INFO_KEY = "info";
const CLOSED_KEY = "closed";

/** Datos públicos de la sala para `GET /a/<alias>`. */
export interface PublicRoomInfo extends RoomInfo {
  room: string;
  alias?: string;
}

type Attachment =
  | ({ role: "host"; retired?: boolean; term?: number } & IpKeys)
  | ({
      role: "guest";
      c: string;
      closing?: boolean;
      pending?: boolean;
      admitted?: boolean;
      w?: boolean;
      at?: number;
    } & IpKeys);

/** Quién pide `POST /turn`: miembro admitido, sala sin anfitrión, sala sin cuota o extraño. */
export type TurnAccess =
  | { kind: "member" }
  | { kind: "no_host" }
  | { kind: "quota"; retryAfter: number }
  | { kind: "stranger"; family?: IpFamily; otherFamilyInRoom: boolean };

/** Una sala: relé en estrella entre un anfitrión y sus invitados. */
export class Room extends DurableObject<Env> {
  private lastInfo?: RoomInfo;
  private lockout?: GuestLockout;
  private netLockouts?: Map<string, GuestLockout>;
  private tickets?: string[];

  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env);
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair(BEAT, BEAT_ACK));
  }

  /**
   * Solo otorga acceso TURN al anfitrión vigente o invitados con
   * `admitted === true`, y como mucho (miembros + 1) × [TURN_GRANTS_PER_MEMBER]
   * veces en la última hora por sala.
   */
  async turnAccess(ip: string): Promise<TurnAccess> {
    const host = this.currentHost();
    if (host === undefined) return { kind: "no_host" };
    const keys = await ipKeys(ip);
    const admittedGuests = this.openGuests().filter((ws) => {
      const att = attachmentOf(ws);
      return att?.role === "guest" && att.admitted === true;
    });
    const sockets = [host, ...admittedGuests].map(attachmentOf);
    const member = sockets.some((att) =>
      att?.n === undefined ? att?.k === keys.k : att.n === keys.n,
    );
    if (member) return this.takeTurnGrant(sockets.length);
    const otherFamilyInRoom =
      keys.f !== undefined && sockets.some((att) => att?.f !== undefined && att.f !== keys.f);
    return { kind: "stranger", family: keys.f, otherFamilyInRoom };
  }

  /** Cuenta una entrega de credenciales TURN si la sala de [members] personas aún tiene cuota. */
  private async takeTurnGrant(members: number): Promise<TurnAccess> {
    const now = Date.now();
    const stored = (await this.ctx.storage.get<number[]>(TURN_GRANTS_KEY)) ?? [];
    const grants = stored.filter((ts) => now - ts < TURN_GRANT_WINDOW_MS);
    const limit = (members + 1) * TURN_GRANTS_PER_MEMBER;
    if (grants.length >= limit) {
      const freedAt = grants[grants.length - limit] + TURN_GRANT_WINDOW_MS;
      return { kind: "quota", retryAfter: Math.max(1, Math.ceil((freedAt - now) / 1000)) };
    }
    grants.push(now);
    await this.ctx.storage.put(TURN_GRANTS_KEY, grants);
    return { kind: "member" };
  }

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
    const claim = parseHostClaim(request);
    if (claim instanceof Response) return claim;
    if (await this.ctx.storage.get<boolean>(CLOSED_KEY)) {
      return new Response("Frecu cerrada", { status: 410 });
    }
    const noAccount = await this.requireHostAccount(request);
    if (noAccount !== undefined) return noAccount;
    const refused = await this.authorizeHost(claim.secret, claim.term);
    if (refused !== undefined) return refused;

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

  private async ensureAlias(roomId: string): Promise<string | undefined> {
    const current = await this.ctx.storage.get<string>(ALIAS_KEY);
    if (current !== undefined) return current;
    if ((await this.ctx.storage.get<string>(ROOM_ID_KEY)) !== roomId) {
      await this.ctx.storage.put(ROOM_ID_KEY, roomId);
    }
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

  private async releaseAlias(): Promise<void> {
    const alias = await this.ctx.storage.get<string>(ALIAS_KEY);
    const roomId = await this.ctx.storage.get<string>(ROOM_ID_KEY);
    this.lastInfo = undefined;
    await this.ctx.storage.delete([ALIAS_KEY, INFO_KEY]);
    if (alias === undefined || roomId === undefined) return;
    try {
      await releaseAlias(this.env.ALIAS, alias, roomId);
    } catch (e) {
      console.error("No se pudo liberar el alias", e);
    }
  }

  /**
   * Con `REQUIRE_HOST_ACCOUNT = "1"`, abrir una frecu nueva (sin secreto
   * guardado) exige una sesión válida en `X-Frecu-Session` (docs/cuentas.md).
   * Reconexiones y traspasos no la piden. [authorizeHost] vuelve a leer el
   * secreto después: si otro anfitrión la abrió mientras tanto, decide él.
   */
  private async requireHostAccount(request: Request): Promise<Response | undefined> {
    if (String(this.env.REQUIRE_HOST_ACCOUNT) !== "1") return undefined;
    if ((await this.ctx.storage.get<string>(SECRET_KEY)) !== undefined) return undefined;
    if (!sessionsConfigured(this.env)) return apiError("not_configured");
    if ((await accountFromRequest(request, this.env)) !== undefined) return undefined;
    return apiError("no_session");
  }

  private async authorizeHost(
    secret: string,
    term: number | undefined,
  ): Promise<Response | undefined> {
    const decision = evaluateHostAuth({
      incomingHash: await sha256Hex(secret),
      term,
      storedSecret: await this.ctx.storage.get<string>(SECRET_KEY),
      currentTerm: (await this.ctx.storage.get<number>(TERM_KEY)) ?? 0,
      inGrace: (await this.ctx.storage.get<boolean>(GRACE_KEY)) === true,
      hasLiveHost: this.currentHost() !== undefined,
      handover: await this.ctx.storage.get<HandoverGrant>(HANDOVER_KEY),
      successors: (await this.ctx.storage.get<string[]>(SUCCESSORS_KEY)) ?? [],
    });
    if (!decision.ok) return decision.response;
    if (decision.claim) {
      await this.ctx.storage.put(SECRET_KEY, decision.claim.hash);
      if (decision.claim.term !== undefined) await this.ctx.storage.put(TERM_KEY, decision.claim.term);
    } else if (decision.rotate) {
      await this.ctx.storage.put(SECRET_KEY, decision.rotate.newHash);
      if (decision.rotate.nextTerm > 0) await this.ctx.storage.put(TERM_KEY, decision.rotate.nextTerm);
      await this.ctx.storage.delete([HANDOVER_KEY, SUCCESSORS_KEY]);
    }
    return undefined;
  }

  private async acceptGuest(request: Request): Promise<Response> {
    if (this.currentHost() === undefined) {
      return new Response("La sala no tiene anfitrión", { status: 404 });
    }
    // La pausa por intentos fallidos se mira en el `join` ([admit]): solo
    // ahí se sabe si quien llega vuelve a su lugar con su `sessionToken`.
    if (this.openGuests().length >= MAX_GUESTS) return new Response("Sala llena", { status: 503 });
    if (this.pendingGuests().length >= MAX_PENDING_GUESTS) {
      return new Response("Demasiadas conexiones sin join", { status: 503 });
    }

    const c = randomId();
    const keys = await ipKeys(ipOf(request));
    const web = request.headers.has("Origin");
    const at = Date.now();
    const [client, server] = Object.values(new WebSocketPair());
    this.ctx.acceptWebSocket(server, [GUEST_TAG, guestTag(c)]);
    server.serializeAttachment({
      role: "guest",
      c,
      ...keys,
      pending: true,
      ...(web ? { w: true } : {}),
      at,
    } satisfies Attachment);
    await this.scheduleJoinDeadline(at + JOIN_TIMEOUT_MS);
    return new Response(null, { status: 101, webSocket: client });
  }

  private async scheduleJoinDeadline(deadline: number): Promise<void> {
    const current = await this.ctx.storage.getAlarm();
    if (current === null || current > deadline) await this.ctx.storage.setAlarm(deadline);
  }

  private async admit(
    ws: WebSocket,
    att: Extract<Attachment, { role: "guest" }>,
    message: string,
  ): Promise<void> {
    const join = parseEnvelope(message);
    if (join?.type !== "join") {
      return this.dropGuest(ws, NO_JOIN_CODE, "Se esperaba join");
    }
    if (await this.pausedFor(att, join)) {
      return this.dropGuest(ws, LOCKOUT_CODE, "Sala pausada temporalmente");
    }
    const host = this.currentHost();
    if (host === undefined || this.openGuests().length >= MAX_GUESTS) {
      return this.dropGuest(ws, FULL_CODE, "Sala llena");
    }
    const { c, k, n, f, w } = att;
    ws.serializeAttachment({ role: "guest", c, k, n, f, ...(w ? { w: true } : {}) } satisfies Attachment);
    host.send(JSON.stringify({ t: "open", c, k: n ?? k, ...(w ? { w: true } : {}) }));
    host.send(JSON.stringify({ t: "msg", c, d: message }));
  }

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

  override async webSocketMessage(ws: WebSocket, message: string | ArrayBuffer): Promise<void> {
    const att = attachmentOf(ws);
    if (att === undefined) return;
    if (typeof message !== "string") {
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

  private async onHostEnvelope(envelope: Record<string, unknown> | undefined): Promise<void> {
    if (envelope === undefined) return;
    const { t, c, d } = envelope;
    if (t === "room_info") return this.handleRoomInfo(envelope);
    if (t === "handover") return this.handleHandover(envelope);
    if (t === "successors") return this.handleSuccessors(envelope);
    if (typeof c !== "string") return;
    const guest = this.guestById(c);
    if (guest === undefined) return;
    await this.handleGuestCommand(t, guest, d);
  }

  private async handleRoomInfo(envelope: Record<string, unknown>): Promise<void> {
    const next = parseRoomInfo(envelope);
    const prev = this.lastInfo ?? (await this.ctx.storage.get<RoomInfo>(INFO_KEY));
    this.lastInfo = next;
    if (prev === undefined || prev.name !== next.name || prev.n !== next.n) {
      await this.ctx.storage.put(INFO_KEY, next);
    }
  }

  private async handleHandover(envelope: Record<string, unknown>): Promise<void> {
    const current = (await this.ctx.storage.get<number>(TERM_KEY)) ?? 0;
    const grant = parseHandoverEnvelope(envelope, current);
    if (grant !== undefined) await this.ctx.storage.put(HANDOVER_KEY, grant);
  }

  private async handleSuccessors(envelope: Record<string, unknown>): Promise<void> {
    const hashes = parseSuccessorsEnvelope(envelope);
    if (hashes !== undefined) await this.ctx.storage.put(SUCCESSORS_KEY, hashes);
  }

  private async handleGuestCommand(t: unknown, guest: WebSocket, d: unknown): Promise<void> {
    if (t === "admit") {
      this.markGuestAdmitted(guest);
    } else if (t === "msg" && typeof d === "string") {
      // Se reenvía antes de cualquier `await`: el orden hacia el invitado no cambia.
      const seat = unadmitted(guest) ? welcomeSeat(d) : undefined;
      safeSend(guest, d);
      if (seat !== undefined) await this.rememberSeat(seat);
    } else if (t === "close") {
      await this.closeGuestByHost(guest);
    }
  }

  private markGuestAdmitted(guest: WebSocket): void {
    const att = attachmentOf(guest);
    if (att?.role === "guest" && !att.closing && !att.pending && !att.admitted) {
      guest.serializeAttachment({ ...att, admitted: true } satisfies Attachment);
    }
  }

  /**
   * Recuerda el lugar (`peerId` + `sessionToken`, como hash) del `welcome`
   * que el anfitrión manda a un invitado aún no admitido: con él, quien
   * vuelve entra aunque la sala o su red estén en pausa ([pausedFor]).
   */
  private async rememberSeat(seat: { peerId: string; sessionToken: string }): Promise<void> {
    const ticket = await seatTicket(seat);
    const tickets = await this.getTickets();
    if (tickets.includes(ticket)) return;
    this.tickets = [...tickets, ticket].slice(-MAX_RETURN_TICKETS);
    await this.ctx.storage.put(TICKETS_KEY, this.tickets);
  }

  /**
   * Si el `join` de [att] cae en una pausa: la de la sala (15 rechazos en
   * 60 s) o la de su red (5). Quien vuelve con el `peerId` y `sessionToken`
   * de un `welcome` anterior nunca queda en pausa: su token es de 128 bits
   * y el anfitrión lo vuelve a comprobar.
   */
  private async pausedFor(
    att: Extract<Attachment, { role: "guest" }>,
    join: Record<string, unknown>,
  ): Promise<boolean> {
    const now = Date.now();
    const network = (await this.getNetLockouts()).get(networkOf(att));
    const paused =
      lockoutRemainingSeconds(await this.getLockout(), now) > 0 ||
      (network !== undefined && lockoutRemainingSeconds(network, now) > 0);
    if (!paused) return false;
    const seat = seatOf(join);
    if (seat === undefined) return true;
    return !matchesAnyHash(await seatTicket(seat), await this.getTickets());
  }

  private async closeGuestByHost(guest: WebSocket): Promise<void> {
    const att = attachmentOf(guest);
    this.dropGuest(guest, 1000, "Cerrado por el anfitrión", false);
    if (att?.role !== "guest" || att.admitted) return;
    const now = Date.now();
    this.lockout = nextLockoutState(await this.getLockout(), now);
    this.netLockouts = nextNetworkLockouts(await this.getNetLockouts(), networkOf(att), now);
    await this.ctx.storage.put({ [LOCKOUT_KEY]: this.lockout, [NET_LOCKOUT_KEY]: this.netLockouts });
  }

  override async webSocketClose(ws: WebSocket, code: number, reason: string): Promise<void> {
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
      await this.ctx.storage.delete([GRACE_KEY, HANDOVER_KEY, SUCCESSORS_KEY]);
      this.closeAllGuests(1001, "El anfitrión no volvió");
      await this.releaseAlias();
      await this.ctx.storage.setAlarm(Date.now() + IDLE_CLEANUP_MS);
      return;
    }
    await this.releaseAlias();
    this.lockout = undefined;
    this.netLockouts = undefined;
    this.tickets = undefined;
    this.lastInfo = undefined;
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
      await this.ctx.storage.put(CLOSED_KEY, true);
      await this.ctx.storage.delete([GRACE_KEY, HANDOVER_KEY, SUCCESSORS_KEY]);
      this.closeAllGuests(1000, "Frecu cerrada");
      await this.releaseAlias();
      await this.ctx.storage.setAlarm(Date.now() + IDLE_CLEANUP_MS);
      return;
    }
    if (att.term === undefined) {
      await this.ctx.storage.delete([HANDOVER_KEY, SUCCESSORS_KEY]);
      this.closeAllGuests(1001, "El anfitrión se desconectó");
      await this.releaseAlias();
      await this.ctx.storage.setAlarm(Date.now() + IDLE_CLEANUP_MS);
      return;
    }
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

  private async getLockout(): Promise<GuestLockout> {
    this.lockout ??= (await this.ctx.storage.get<GuestLockout>(LOCKOUT_KEY)) ?? {
      rejects: [],
      until: 0,
    };
    return this.lockout;
  }

  private async getNetLockouts(): Promise<Map<string, GuestLockout>> {
    this.netLockouts ??=
      (await this.ctx.storage.get<Map<string, GuestLockout>>(NET_LOCKOUT_KEY)) ?? new Map();
    return this.netLockouts;
  }

  private async getTickets(): Promise<string[]> {
    this.tickets ??= (await this.ctx.storage.get<string[]>(TICKETS_KEY)) ?? [];
    return this.tickets;
  }

  private currentHost(): WebSocket | undefined {
    return this.ctx.getWebSockets(HOST_TAG).find((ws) => {
      const att = attachmentOf(ws);
      return att?.role === "host" && !att.retired && ws.readyState === WebSocket.OPEN;
    });
  }

  private openGuests(): WebSocket[] {
    return this.liveGuests(false);
  }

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

/** Si [ws] es un invitado con `join` al que el anfitrión aún no admitió. */
function unadmitted(ws: WebSocket): boolean {
  const att = attachmentOf(ws);
  return att?.role === "guest" && !att.pending && !att.admitted;
}

/** El hash de la red de un invitado (o de su IP, en sockets viejos sin `n`). */
function networkOf(att: IpKeys): string {
  return att.n ?? att.k ?? "";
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

function safeSend(ws: WebSocket, data: string): void {
  try {
    ws.send(data);
  } catch {
    // El socket ya se fue; su cierre llegará por webSocketClose.
  }
}

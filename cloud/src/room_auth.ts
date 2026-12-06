import { type IpFamily, ipNetwork } from "./ip";

/** Tamaño máximo de un mensaje de texto, en bytes. */
export const MAX_MESSAGE_BYTES = 64 * 1024;

/** Largo máximo del nombre público de la frecu (`room_info`). */
export const ROOM_INFO_NAME_MAX = 60;

/** Tope de hashes de sucesores registrados por el anfitrión. */
export const MAX_SUCCESSORS = 16;

/** Rechazos de invitados no admitidos en 60 s para pausar la sala. */
export const ROOM_REJECT_LIMIT = 15;

/** Ventana de conteo de rechazos de invitados no admitidos (60 s). */
export const ROOM_REJECT_WINDOW_MS = 60 * 1000;

/** Duración de la pausa de nuevos invitados tras superar el tope de rechazos (30 s). */
export const ROOM_LOCKOUT_MS = 30 * 1000;

/**
 * Rechazos desde una misma red (IPv4 exacta o /64 de IPv6) en 60 s para
 * pausar solo esa red 30 s. Menor que [ROOM_REJECT_LIMIT]: una sola red no
 * llega a pausar la sala entera (ya pausada, sus `join` no llegan al anfitrión).
 */
export const ROOM_NETWORK_REJECT_LIMIT = 5;

/** Tope de redes con rechazos recientes que recuerda la sala (se olvida la más vieja). */
export const MAX_REJECT_NETWORKS = 256;

/** Tope de lugares (`peerId` + `sessionToken` de un `welcome`) que recuerda la sala. */
export const MAX_RETURN_TICKETS = 64;

/** `sessionToken` de un `welcome`: hex de 128 bits (se aceptan hasta 512). */
const SESSION_TOKEN = /^[0-9a-f]{32,128}$/i;

/** Largo máximo de un `peerId` que la sala recuerda. */
const PEER_ID_MAX = 128;

const NOTE_SEMITONES = 24;
const TERM = /^[1-9][0-9]{0,8}$/;
export const SHA256_HEX = /^[0-9a-f]{64}$/i;

/** Lo que cualquiera con el alias puede ver de la frecu (sin el código). */
export interface RoomInfo {
  name?: string;
  /** Semitonos de la nota (0–23 desde Do4). */
  n?: number;
}

/** Los hashes de la IP de un socket ([ipKeys]). */
export interface IpKeys {
  k?: string;
  n?: string;
  f?: IpFamily;
}

export interface HandoverGrant {
  nextTerm: number;
  nextHash: string;
}

export interface GuestLockout {
  rejects: number[];
  until: number;
}

export type HostAuthDecision =
  | { ok: true; rotate?: { newHash: string; nextTerm: number }; claim?: { hash: string; term?: number } }
  | { ok: false; response: Response };

export interface HostAuthInput {
  incomingHash: string;
  term: number | undefined;
  storedSecret: string | undefined;
  currentTerm: number;
  inGrace: boolean;
  hasLiveHost: boolean;
  handover: HandoverGrant | undefined;
  successors: readonly string[];
}

/** Decide si el anfitrión entrante está autorizado y si corresponde rotar secreto/turno. */
export function evaluateHostAuth(input: HostAuthInput): HostAuthDecision {
  if (input.storedSecret === undefined) {
    return { ok: true, claim: { hash: input.incomingHash, term: input.term } };
  }
  const reqTerm = input.term ?? 0;
  if (input.currentTerm > 0 && reqTerm > input.currentTerm + 1) {
    return deny("Salto de turno inválido", 409);
  }
  if (reqTerm < input.currentTerm) {
    return evaluatePastTerm(input.incomingHash, input.storedSecret);
  }
  if (reqTerm === input.currentTerm) {
    return evaluateSameTerm(input.incomingHash, input.storedSecret);
  }
  return evaluateTakeover(input, input.storedSecret, reqTerm);
}

function evaluatePastTerm(incomingHash: string, storedSecret: string): HostAuthDecision {
  if (timingSafeHexEqual(incomingHash, storedSecret)) {
    return deny("Otro anfitrión lleva la sala con un turno mayor", 409);
  }
  return deny("La sala pertenece a otro anfitrión", 403);
}

function evaluateSameTerm(incomingHash: string, storedSecret: string): HostAuthDecision {
  return timingSafeHexEqual(incomingHash, storedSecret)
    ? { ok: true }
    : deny("La sala pertenece a otro anfitrión", 403);
}

function evaluateTakeover(
  input: HostAuthInput,
  storedSecret: string,
  reqTerm: number,
): HostAuthDecision {
  const matchedHandover = matchesHandover(input.handover, reqTerm, input.incomingHash);
  if (input.hasLiveHost && !input.inGrace) {
    return matchedHandover
      ? { ok: true, rotate: { newHash: input.incomingHash, nextTerm: reqTerm } }
      : deny("Traspaso no autorizado con anfitrión activo", 409);
  }
  if (input.inGrace) {
    return evaluateGraceTakeover(input, storedSecret, reqTerm, matchedHandover);
  }
  if (!timingSafeHexEqual(input.incomingHash, storedSecret)) {
    return deny("La sala pertenece a otro anfitrión", 403);
  }
  return { ok: true, rotate: { newHash: input.incomingHash, nextTerm: reqTerm } };
}

function evaluateGraceTakeover(
  input: HostAuthInput,
  storedSecret: string,
  reqTerm: number,
  matchedHandover: boolean,
): HostAuthDecision {
  const sameSecret = timingSafeHexEqual(input.incomingHash, storedSecret);
  const matchedSuccessor = matchesAnyHash(input.incomingHash, input.successors);
  if (sameSecret || matchedHandover || matchedSuccessor) {
    return { ok: true, rotate: { newHash: input.incomingHash, nextTerm: reqTerm } };
  }
  return deny("La sala pertenece a otro anfitrión", 403);
}

function matchesHandover(
  handover: HandoverGrant | undefined,
  reqTerm: number,
  incomingHash: string,
): boolean {
  return (
    handover !== undefined &&
    handover.nextTerm === reqTerm &&
    timingSafeHexEqual(incomingHash, handover.nextHash)
  );
}

export function matchesAnyHash(incomingHash: string, hashes: readonly string[]): boolean {
  let matched = false;
  for (const h of hashes) {
    if (timingSafeHexEqual(incomingHash, h)) matched = true;
  }
  return matched;
}

function deny(message: string, status: number): HostAuthDecision {
  return { ok: false, response: new Response(message, { status }) };
}

/** Valida un sobre `handover` del anfitrión contra el turno vigente. */
export function parseHandoverEnvelope(
  envelope: Record<string, unknown>,
  currentTerm: number,
): HandoverGrant | undefined {
  const { nextTerm, nextHash } = envelope;
  if (
    typeof nextTerm === "number" &&
    Number.isInteger(nextTerm) &&
    nextTerm === currentTerm + 1 &&
    typeof nextHash === "string" &&
    SHA256_HEX.test(nextHash)
  ) {
    return { nextTerm, nextHash: nextHash.toLowerCase() };
  }
  return undefined;
}

/** Valida un sobre `successors` (hasta 16 hashes SHA-256 hex). */
export function parseSuccessorsEnvelope(envelope: Record<string, unknown>): string[] | undefined {
  const raw = envelope.hashes;
  if (!Array.isArray(raw) || raw.length > MAX_SUCCESSORS) return undefined;
  const hashes: string[] = [];
  for (const item of raw) {
    if (typeof item !== "string" || !SHA256_HEX.test(item)) return undefined;
    hashes.push(item.toLowerCase());
  }
  return hashes;
}

/** Segundos restantes de pausa de sala, o 0 si no está pausada. */
export function lockoutRemainingSeconds(state: GuestLockout, now = Date.now()): number {
  const remainingMs = state.until - now;
  return remainingMs <= 0 ? 0 : Math.max(1, Math.ceil(remainingMs / 1000));
}

/**
 * Registra un rechazo de invitado no admitido y activa pausa de 30 s al llegar
 * a [limit] en 60 s (15 para la sala entera, [ROOM_NETWORK_REJECT_LIMIT] por red).
 */
export function nextLockoutState(
  state: GuestLockout,
  now = Date.now(),
  limit = ROOM_REJECT_LIMIT,
): GuestLockout {
  const rejects = state.rejects.filter((ts) => now - ts < ROOM_REJECT_WINDOW_MS);
  rejects.push(now);
  let until = state.until;
  if (rejects.length >= limit) {
    until = now + ROOM_LOCKOUT_MS;
    rejects.length = 0;
  }
  return { rejects, until };
}

/**
 * Las pausas por red tras un rechazo desde [network] (hash de su clave de
 * red): olvida las redes sin pausa ni rechazos en la ventana y, pasado
 * [MAX_REJECT_NETWORKS], las de rechazo más viejo. Devuelve un mapa nuevo.
 */
export function nextNetworkLockouts(
  lockouts: ReadonlyMap<string, GuestLockout>,
  network: string,
  now = Date.now(),
): Map<string, GuestLockout> {
  const next = new Map<string, GuestLockout>();
  for (const [key, state] of lockouts) {
    if (key === network) continue;
    const live = state.until > now || state.rejects.some((ts) => now - ts < ROOM_REJECT_WINDOW_MS);
    if (live) next.set(key, state);
  }
  const current = lockouts.get(network) ?? { rejects: [], until: 0 };
  next.set(network, nextLockoutState(current, now, ROOM_NETWORK_REJECT_LIMIT));
  for (const key of next.keys()) {
    if (next.size <= MAX_REJECT_NETWORKS) break;
    next.delete(key);
  }
  return next;
}

/**
 * El lugar que da un `welcome` del anfitrión (`peerId` y `sessionToken`), o
 * `undefined` si [message] no lo es. Solo parsea textos que nombran `welcome`.
 */
export function welcomeSeat(message: string): { peerId: string; sessionToken: string } | undefined {
  if (!message.includes('"welcome"')) return undefined;
  const envelope = parseEnvelope(message);
  if (envelope?.type !== "welcome") return undefined;
  return seatOf(envelope);
}

/** El `peerId` y `sessionToken` de un `join` o `welcome`, si los trae bien formados. */
export function seatOf(
  envelope: Record<string, unknown>,
): { peerId: string; sessionToken: string } | undefined {
  const { peerId, sessionToken } = envelope;
  if (typeof peerId !== "string" || peerId.length === 0 || peerId.length > PEER_ID_MAX) return undefined;
  if (typeof sessionToken !== "string" || !SESSION_TOKEN.test(sessionToken)) return undefined;
  return { peerId, sessionToken };
}

/** Hash del lugar `peerId` + `sessionToken` que la sala recuerda (nunca el token en claro). */
export async function seatTicket(seat: { peerId: string; sessionToken: string }): Promise<string> {
  return sha256Hex(`${seat.peerId}\n${seat.sessionToken}`);
}

/**
 * El secreto (`Authorization: Bearer <secret>`) y el turno (`?term=N`) de un
 * anfitrión que llega. Nunca acepta `?secret=` en la consulta (401).
 */
export function parseHostClaim(
  request: Request,
): { secret: string; term?: number } | Response {
  const auth = request.headers.get("Authorization");
  const match = auth ? /^Bearer ([^\s]+)$/.exec(auth) : null;
  const secret = match?.[1] ?? null;
  if (secret === null || secret.length === 0 || secret.length > 256) {
    return new Response("Autorización requerida", { status: 401 });
  }
  const term = new URL(request.url).searchParams.get("term");
  if (term !== null && !TERM.test(term)) {
    return new Response("Turno inválido", { status: 400 });
  }
  return { secret, term: term === null ? undefined : Number(term) };
}

/** Los datos públicos de un `room_info`: nombre recortado y nota válida. */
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
export function parseEnvelope(message: string): Record<string, unknown> | undefined {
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
export function roomIdOf(request: Request): string {
  const parts = new URL(request.url).pathname.split("/");
  return parts[parts.length - 2];
}

export function randomId(): string {
  return toHex(crypto.getRandomValues(new Uint8Array(8)));
}

export function utf8Length(text: string): number {
  if (text.length * 3 <= MAX_MESSAGE_BYTES) return text.length;
  return new TextEncoder().encode(text).byteLength;
}

/** La IP de quien llega (`CF-Connecting-IP`), o vacía. */
export function ipOf(request: Request): string {
  return request.headers.get("CF-Connecting-IP") ?? "";
}

/** Hash corto de una IP o red (16 hex de SHA-256). */
export async function ipKey(ip: string): Promise<string> {
  return (await sha256Hex(ip)).slice(0, 16);
}

/** Los hashes de [ip] para el `Attachment`: IP exacta, red y familia. */
export async function ipKeys(ip: string): Promise<IpKeys> {
  const network = ipNetwork(ip);
  return {
    k: await ipKey(ip),
    n: await ipKey(network.key),
    ...(network.family === undefined ? {} : { f: network.family }),
  };
}

export async function sha256Hex(text: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return toHex(new Uint8Array(digest));
}

/** Comparación en tiempo constante de dos hashes SHA-256 (32 bytes en hex). */
export function timingSafeHexEqual(a: string, b: string): boolean {
  if (!SHA256_HEX.test(a) || !SHA256_HEX.test(b)) return false;
  return crypto.subtle.timingSafeEqual(hexToBytes(a), hexToBytes(b));
}

function hexToBytes(hex: string): Uint8Array {
  const out = new Uint8Array(hex.length / 2);
  for (let i = 0; i < out.length; i++) {
    out[i] = parseInt(hex.slice(i * 2, i * 2 + 2), 16);
  }
  return out;
}

function toHex(bytes: Uint8Array): string {
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}

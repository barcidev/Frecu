/**
 * Mensajes de señalización que usa el invitado web: espejo de
 * `SignalingMessage` (`lib/features/room/data/models/signaling_message.dart`)
 * y de la tabla de `docs/protocolo.md`. JSON con discriminador `type`.
 *
 * Sin DOM: lo usan la sesión y la malla, y se prueba en vitest contra los
 * mensajes de contrato de `cloud/test/fixtures/protocolo/`.
 */

/** Versión del protocolo (`protocolVersion` del `join`; 2 desde la señalización local por TLS). Los campos aditivos no la cambian. */
export const PROTOCOL_VERSION = 2;

/** `client` del `join` del invitado desde el navegador (aditivo, `v=1`). */
export const WEB_CLIENT = "web";

/** Semitonos de la nota de la frecu (0–23 desde Do4), como `RoomNote`. */
const NOTE_SEMITONES = 24;

/** Participante, con los valores por defecto de `Participant` en la app. */
export interface Participant {
  id: string;
  displayName: string;
  isHost: boolean;
  isSpeaking: boolean;
  isMuted: boolean;
  /** Entró por internet. */
  remote: boolean;
  /** Entró desde el navegador. */
  web: boolean;
}

export interface JoinMessage {
  type: "join";
  displayName: string;
  accessCode: string;
  protocolVersion: number;
  client: typeof WEB_CLIENT;
  /** Al volver tras una caída o un traspaso: su id, para recuperar su lugar. */
  peerId?: string;
  /** Al volver: el turno de la sucesión que conoce. */
  term?: number;
}

export interface SdpMessage {
  type: "offer" | "answer";
  from: string;
  to: string;
  sdp: string;
}

export interface IceMessage {
  type: "ice";
  from: string;
  to: string;
  candidate: string;
  sdpMid?: string | null;
  sdpMLineIndex?: number | null;
}

export interface TalkStateMessage {
  type: "talk_state";
  peerId: string;
  isSpeaking: boolean;
  /** Silenciado en micrófono abierto (aditivo). */
  muted?: boolean;
}

/** Tipos de mensaje rápido, como `QuickMessageKind` de la app (`onMyWay` responde a un SOS). */
export const QUICK_KINDS = ["behind", "stop", "fuel", "ok", "onMyWay", "sos"] as const;
export type QuickKind = (typeof QUICK_KINDS)[number];

/** Mensaje rápido o SOS para toda la frecu (el anfitrión fuerza `peerId`). */
export interface QuickMessage {
  type: "quick_message";
  peerId: string;
  kind: QuickKind;
}

/** Alguien empieza o deja de compartir el audio de su teléfono. */
export interface ShareAudioMessage {
  type: "share_audio";
  peerId: string;
  active: boolean;
}

/** Oferta o respuesta del enlace del audio compartido (forma de `offer` y `answer`). */
export interface ShareSdpMessage {
  type: "share_offer" | "share_answer";
  from: string;
  to: string;
  sdp: string;
}

/** Candidato ICE del enlace del audio compartido (forma de `ice`). */
export interface ShareIceMessage {
  type: "share_ice";
  from: string;
  to: string;
  candidate: string;
  sdpMid?: string | null;
  sdpMLineIndex?: number | null;
}

/**
 * Mensajes rápidos y audio compartido: la sesión no los atiende, los pasa
 * tal cual a sus módulos. Se leen con [decodeRelay], aparte de [decode].
 */
export type RelayMessage = QuickMessage | ShareAudioMessage | ShareSdpMessage | ShareIceMessage;

/** Lo que el invitado web recibe y entiende. */
export type IncomingMessage =
  | {
      type: "welcome";
      peerId: string;
      participants: Participant[];
      note?: number;
      roomName?: string;
    }
  | { type: "rejected"; reason: string }
  | { type: "peer_joined"; participant: Participant }
  | { type: "peer_left"; peerId: string }
  | SdpMessage
  | IceMessage
  | TalkStateMessage
  | { type: "ping"; timestamp: number }
  | { type: "pong"; timestamp: number }
  | { type: "room_closed"; reason: string }
  /** Sobre de la nube `{"t":"host_lost"}`: el anfitrión por internet se cayó. */
  | { type: "host_lost" }
  /** Sucesión de la frecu: turno, si hay traspaso y los ids en orden. */
  | { type: "room_state"; term: number; handover: boolean; members: string[] }
  /** El anfitrión pasa la frecu a [to] con el turno [term] y sale. */
  | { type: "host_handover"; to: string; term: number };

/** Lo que el invitado web envía. */
export type OutgoingMessage =
  | JoinMessage
  | SdpMessage
  | IceMessage
  | TalkStateMessage
  | QuickMessage
  | ShareSdpMessage
  | ShareIceMessage
  | { type: "ping"; timestamp: number }
  | { type: "leave" };

/**
 * `join` del invitado web: nombre, código, versión y `client: "web"`. Al
 * volver ([rejoin]) lleva también su `peerId` y el `term` que conoce.
 */
export function joinMessage(
  displayName: string,
  accessCode: string,
  rejoin?: { peerId: string; term?: number },
): JoinMessage {
  const join: JoinMessage = {
    type: "join",
    displayName,
    accessCode,
    protocolVersion: PROTOCOL_VERSION,
    client: WEB_CLIENT,
  };
  if (rejoin) join.peerId = rejoin.peerId;
  if (rejoin?.term !== undefined) join.term = rejoin.term;
  return join;
}

/** Texto JSON del mensaje, para el socket. */
export function encode(message: OutgoingMessage): string {
  return JSON.stringify(message);
}

/**
 * Lee un mensaje del socket. `null` si no es JSON, si le falta un campo que
 * el invitado usa o si es de un tipo que el invitado web no atiende.
 */
export function decode(text: unknown): IncomingMessage | null {
  const raw = parse(text);
  if (!raw) return null;
  if (raw.t === "host_lost") return { type: "host_lost" };
  const read = isString(raw.type) ? READERS[raw.type] : undefined;
  return read ? read(raw) : null;
}

/**
 * Lee un mensaje rápido o del audio compartido. `null` si no es uno de
 * ellos, si le falta un campo o si su `kind` no se conoce (de una app más
 * nueva).
 */
export function decodeRelay(text: unknown): RelayMessage | null {
  const raw = parse(text);
  const read = raw && isString(raw.type) ? RELAY_READERS[raw.type] : undefined;
  return raw && read ? read(raw) : null;
}

function parse(text: unknown): Raw | null {
  if (typeof text !== "string") return null;
  try {
    const raw: unknown = JSON.parse(text);
    return isObject(raw) ? raw : null;
  } catch {
    return null;
  }
}

type Raw = Record<string, unknown>;
type Reader = (raw: Raw) => IncomingMessage | null;

/** Un lector por cada tipo que el invitado atiende. */
const READERS: Record<string, Reader> = {
  welcome: readWelcome,
  room_state: readRoomState,
  host_handover: (raw) =>
    isString(raw.to) && typeof raw.term === "number" ? { type: "host_handover", to: raw.to, term: raw.term } : null,
  rejected: (raw) => (isString(raw.reason) ? { type: "rejected", reason: raw.reason } : null),
  room_closed: (raw) => (isString(raw.reason) ? { type: "room_closed", reason: raw.reason } : null),
  peer_joined: (raw) => {
    const participant = participantOf(raw.participant);
    return participant ? { type: "peer_joined", participant } : null;
  },
  peer_left: (raw) => (isString(raw.peerId) ? { type: "peer_left", peerId: raw.peerId } : null),
  offer: (raw) => readSdp("offer", raw),
  answer: (raw) => readSdp("answer", raw),
  ice: readIce,
  talk_state: readTalkState,
  ping: (raw) => (typeof raw.timestamp === "number" ? { type: "ping", timestamp: raw.timestamp } : null),
  pong: (raw) => (typeof raw.timestamp === "number" ? { type: "pong", timestamp: raw.timestamp } : null),
};

const RELAY_READERS: Record<string, (raw: Raw) => RelayMessage | null> = {
  quick_message: (raw) => {
    if (!isString(raw.peerId) || !isString(raw.kind)) return null;
    const kind = QUICK_KINDS.find((k) => k === raw.kind);
    return kind ? { type: "quick_message", peerId: raw.peerId, kind } : null;
  },
  share_audio: (raw) =>
    isString(raw.peerId) && typeof raw.active === "boolean"
      ? { type: "share_audio", peerId: raw.peerId, active: raw.active }
      : null,
  share_offer: (raw) => readShareSdp("share_offer", raw),
  share_answer: (raw) => readShareSdp("share_answer", raw),
  share_ice: (raw) => {
    const ice = readIce(raw);
    return ice ? { ...ice, type: "share_ice" } : null;
  },
};

function readShareSdp(type: ShareSdpMessage["type"], raw: Raw): ShareSdpMessage | null {
  const sdp = readSdp("offer", raw);
  return sdp ? { ...sdp, type } : null;
}

function readWelcome(raw: Raw): IncomingMessage | null {
  if (!isString(raw.peerId) || !Array.isArray(raw.participants)) return null;
  const participants: Participant[] = [];
  for (const item of raw.participants) {
    const participant = participantOf(item);
    if (!participant) return null;
    participants.push(participant);
  }
  const msg: IncomingMessage = { type: "welcome", peerId: raw.peerId, participants };
  if (isSemitone(raw.note)) msg.note = raw.note;
  if (isString(raw.roomName) && raw.roomName.trim()) msg.roomName = raw.roomName;
  return msg;
}

/** `room_state`: del estado solo el turno, el traspaso y los ids de la sucesión. */
function readRoomState(raw: Raw): IncomingMessage | null {
  const state = raw.state;
  if (!isObject(state) || typeof state.term !== "number" || !Array.isArray(state.members)) return null;
  const members: string[] = [];
  for (const member of state.members) {
    if (!isObject(member) || !isString(member.id)) return null;
    members.push(member.id);
  }
  return { type: "room_state", term: state.term, handover: state.handover === true, members };
}

function isSemitone(value: unknown): value is number {
  return typeof value === "number" && Number.isInteger(value) && value >= 0 && value < NOTE_SEMITONES;
}

function readSdp(type: SdpMessage["type"], raw: Raw): SdpMessage | null {
  if (!isString(raw.from) || !isString(raw.to) || !isString(raw.sdp)) return null;
  return { type, from: raw.from, to: raw.to, sdp: raw.sdp };
}

function readIce(raw: Raw): IceMessage | null {
  if (!isString(raw.from) || !isString(raw.to) || !isString(raw.candidate)) return null;
  const msg: IceMessage = { type: "ice", from: raw.from, to: raw.to, candidate: raw.candidate };
  if (isString(raw.sdpMid)) msg.sdpMid = raw.sdpMid;
  if (typeof raw.sdpMLineIndex === "number") msg.sdpMLineIndex = raw.sdpMLineIndex;
  return msg;
}

function readTalkState(raw: Raw): TalkStateMessage | null {
  if (!isString(raw.peerId) || typeof raw.isSpeaking !== "boolean") return null;
  const msg: TalkStateMessage = { type: "talk_state", peerId: raw.peerId, isSpeaking: raw.isSpeaking };
  if (raw.muted === true) msg.muted = true;
  return msg;
}

/** Participante con los valores por defecto de la app; `null` si le falta id o nombre. */
function participantOf(raw: unknown): Participant | null {
  if (!isObject(raw) || !isString(raw.id) || !isString(raw.displayName)) return null;
  return {
    id: raw.id,
    displayName: raw.displayName,
    isHost: raw.isHost === true,
    isSpeaking: raw.isSpeaking === true,
    isMuted: raw.isMuted === true,
    remote: raw.remote === true,
    web: raw.web === true,
  };
}

function isObject(value: unknown): value is Raw {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function isString(value: unknown): value is string {
  return typeof value === "string";
}

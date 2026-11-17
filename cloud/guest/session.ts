/**
 * Sesión del invitado web con el anfitrión, por el socket de invitado del
 * Worker (`/rooms/<id>/guest`): `join`, `welcome`, participantes, rechazos,
 * latido, `leave` y `room_closed`, la vuelta tras una caída o un traspaso
 * del anfitrión (`handover.ts`) y la espera tras una caída fuera de la
 * pestaña (`holdDrop` y `resume`). Como `SignalingClientDataSource` de la app.
 *
 * Sin DOM: recibe el socket y el reloj por parámetro.
 */

import {
  decode,
  decodeRelay,
  encode,
  joinMessage,
  type IceMessage,
  type IncomingMessage,
  type OutgoingMessage,
  type Participant,
  type RelayMessage,
  type SdpMessage,
} from "./protocol";
import { FOLLOW_WAITS, REJOIN_WELCOME_MS, failoverWaits, type Succession } from "./handover";

/** Espera máxima a que el socket abra (`hostUnreachable` en la app). */
export const CONNECT_TIMEOUT_MS = 5_000;
/** Intervalo del latido: `beat` (o `ping` si el Worker aún no responde `beat_ack`). */
export const HEARTBEAT_MS = 5_000;
/** Sin ningún mensaje (tampoco `beat_ack`) en este tiempo, cuenta como caída. */
export const PEER_TIMEOUT_MS = 15_000;
/** Con `beat_ack`, el `ping` de aplicación al anfitrión va cada 30 s (el de la app espera 60 s). */
export const CLOUD_PING_MS = 30_000;
/** Con `beat_ack`, sin ningún mensaje del anfitrión en este tiempo también cuenta como caída. */
export const HOST_SILENCE_MS = 45_000;

/**
 * Latido corto: el Durable Object lo responde solo ([BEAT_ACK]), sin
 * despertarse ni pasarlo al anfitrión. Cadenas exactas, como en `room.ts`.
 */
export const BEAT = '{"type":"beat"}';
export const BEAT_ACK = '{"type":"beat_ack"}';

/** Reloj y temporizadores (el del sistema o uno falso en las pruebas). */
export interface Clock {
  now(): number;
  setTimeout(fn: () => void, ms: number): unknown;
  clearTimeout(handle: unknown): void;
  setInterval(fn: () => void, ms: number): unknown;
  clearInterval(handle: unknown): void;
}

type TimerHandle = ReturnType<typeof setTimeout>;

export const systemClock: Clock = {
  now: () => Date.now(),
  setTimeout: (fn, ms) => setTimeout(fn, ms),
  clearTimeout: (h) => clearTimeout(h as TimerHandle),
  setInterval: (fn, ms) => setInterval(fn, ms),
  clearInterval: (h) => clearInterval(h as TimerHandle),
};

/** Lo que la sesión necesita de un WebSocket. */
export interface GuestSocket {
  send(data: string): void;
  close(): void;
}

/** Avisos del socket a la sesión. */
export interface SocketEvents {
  open(): void;
  message(data: unknown): void;
  /** Cierre o error. */
  close(): void;
}

export type OpenSocket = (url: string, on: SocketEvents) => GuestSocket;

export type Phase =
  | { kind: "connecting" }
  | { kind: "joined" }
  | { kind: "rejected"; reason: string }
  /** El socket no abrió (404, 503, sin respuesta) o se cayó sin `room_closed`. */
  | { kind: "offAir" }
  | { kind: "closed"; reason: string; durationMs: number; people: number }
  | { kind: "left" };

export interface SessionState {
  phase: Phase;
  /** Id propio, del `welcome`. */
  peerId: string | null;
  roomName?: string;
  /** Semitono de la nota de la frecu (0–23). */
  note?: number;
  /** Participantes en el orden del anfitrión, con la persona propia. */
  participants: Participant[];
  /** Cambia de anfitrión o espera tras salir de la pestaña: vuelve al socket con su id; la malla sigue. */
  reconnecting: boolean;
}

export type SessionEvent =
  | { type: "state" }
  /** Entró: [others] son quienes ya estaban, a quienes ofrece. */
  | { type: "welcome"; others: string[] }
  | { type: "peer_joined"; peerId: string }
  | { type: "peer_left"; peerId: string }
  | { type: "signal"; message: SdpMessage | IceMessage }
  /** Mensajes rápidos y audio compartido, ya en la sala, para sus módulos. */
  | { type: "relay"; message: RelayMessage }
  /** Se cayó fuera de la pestaña: espera a `resume()`. */
  | { type: "suspended" }
  /**
   * Volvió tras una caída o un traspaso: con su mismo id ([sameId]) o con
   * otro; [others] son quienes están y [gone] quienes ya no (el anfitrión
   * que se fue).
   */
  | { type: "rejoined"; sameId: boolean; others: string[]; gone: string[] };

export interface SessionOptions {
  url: string;
  name: string;
  code: string;
  openSocket: OpenSocket;
  clock?: Clock;
  /**
   * Si una caída tras el `welcome`, sin plan de traspaso, espera a `resume()`
   * en vez de terminar (fuera de la pestaña).
   */
  holdDrop?: () => boolean;
}

/** `wss://<host>/rooms/<id>/guest` (o `ws://` si la página va por http). */
export function guestSocketUrl(origin: { protocol: string; host: string }, roomId: string): string {
  const scheme = origin.protocol === "http:" ? "ws" : "wss";
  return `${scheme}://${origin.host}/rooms/${roomId}/guest`;
}

/** Duración como `formatClosureDuration` de la app: `mm:ss` o `h:mm:ss`. */
export function formatDuration(ms: number): string {
  const total = Math.max(0, Math.floor(ms / 1000));
  const two = (n: number) => String(n).padStart(2, "0");
  const minutes = Math.floor(total / 60);
  if (minutes < 60) return `${two(minutes)}:${two(total % 60)}`;
  return `${Math.floor(minutes / 60)}:${two(minutes % 60)}:${two(total % 60)}`;
}

export class GuestSession {
  private readonly clock: Clock;
  private readonly listeners = new Set<(e: SessionEvent) => void>();
  private socket: GuestSocket | null = null;
  /** Número del socket vigente: lo que llega por uno viejo se ignora. */
  private generation = 0;
  private opened = false;
  private started = false;
  private succession: Succession | null = null;
  /** Llegó `host_handover`: al caer, se sigue al heredero. */
  private following = false;
  /** Pasos que quedan para volver, mientras reconecta ([resumed]: tras salir de la pestaña). */
  private retry: { waits: number[]; step: number; resumed?: boolean } | null = null;
  /** En espera tras una caída fuera de la pestaña, sin socket. */
  private suspended = false;
  private wait: unknown = null;
  private timers: unknown[] = [];
  private intervals: unknown[] = [];
  private lastReceived = 0;
  /** Último mensaje del anfitrión (no cuenta `beat_ack`). */
  private lastFromHost = 0;
  /** Último `ping` de aplicación enviado. */
  private lastPing = 0;
  /** En este socket ya se probó el `beat` / ya respondió `beat_ack`. */
  private beatSent = false;
  private beatAcked = false;
  private joinedAt = 0;
  private peak = 0;
  private current: SessionState = { phase: { kind: "connecting" }, peerId: null, participants: [], reconnecting: false };

  constructor(private readonly opts: SessionOptions) {
    this.clock = opts.clock ?? systemClock;
  }

  get state(): SessionState {
    return this.current;
  }

  /** Suscribe [fn] a los avisos; devuelve cómo dejar de oír. */
  subscribe(fn: (e: SessionEvent) => void): () => void {
    this.listeners.add(fn);
    return () => this.listeners.delete(fn);
  }

  /** Abre el socket; el `join` sale al abrir. */
  start(): void {
    if (this.started) return;
    this.started = true;
    this.connect();
  }

  /**
   * En espera tras una caída fuera de la pestaña: abre otro socket y vuelve
   * con su `peerId` (un intento). Devuelve si lo intentó.
   */
  resume(): boolean {
    if (!this.suspended || this.ended) return false;
    this.suspended = false;
    this.retry = { waits: [], step: 0, resumed: true };
    this.connect();
    return true;
  }

  /** Envía [message] si el socket está abierto, la sesión sigue y no está reconectando. */
  send(message: OutgoingMessage): void {
    if (!this.retry) this.write(message);
  }

  private write(message: OutgoingMessage): void {
    this.writeRaw(encode(message));
  }

  private writeRaw(data: string): void {
    if (!this.socket || !this.opened || this.ended) return;
    try {
      this.socket.send(data);
    } catch {
      // El socket se está cerrando: su cierre llega aparte.
    }
  }

  /** Sale a propósito: el anfitrión lo saca al instante. */
  leave(): void {
    if (this.ended) return;
    this.send({ type: "leave" });
    this.finish({ kind: "left" });
  }

  private get ended(): boolean {
    const kind = this.current.phase.kind;
    return kind !== "connecting" && kind !== "joined";
  }

  /** Abre un socket nuevo; los avisos de los anteriores ya no cuentan. */
  private connect(): void {
    const generation = ++this.generation;
    const live = () => generation === this.generation;
    this.opened = false;
    this.socket = this.opts.openSocket(this.opts.url, {
      open: () => live() && this.onOpen(),
      message: (data) => live() && this.onMessage(data),
      close: () => live() && this.onClose(),
    });
    this.timers.push(
      this.clock.setTimeout(() => {
        if (live() && !this.opened) this.lost();
      }, CONNECT_TIMEOUT_MS),
    );
  }

  private onOpen(): void {
    if (this.ended) return;
    this.opened = true;
    this.lastReceived = this.clock.now();
    this.lastFromHost = this.lastReceived;
    this.lastPing = this.lastReceived;
    this.beatSent = false;
    this.beatAcked = false;
    const peerId = this.current.peerId;
    const rejoin = this.retry && peerId ? { peerId, term: this.succession?.term } : undefined;
    this.write(joinMessage(this.opts.name, this.opts.code, rejoin));
    this.intervals.push(
      this.clock.setInterval(() => this.beat(), HEARTBEAT_MS),
      this.clock.setInterval(() => this.checkPulse(), 1_000),
    );
    if (this.retry) this.timers.push(this.clock.setTimeout(() => this.lost(), REJOIN_WELCOME_MS));
  }

  /**
   * Con `beat_ack`, `beat` cada [HEARTBEAT_MS] y `ping` cada [CLOUD_PING_MS];
   * sin él (un Worker anterior), `ping` cada [HEARTBEAT_MS] como siempre.
   */
  private beat(): void {
    const now = this.clock.now();
    if (this.beatAcked) this.writeRaw(BEAT);
    if (this.beatAcked && now - this.lastPing < CLOUD_PING_MS) return;
    this.lastPing = now;
    this.write({ type: "ping", timestamp: now });
  }

  private checkPulse(): void {
    const now = this.clock.now();
    if (now - this.lastReceived > PEER_TIMEOUT_MS) this.lost();
    else if (this.beatAcked && now - this.lastFromHost > HOST_SILENCE_MS) this.lost();
  }

  private onClose(): void {
    if (!this.ended) this.lost();
  }

  private onMessage(data: unknown): void {
    if (this.ended) return;
    this.lastReceived = this.clock.now();
    if (data === BEAT_ACK) {
      this.beatAcked = true;
      return;
    }
    this.lastFromHost = this.lastReceived;
    const msg = decode(data);
    if (!msg) this.relay(data);
    else if (this.current.phase.kind === "connecting" || this.retry) this.beforeWelcome(msg);
    else this.inRoom(msg);
    this.probeBeat();
  }

  /** Ya dentro, prueba una vez el latido corto: si el Worker responde `beat_ack`, se usa. */
  private probeBeat(): void {
    if (this.beatSent || this.ended || this.retry || this.current.phase.kind !== "joined") return;
    this.beatSent = true;
    this.writeRaw(BEAT);
  }

  private beforeWelcome(msg: IncomingMessage): void {
    if (this.retry && msg.type === "welcome") this.rejoined(msg.peerId, msg.participants);
    else if (msg.type === "rejected" && (!this.retry || this.retry.resumed)) this.finish({ kind: "rejected", reason: msg.reason });
    else if (msg.type === "rejected" || msg.type === "host_lost") this.lost();
    else if (msg.type === "welcome") {
      this.joinedAt = this.clock.now();
      this.peak = msg.participants.length;
      this.update({
        phase: { kind: "joined" },
        peerId: msg.peerId,
        roomName: msg.roomName,
        note: msg.note,
        participants: msg.participants,
        reconnecting: false,
      });
      const others = msg.participants.map((p) => p.id).filter((id) => id !== msg.peerId);
      this.emit({ type: "welcome", others });
    }
  }

  private inRoom(msg: IncomingMessage): void {
    switch (msg.type) {
      case "peer_joined":
        return this.peerJoined(msg.participant);
      case "peer_left":
        this.setParticipants(this.current.participants.filter((p) => p.id !== msg.peerId));
        return this.emit({ type: "peer_left", peerId: msg.peerId });
      case "talk_state":
        return this.setParticipants(
          this.current.participants.map((p) =>
            p.id === msg.peerId ? { ...p, isSpeaking: msg.isSpeaking, isMuted: msg.muted === true } : p,
          ),
        );
      case "offer":
      case "answer":
      case "ice":
        if (msg.to === this.current.peerId) this.emit({ type: "signal", message: msg });
        return;
      case "room_closed":
        return this.finish({
          kind: "closed",
          reason: msg.reason,
          durationMs: this.clock.now() - this.joinedAt,
          people: this.peak,
        });
      case "host_lost":
        return this.lost();
      default:
        return this.track(msg);
    }
  }

  private relay(data: unknown): void {
    const message = this.current.phase.kind === "joined" ? decodeRelay(data) : null;
    if (message) this.emit({ type: "relay", message });
  }

  /** Guarda la sucesión de `room_state` y si el anfitrión anunció un traspaso. */
  private track(msg: IncomingMessage): void {
    if (msg.type === "room_state") {
      this.succession = { term: msg.term, handover: msg.handover, members: msg.members };
    } else if (msg.type === "host_handover") {
      this.following = true;
    }
  }

  /**
   * Perdió al anfitrión (cierre, `host_lost`, sin pulso o un intento
   * fallido): en una frecu con traspaso sigue el plan; si no, fuera de la
   * pestaña espera a `resume()`; si no, o si se acabó, queda fuera del aire.
   */
  private lost(): void {
    if (this.ended) return;
    if (!this.retry && !this.startRetry()) return this.canHold() ? this.suspend() : this.finish({ kind: "offAir" });
    this.dropSocket();
    const retry = this.retry;
    if (!retry || retry.step >= retry.waits.length) return this.finish({ kind: "offAir" });
    this.wait = this.clock.setTimeout(() => {
      this.wait = null;
      this.connect();
    }, retry.waits[retry.step++]);
  }

  /** Arma los pasos para volver: los del traspaso si lo anunció, o el plan de caída. */
  private startRetry(): boolean {
    const succession = this.succession;
    const self = this.current.peerId;
    if (this.current.phase.kind !== "joined" || !succession?.handover || !self) return false;
    const host = this.current.participants.find((p) => p.isHost)?.id ?? succession.members[0] ?? "";
    const waits = this.following ? [...FOLLOW_WAITS] : failoverWaits(succession.members, host, self);
    this.retry = { waits, step: 0 };
    this.update({ ...this.current, reconnecting: true });
    return true;
  }

  private canHold(): boolean {
    return this.current.phase.kind === "joined" && (this.opts.holdDrop?.() ?? false);
  }

  private suspend(): void {
    this.dropSocket();
    this.suspended = true;
    this.update({ ...this.current, reconnecting: true });
    this.emit({ type: "suspended" });
  }

  /** Llegó el `welcome` de vuelta: sigue en la frecu con [participants]. */
  private rejoined(peerId: string, participants: Participant[]): void {
    this.retry = null;
    this.following = false;
    this.clearTimers();
    const before = this.current.participants.map((p) => p.id).filter((id) => id !== this.current.peerId);
    const now = new Set(participants.map((p) => p.id));
    const sameId = peerId === this.current.peerId;
    this.peak = Math.max(this.peak, participants.length);
    this.update({ ...this.current, peerId, participants, reconnecting: false });
    this.emit({
      type: "rejoined",
      sameId,
      others: participants.map((p) => p.id).filter((id) => id !== peerId),
      gone: before.filter((id) => !now.has(id)),
    });
  }

  private peerJoined(participant: Participant): void {
    const others = this.current.participants.filter((p) => p.id !== participant.id);
    this.setParticipants([...others, participant]);
    this.peak = Math.max(this.peak, this.current.participants.length);
    this.emit({ type: "peer_joined", peerId: participant.id });
  }

  private setParticipants(participants: Participant[]): void {
    this.update({ ...this.current, participants });
  }

  private update(next: SessionState): void {
    this.current = next;
    this.emit({ type: "state" });
  }

  private clearTimers(): void {
    for (const t of this.timers) this.clock.clearTimeout(t);
    this.timers = [];
  }

  /** Suelta el socket vigente con su latido; lo que llegue por él ya no cuenta. */
  private dropSocket(): void {
    this.generation++;
    this.clearTimers();
    for (const i of this.intervals) this.clock.clearInterval(i);
    this.intervals = [];
    const socket = this.socket;
    this.socket = null;
    this.opened = false;
    try {
      socket?.close();
    } catch {
      // Ya estaba cerrado.
    }
  }

  /** Termina la sesión: suelta el socket y los temporizadores, y avisa una vez. */
  private finish(phase: Phase): void {
    if (this.ended) return;
    if (this.wait !== null) this.clock.clearTimeout(this.wait);
    this.wait = null;
    this.retry = null;
    this.suspended = false;
    this.dropSocket();
    this.update({ ...this.current, phase, reconnecting: false });
  }

  private emit(event: SessionEvent): void {
    for (const fn of this.listeners) fn(event);
  }
}

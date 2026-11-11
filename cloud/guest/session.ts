/**
 * Sesión del invitado web con el anfitrión, por el socket de invitado del
 * Worker (`/rooms/<id>/guest`): `join`, `welcome`, participantes, rechazos,
 * latido, `leave` y `room_closed`. Como `SignalingClientDataSource` de la app.
 *
 * Sin DOM: recibe el socket y el reloj por parámetro.
 */

import {
  decode,
  encode,
  joinMessage,
  type IceMessage,
  type IncomingMessage,
  type OutgoingMessage,
  type Participant,
  type SdpMessage,
} from "./protocol";

/** Espera máxima a que el socket abra (`hostUnreachable` en la app). */
export const CONNECT_TIMEOUT_MS = 5_000;
/** Intervalo del `ping`. */
export const HEARTBEAT_MS = 5_000;
/** Sin ningún mensaje del anfitrión en este tiempo, cuenta como caída. */
export const PEER_TIMEOUT_MS = 15_000;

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
  /** Se cayó la señalización y espera volver a su lugar (la fase sigue `joined`). */
  reconnecting: boolean;
}

export type SessionEvent =
  | { type: "state" }
  /** Entró: [others] son quienes ya estaban, a quienes ofrece. */
  | { type: "welcome"; others: string[] }
  /** Se cayó fuera de la pestaña: espera a `resume()`. */
  | { type: "suspended" }
  /** Volvió tras `resume()`: [sameId] si conserva su id; [others], a quienes ofrecer. */
  | { type: "rejoined"; sameId: boolean; others: string[] }
  | { type: "peer_joined"; peerId: string }
  | { type: "peer_left"; peerId: string }
  | { type: "signal"; message: SdpMessage | IceMessage };

export interface SessionOptions {
  url: string;
  name: string;
  code: string;
  openSocket: OpenSocket;
  clock?: Clock;
  /** Si una caída tras el `welcome` espera a `resume()` en vez de terminar (fuera de la pestaña). */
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
  private opened = false;
  private timers: unknown[] = [];
  private intervals: unknown[] = [];
  private lastReceived = 0;
  private joinedAt = 0;
  private peak = 0;
  /** En espera tras una caída, sin socket. */
  private suspended = false;
  /** Volviendo con su id: espera el `welcome`. */
  private rejoining = false;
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
    if (this.socket || this.suspended || this.ended) return;
    this.connect();
  }

  /**
   * En espera tras una caída: abre otro socket y vuelve con su `peerId`.
   * Devuelve si lo intentó.
   */
  resume(): boolean {
    if (!this.suspended || this.ended) return false;
    this.suspended = false;
    this.rejoining = true;
    this.connect();
    return true;
  }

  /** Un socket nuevo; los avisos de los anteriores ya no cuentan. */
  private connect(): void {
    this.opened = false;
    const socket: GuestSocket = this.opts.openSocket(this.opts.url, {
      open: () => this.socket === socket && this.onOpen(),
      message: (data) => this.socket === socket && this.onMessage(data),
      close: () => this.socket === socket && this.onClose(),
    });
    this.socket = socket;
    this.timers.push(
      this.clock.setTimeout(() => {
        if (this.socket === socket && !this.opened) this.finish({ kind: "offAir" });
      }, CONNECT_TIMEOUT_MS),
    );
  }

  /** Envía [message] si el socket está abierto y la sesión sigue. */
  send(message: OutgoingMessage): void {
    if (!this.socket || !this.opened || this.ended) return;
    try {
      this.socket.send(encode(message));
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

  private onOpen(): void {
    if (this.ended) return;
    this.opened = true;
    this.lastReceived = this.clock.now();
    const peerId = this.rejoining ? (this.current.peerId ?? undefined) : undefined;
    this.send(joinMessage(this.opts.name, this.opts.code, peerId));
    this.intervals.push(
      this.clock.setInterval(() => this.send({ type: "ping", timestamp: this.clock.now() }), HEARTBEAT_MS),
      this.clock.setInterval(() => this.checkPulse(), 1_000),
    );
  }

  private checkPulse(): void {
    if (this.clock.now() - this.lastReceived > PEER_TIMEOUT_MS) this.drop();
  }

  private onClose(): void {
    this.drop();
  }

  /** Cayó la señalización: espera si ya estaba dentro y `holdDrop` lo pide; si no, fuera del aire. */
  private drop(): void {
    if (this.ended) return;
    const inside = this.current.phase.kind === "joined" && !this.rejoining;
    if (inside && this.opts.holdDrop?.()) this.suspend();
    else this.finish({ kind: "offAir" });
  }

  private suspend(): void {
    this.stopTimers();
    const socket = this.socket;
    this.socket = null;
    this.opened = false;
    this.suspended = true;
    this.update({ ...this.current, reconnecting: true });
    closeQuietly(socket);
    this.emit({ type: "suspended" });
  }

  private onMessage(data: unknown): void {
    if (this.ended) return;
    this.lastReceived = this.clock.now();
    const msg = decode(data);
    if (!msg) return;
    if (this.current.phase.kind === "connecting" || this.rejoining) this.beforeWelcome(msg);
    else this.inRoom(msg);
  }

  private beforeWelcome(msg: IncomingMessage): void {
    if (msg.type === "rejected") this.finish({ kind: "rejected", reason: msg.reason });
    else if (msg.type === "host_lost") this.finish({ kind: "offAir" });
    else if (msg.type === "welcome") this.welcomed(msg);
  }

  /** El `welcome`: la primera vez fija la hora de llegada; al volver la conserva. */
  private welcomed(msg: Extract<IncomingMessage, { type: "welcome" }>): void {
    const again = this.rejoining;
    const sameId = msg.peerId === this.current.peerId;
    this.rejoining = false;
    if (!again) this.joinedAt = this.clock.now();
    this.peak = Math.max(again ? this.peak : 0, msg.participants.length);
    this.update({
      phase: { kind: "joined" },
      peerId: msg.peerId,
      roomName: msg.roomName ?? (again ? this.current.roomName : undefined),
      note: msg.note ?? (again ? this.current.note : undefined),
      participants: msg.participants,
      reconnecting: false,
    });
    const others = msg.participants.map((p) => p.id).filter((id) => id !== msg.peerId);
    this.emit(again ? { type: "rejoined", sameId, others } : { type: "welcome", others });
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
        return this.finish({ kind: "offAir" });
      default:
    }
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

  /** Termina la sesión: suelta el socket y los temporizadores, y avisa una vez. */
  private finish(phase: Phase): void {
    if (this.ended) return;
    this.stopTimers();
    this.suspended = false;
    this.rejoining = false;
    const socket = this.socket;
    this.update({ ...this.current, phase, reconnecting: false });
    closeQuietly(socket);
  }

  private stopTimers(): void {
    for (const t of this.timers) this.clock.clearTimeout(t);
    for (const i of this.intervals) this.clock.clearInterval(i);
    this.timers = [];
    this.intervals = [];
  }

  private emit(event: SessionEvent): void {
    for (const fn of this.listeners) fn(event);
  }
}

function closeQuietly(socket: GuestSocket | null): void {
  try {
    socket?.close();
  } catch {
    // Ya estaba cerrado.
  }
}

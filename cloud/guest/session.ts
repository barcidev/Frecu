/**
 * Sesión del invitado web con el anfitrión, por el socket de invitado del
 * Worker (`/rooms/<id>/guest`): `join`, `welcome`, participantes, rechazos,
 * latido, `leave` y `room_closed`. Como `SignalingClientDataSource` de la app.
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
}

export type SessionEvent =
  | { type: "state" }
  /** Entró: [others] son quienes ya estaban, a quienes ofrece. */
  | { type: "welcome"; others: string[] }
  | { type: "peer_joined"; peerId: string }
  | { type: "peer_left"; peerId: string }
  | { type: "signal"; message: SdpMessage | IceMessage }
  /** Mensajes rápidos y audio compartido, ya en la sala, para sus módulos. */
  | { type: "relay"; message: RelayMessage };

export interface SessionOptions {
  url: string;
  name: string;
  code: string;
  openSocket: OpenSocket;
  clock?: Clock;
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
  private current: SessionState = { phase: { kind: "connecting" }, peerId: null, participants: [] };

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
    if (this.socket) return;
    this.socket = this.opts.openSocket(this.opts.url, {
      open: () => this.onOpen(),
      message: (data) => this.onMessage(data),
      close: () => this.onClose(),
    });
    this.timers.push(
      this.clock.setTimeout(() => {
        if (!this.opened) this.finish({ kind: "offAir" });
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
    this.send(joinMessage(this.opts.name, this.opts.code));
    this.intervals.push(
      this.clock.setInterval(() => this.send({ type: "ping", timestamp: this.clock.now() }), HEARTBEAT_MS),
      this.clock.setInterval(() => this.checkPulse(), 1_000),
    );
  }

  private checkPulse(): void {
    if (this.clock.now() - this.lastReceived > PEER_TIMEOUT_MS) this.finish({ kind: "offAir" });
  }

  private onClose(): void {
    if (!this.ended) this.finish({ kind: "offAir" });
  }

  private onMessage(data: unknown): void {
    if (this.ended) return;
    this.lastReceived = this.clock.now();
    const msg = decode(data);
    if (!msg) return this.relay(data);
    if (this.current.phase.kind === "connecting") this.beforeWelcome(msg);
    else this.inRoom(msg);
  }

  private beforeWelcome(msg: IncomingMessage): void {
    if (msg.type === "rejected") this.finish({ kind: "rejected", reason: msg.reason });
    else if (msg.type === "host_lost") this.finish({ kind: "offAir" });
    else if (msg.type === "welcome") {
      this.joinedAt = this.clock.now();
      this.peak = msg.participants.length;
      this.update({
        phase: { kind: "joined" },
        peerId: msg.peerId,
        roomName: msg.roomName,
        note: msg.note,
        participants: msg.participants,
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
        return this.finish({ kind: "offAir" });
      default:
    }
  }

  private relay(data: unknown): void {
    const message = this.current.phase.kind === "joined" ? decodeRelay(data) : null;
    if (message) this.emit({ type: "relay", message });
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
    for (const t of this.timers) this.clock.clearTimeout(t);
    for (const i of this.intervals) this.clock.clearInterval(i);
    this.timers = [];
    this.intervals = [];
    const socket = this.socket;
    this.update({ ...this.current, phase });
    try {
      socket?.close();
    } catch {
      // Ya estaba cerrado.
    }
  }

  private emit(event: SessionEvent): void {
    for (const fn of this.listeners) fn(event);
  }
}

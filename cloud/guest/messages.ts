/**
 * Mensajes rápidos y SOS del invitado web, como `RoomMessages` y
 * `SosAlerts` de la app: envía los predefinidos (y «Voy en camino»), lleva
 * el aviso de la isla y los SOS sin atender, y vibra. El navegador no envía
 * SOS (fuera de la épica), pero sí los recibe.
 *
 * Sin DOM: recibe el envío, la vibración, los nombres y el reloj.
 */

import type { QuickKind, QuickMessage } from "./protocol";
import { systemClock, type Clock } from "./session";

/** Lo que dura un aviso en la isla (`RoomIslandEvent.duration`). */
export const ISLAND_EVENT_MS = 2_600;
/** Cada cuánto vuelve a vibrar un SOS sin atender (`SosAlertLayer.remindEvery`). */
export const SOS_REMIND_MS = 5_000;
/** Los de la hoja de mensajes, en su orden (`QuickMessageKind.presets`). */
export const PRESETS: readonly QuickKind[] = ["behind", "stop", "fuel", "ok"];

/** Patrones de `navigator.vibrate`, como `HapticPattern` de la app. */
export const VIBRATION = {
  /** Un toque corto: se envió. */
  tick: [20],
  /** Dos toques suaves: llegó un mensaje. */
  talk: [30, 90, 30],
  /** Tres pulsos largos: llegó un SOS. */
  sos: [400, 200, 400, 200, 400],
} as const satisfies Record<string, readonly number[]>;

/** Aviso de la isla: un mensaje que llegó o el que se envió. */
export type IslandEvent =
  | { kind: "received"; peerId: string; name: string; message: QuickKind }
  | { kind: "sent"; message: QuickKind };

/** SOS sin atender de [peerId]. */
export interface SosAlert {
  peerId: string;
  name: string;
}

export interface MessagesOptions {
  /** Id propio en la frecu. */
  peerId: string;
  send(message: QuickMessage): void;
  /** Nombre de quien está en la frecu; `undefined` si no está. */
  nameOf(peerId: string): string | undefined;
  vibrate(pattern: readonly number[]): void;
  onChange(): void;
  clock?: Clock;
}

export class Messages {
  private readonly clock: Clock;
  private current: IslandEvent | null = null;
  private pending: SosAlert[] = [];
  private eventTimer: unknown = null;
  private remindTimer: unknown = null;

  constructor(private readonly opts: MessagesOptions) {
    this.clock = opts.clock ?? systemClock;
  }

  /** El aviso de la isla, si hay uno. */
  get event(): IslandEvent | null {
    return this.current;
  }

  /** Los SOS sin atender, el más antiguo primero. */
  get alerts(): readonly SosAlert[] {
    return this.pending;
  }

  /** Envía [kind] a toda la frecu (un predefinido u `onMyWay`; nunca SOS). */
  send(kind: QuickKind): void {
    if (kind === "sos") return;
    this.post(kind);
    this.show({ kind: "sent", message: kind });
    this.opts.vibrate(VIBRATION.tick);
  }

  /** Un `quick_message` de otra persona de la frecu. */
  receive(msg: QuickMessage): void {
    if (msg.peerId === this.opts.peerId) return;
    const name = this.opts.nameOf(msg.peerId);
    if (name === undefined) return;
    if (msg.kind === "sos") return this.alarm(msg.peerId, name);
    this.show({ kind: "received", peerId: msg.peerId, name, message: msg.kind });
    this.opts.vibrate(VIBRATION.talk);
  }

  /** Atiende el SOS de [peerId]; con [onMyWay] responde «Voy en camino» a todos. */
  dismiss(peerId: string, onMyWay = false): void {
    const before = this.pending.length;
    this.pending = this.pending.filter((a) => a.peerId !== peerId);
    if (this.pending.length === 0) this.stopReminder();
    if (onMyWay) this.post("onMyWay");
    if (this.pending.length !== before) this.opts.onChange();
  }

  /** Olvida todo al terminar la sala. */
  dispose(): void {
    this.clock.clearTimeout(this.eventTimer);
    this.eventTimer = null;
    this.stopReminder();
    this.current = null;
    this.pending = [];
  }

  private post(kind: QuickKind): void {
    this.opts.send({ type: "quick_message", peerId: this.opts.peerId, kind });
  }

  private alarm(peerId: string, name: string): void {
    if (this.pending.some((a) => a.peerId === peerId)) return;
    this.pending = [...this.pending, { peerId, name }];
    this.opts.vibrate(VIBRATION.sos);
    this.remindTimer ??= this.clock.setInterval(() => this.opts.vibrate(VIBRATION.sos), SOS_REMIND_MS);
    this.opts.onChange();
  }

  private stopReminder(): void {
    if (this.remindTimer === null) return;
    this.clock.clearInterval(this.remindTimer);
    this.remindTimer = null;
  }

  private show(event: IslandEvent): void {
    this.clock.clearTimeout(this.eventTimer);
    this.current = event;
    this.eventTimer = this.clock.setTimeout(() => {
      this.eventTimer = null;
      this.current = null;
      this.opts.onChange();
    }, ISLAND_EVENT_MS);
    this.opts.onChange();
  }
}

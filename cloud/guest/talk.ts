/**
 * Hablar en la frecu: PTT y micrófono abierto con `track.enabled` (nunca se
 * renegocia para silenciar), y `talk_state` para que los demás lo vean.
 * Como `setMicrophoneEnabled` y `announceTalkState` de la app.
 *
 * En micrófono abierto el invitado web no detecta la voz: envía
 * `isSpeaking: false` (abierto) o `muted: true` (silenciado).
 */

import type { TalkStateMessage } from "./protocol";
import { systemClock, type Clock } from "./session";

export type TalkMode = "ptt" | "open";

export interface TalkState {
  mode: TalkMode;
  /** La pista transmite. */
  transmitting: boolean;
  /** Silenciado en micrófono abierto. */
  muted: boolean;
  /** Hay micrófono. */
  available: boolean;
  /** Desde cuándo transmite en PTT (para «Al aire · mm:ss»). */
  since: number | null;
}

export interface TalkOptions {
  peerId: string;
  /** La pista del micrófono, o `null` si no hay permiso. */
  track: { enabled: boolean } | null;
  send(message: TalkStateMessage): void;
  onChange?: () => void;
  clock?: Clock;
}

export class Talk {
  private readonly clock: Clock;
  private mode: TalkMode = "ptt";
  private pressed = false;
  private muted = false;
  private since: number | null = null;

  constructor(private readonly opts: TalkOptions) {
    this.clock = opts.clock ?? systemClock;
    this.apply();
  }

  get state(): TalkState {
    return {
      mode: this.mode,
      transmitting: this.transmitting,
      muted: this.muted,
      available: this.opts.track !== null,
      since: this.since,
    };
  }

  /** Mantiene el botón (o la barra espaciadora) en PTT. */
  press(): void {
    if (!this.opts.track || this.mode !== "ptt" || this.pressed) return;
    this.pressed = true;
    this.since = this.clock.now();
    this.changed();
  }

  /** Suelta el botón en PTT. */
  release(): void {
    if (!this.pressed) return;
    this.pressed = false;
    this.since = null;
    this.changed();
  }

  /** Toca el botón en micrófono abierto: silencia o vuelve a abrir. */
  tap(): void {
    if (!this.opts.track || this.mode !== "open") return;
    this.muted = !this.muted;
    this.changed();
  }

  /** PTT o «Abierto». */
  setMode(mode: TalkMode): void {
    if (!this.opts.track || mode === this.mode) return;
    this.mode = mode;
    this.pressed = false;
    this.muted = false;
    this.since = null;
    this.changed();
  }

  /** Reenvía el estado propio (cuando entra alguien). */
  announce(): void {
    const msg: TalkStateMessage = {
      type: "talk_state",
      peerId: this.opts.peerId,
      isSpeaking: this.mode === "ptt" && this.pressed,
    };
    if (this.mode === "open" && this.muted) msg.muted = true;
    this.opts.send(msg);
  }

  private get transmitting(): boolean {
    return this.mode === "ptt" ? this.pressed : !this.muted;
  }

  private apply(): void {
    if (this.opts.track) this.opts.track.enabled = this.transmitting;
  }

  private changed(): void {
    this.apply();
    this.announce();
    this.opts.onChange?.();
  }
}

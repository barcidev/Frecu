/**
 * Hablar en la frecu: PTT y micrófono abierto con `track.enabled` (nunca se
 * renegocia para silenciar), y `talk_state` para que los demás lo vean.
 * Como `setMicrophoneEnabled`, `VoiceActivityDetector` y `announceTalkState`
 * de la app.
 *
 * En micrófono abierto mide la actividad y el nivel real con `AnalyserNode`
 * para emitir `isSpeaking: true/false` y alimentar el nivel en la UI.
 */

import type { TalkStateMessage } from "./protocol";
import { systemClock, type Clock } from "./session";

export type TalkMode = "ptt" | "open";

/** Umbral de voz en micrófono abierto, en dBFS (como `openMicVoiceThresholdDb` de la app). */
export const OPEN_MIC_THRESHOLD_DB = -36;
/** Retención tras el último nivel sobre el umbral (como `openMicVoiceHold` de la app). */
export const OPEN_MIC_HOLD_MS = 400;
/** Cada cuánto se muestrea el `AnalyserNode` del micrófono en modo abierto. */
export const MIC_METER_INTERVAL_MS = 50;
const ANALYSER_FFT_SIZE = 1024;
const METER_FLOOR_DB = 48;

/**
 * Pasa la amplitud RMS lineal (0..1) a la escala del VU en decibelios:
 * −48 dB o menos es 0, −24 dB es 0,5 y 0 dB es 1 (como `voiceMeterLevel`).
 */
export function voiceMeterLevel(audioLevel: number): number {
  if (!(audioLevel > 0)) return 0;
  const db = 20 * Math.log10(audioLevel);
  return Math.min(1, Math.max(0, 1 + db / METER_FLOOR_DB));
}

export interface VoiceDetectorOptions {
  onChanged: (active: boolean) => void;
  thresholdDb?: number;
  holdMs?: number;
  clock?: Clock;
}

/**
 * Decide si hay voz a partir de la amplitud RMS lineal (0..1): se enciende
 * al superar el umbral y se apaga tras `holdMs` sin superarlo.
 */
export class VoiceActivityDetector {
  readonly threshold: number;
  private readonly holdMs: number;
  private readonly clock: Clock;
  private readonly onChanged: (active: boolean) => void;
  private timer: unknown = null;
  private level = 0;
  private active = false;

  constructor(opts: VoiceDetectorOptions) {
    this.onChanged = opts.onChanged;
    this.holdMs = opts.holdMs ?? OPEN_MIC_HOLD_MS;
    this.clock = opts.clock ?? systemClock;
    this.threshold = Math.pow(10, (opts.thresholdDb ?? OPEN_MIC_THRESHOLD_DB) / 20);
  }

  get isActive(): boolean {
    return this.active;
  }

  add(level: number): void {
    this.level = level;
    if (level < this.threshold) return;
    this.clock.clearTimeout(this.timer);
    this.timer = this.clock.setTimeout(() => this.release(), this.holdMs);
    if (this.active) return;
    this.active = true;
    this.onChanged(true);
  }

  /** Vuelve al silencio sin avisar (al silenciar, cambiar a PTT o cerrar). */
  reset(): void {
    this.clock.clearTimeout(this.timer);
    this.timer = null;
    this.level = 0;
    this.active = false;
  }

  private release(): void {
    if (this.level >= this.threshold) {
      this.timer = this.clock.setTimeout(() => this.release(), this.holdMs);
      return;
    }
    this.timer = null;
    this.active = false;
    this.onChanged(false);
  }
}

export interface MicAnalyserLike {
  fftSize: number;
  getFloatTimeDomainData?(array: Float32Array): void;
  getByteTimeDomainData?(array: Uint8Array): void;
  disconnect?(): void;
}

export interface MicSourceLike {
  connect(dest: unknown): void;
  disconnect(): void;
}

export interface MicAudioContextLike {
  readonly state: string;
  resume(): Promise<void>;
  close?(): Promise<void>;
  createAnalyser(): MicAnalyserLike;
  createMediaStreamSource(stream: unknown): MicSourceLike;
}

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
  /** Hay voz activa (PTT pulsado, o voz detectada en micrófono abierto). */
  speaking: boolean;
  /** Nivel actual del micrófono en la escala del VU (0..1). */
  level: number;
}

export interface PttLevelTarget {
  mode: TalkMode;
  dis: boolean;
  tx: boolean;
  muted: boolean;
  level: number;
  levelFn: ((t: number) => number) | null;
}

export function clampUnit(value: number): number {
  return Math.min(1, Math.max(0, value));
}

/**
 * Sincroniza el estado del botón PTT/abierto: en modo `open` usa `ptt.level`
 * con el nivel real del micrófono (`levelFn = null`); en `ptt` usa `syntheticLevel`.
 */
export function syncPttTalk(
  ptt: PttLevelTarget,
  talk: TalkState | null,
  joined: boolean,
  micLevel: number,
  syntheticLevel: (t: number) => number,
): void {
  ptt.mode = talk?.mode ?? "ptt";
  ptt.dis = !joined || !talk?.available;
  ptt.tx = talk?.transmitting ?? false;
  ptt.muted = talk?.mode === "open" && talk.muted;
  if (ptt.mode === "open") {
    ptt.levelFn = null;
    ptt.level = ptt.tx && !ptt.dis ? clampUnit(micLevel) : 0;
  } else {
    ptt.level = 0;
    ptt.levelFn = ptt.tx ? syntheticLevel : null;
  }
}

/**
 * Nivel del nodo propio en la malla: en modo `open` lee el nivel real solo
 * mientras hay voz (`talk.speaking`); en `ptt` usa `syntheticLevel`.
 */
export function selfNodeLevelFn(
  talk: TalkState | null,
  readMicLevel: () => number,
  syntheticLevel: (t: number) => number,
): ((t: number) => number) | null {
  if (!talk?.transmitting) return null;
  if (talk.mode === "open") return talk.speaking ? readMicLevel : null;
  return syntheticLevel;
}

export interface TalkOptions {
  peerId: string;
  /** La pista del micrófono, o `null` si no hay permiso. */
  track: { enabled: boolean; readyState?: string } | null;
  /** Flujo del micrófono para medir el nivel en modo abierto. */
  stream?: unknown | null;
  /** Crea el `AudioContext` cuando hace falta medir en modo abierto. */
  createAudioContext?: () => MicAudioContextLike | null;
  send(message: TalkStateMessage): void;
  onLevel?: (level: number) => void;
  onChange?: () => void;
  clock?: Clock;
}

export class Talk {
  private readonly clock: Clock;
  private readonly vad: VoiceActivityDetector;
  private mode: TalkMode = "ptt";
  private pressed = false;
  private muted = false;
  private since: number | null = null;
  private meterLevel = 0;
  private ctx: MicAudioContextLike | null = null;
  private source: MicSourceLike | null = null;
  private analyser: MicAnalyserLike | null = null;
  private floatBuf: Float32Array<ArrayBuffer> | null = null;
  private byteBuf: Uint8Array<ArrayBuffer> | null = null;
  private pollTimer: unknown = null;
  private disposed = false;

  constructor(private readonly opts: TalkOptions) {
    this.clock = opts.clock ?? systemClock;
    this.vad = new VoiceActivityDetector({
      clock: this.clock,
      onChanged: () => this.onVadChanged(),
    });
    this.apply();
  }

  get state(): TalkState {
    return {
      mode: this.mode,
      transmitting: this.transmitting,
      muted: this.muted,
      available: this.opts.track !== null,
      since: this.since,
      speaking: this.speaking,
      level: this.meterLevel,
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
    if (this.muted) this.stopMeter(true);
    this.changed();
    if (!this.muted) this.startMeter();
  }

  /** PTT o «Abierto». */
  setMode(mode: TalkMode): void {
    if (!this.opts.track || mode === this.mode) return;
    this.mode = mode;
    this.pressed = false;
    this.muted = false;
    this.since = null;
    if (mode !== "open") this.stopMeter(true);
    this.changed();
    if (mode === "open") this.startMeter();
  }

  /** Reenvía el estado propio (cuando entra alguien). */
  announce(): void {
    const msg: TalkStateMessage = {
      type: "talk_state",
      peerId: this.opts.peerId,
      isSpeaking: this.speaking,
    };
    if (this.mode === "open" && this.muted) msg.muted = true;
    this.opts.send(msg);
  }

  /** Libera el medidor, los nodos Web Audio y el `AudioContext` al cerrar o cambiar de pista. */
  dispose(): void {
    if (this.disposed) return;
    this.disposed = true;
    this.stopMeter(false);
    const ctx = this.ctx;
    this.ctx = null;
    if (ctx?.close) void ctx.close().catch(() => undefined);
  }

  private get transmitting(): boolean {
    return this.mode === "ptt" ? this.pressed : !this.muted;
  }

  private get speaking(): boolean {
    if (this.mode === "ptt") return this.pressed;
    return !this.muted && this.vad.isActive;
  }

  private apply(): void {
    if (this.opts.track) this.opts.track.enabled = this.transmitting;
  }

  private changed(): void {
    this.apply();
    this.announce();
    this.opts.onChange?.();
  }

  private onVadChanged(): void {
    if (this.disposed || this.mode !== "open" || this.muted) return;
    this.announce();
    this.opts.onChange?.();
  }

  private startMeter(): void {
    if (!this.canMeasure()) return;
    const ctx = this.ensureContext();
    if (!ctx) return;
    if (ctx.state !== "running") void ctx.resume().catch(() => undefined);
    if (!this.attachAnalyser(ctx, this.opts.stream)) return;
    this.clock.clearInterval(this.pollTimer);
    this.pollTimer = this.clock.setInterval(() => this.poll(), MIC_METER_INTERVAL_MS);
  }

  private canMeasure(): boolean {
    const { track, stream, createAudioContext } = this.opts;
    if (this.disposed || this.mode !== "open" || this.muted) return false;
    return Boolean(track && track.readyState !== "ended" && stream && createAudioContext);
  }

  private ensureContext(): MicAudioContextLike | null {
    if (this.ctx) return this.ctx;
    try {
      this.ctx = this.opts.createAudioContext?.() ?? null;
    } catch {
      this.ctx = null;
    }
    return this.ctx;
  }

  private attachAnalyser(ctx: MicAudioContextLike, stream: unknown): boolean {
    try {
      this.source = ctx.createMediaStreamSource(stream);
      this.analyser = ctx.createAnalyser();
      this.analyser.fftSize = ANALYSER_FFT_SIZE;
      this.source.connect(this.analyser);
    } catch {
      this.disconnectNodes();
      return false;
    }
    return this.allocateBuffers(this.analyser);
  }

  private allocateBuffers(analyser: MicAnalyserLike): boolean {
    const size = analyser.fftSize || ANALYSER_FFT_SIZE;
    this.floatBuf = typeof analyser.getFloatTimeDomainData === "function" ? new Float32Array(size) : null;
    this.byteBuf = !this.floatBuf && typeof analyser.getByteTimeDomainData === "function" ? new Uint8Array(size) : null;
    if (this.floatBuf || this.byteBuf) return true;
    this.disconnectNodes();
    return false;
  }

  private stopMeter(notify: boolean): void {
    this.clock.clearInterval(this.pollTimer);
    this.pollTimer = null;
    this.disconnectNodes();
    this.vad.reset();
    const prev = this.meterLevel;
    this.meterLevel = 0;
    if (notify && prev !== 0) this.opts.onLevel?.(0);
  }

  private disconnectNodes(): void {
    try {
      this.source?.disconnect();
    } catch {
      // Ya desconectado.
    }
    try {
      this.analyser?.disconnect?.();
    } catch {
      // Ya desconectado.
    }
    this.source = null;
    this.analyser = null;
    this.floatBuf = null;
    this.byteBuf = null;
  }

  private poll(): void {
    if (this.disposed || this.mode !== "open" || this.muted || !this.analyser) return;
    if (this.ctx && this.ctx.state !== "running") void this.ctx.resume().catch(() => undefined);
    const rms = this.readRms();
    const vu = voiceMeterLevel(rms);
    this.meterLevel = vu;
    this.opts.onLevel?.(vu);
    this.vad.add(rms);
  }

  private readRms(): number {
    const analyser = this.analyser;
    if (!analyser) return 0;
    if (this.floatBuf && analyser.getFloatTimeDomainData) {
      analyser.getFloatTimeDomainData(this.floatBuf);
      let sum = 0;
      for (let i = 0; i < this.floatBuf.length; i++) sum += this.floatBuf[i] * this.floatBuf[i];
      return Math.sqrt(sum / this.floatBuf.length);
    }
    if (this.byteBuf && analyser.getByteTimeDomainData) {
      analyser.getByteTimeDomainData(this.byteBuf);
      let sum = 0;
      for (let i = 0; i < this.byteBuf.length; i++) {
        const s = (this.byteBuf[i] - 128) / 128;
        sum += s * s;
      }
      return Math.sqrt(sum / this.byteBuf.length);
    }
    return 0;
  }
}

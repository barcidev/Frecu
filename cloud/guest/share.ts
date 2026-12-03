/**
 * El audio compartido en quien lo oye, como `ShareAudioRepositoryImpl` de
 * la app: quién comparte (`share_audio`), el enlace aparte de solo
 * recepción (`share_offer` respondido con `share_answer` y `share_ice`),
 * el Opus de música, el volumen propio, la atenuación mientras alguien
 * habla y la entrada suave. El invitado web no comparte (fuera de la épica).
 *
 * Sin DOM: recibe la fábrica de conexiones, los servidores ICE y el reloj.
 */

import { MAX_PENDING_ICE, tuneOpusWith, type IceCandidateInit, type IceServer, type PeerLike } from "./mesh";
import type { ShareAudioMessage, ShareIceMessage, ShareSdpMessage } from "./protocol";
import { systemClock, type Clock } from "./session";

/** Parte del volumen que queda mientras alguien habla (`sharedAudioDuck`). */
export const SHARED_AUDIO_DUCK = 0.25;
/** Lo que tarda en entrar, de 0 a su volumen (`sharedAudioFadeIn`). */
export const SHARED_AUDIO_FADE_MS = 1_000;
/** Cada cuánto sube el volumen durante la entrada suave. */
const FADE_STEP_MS = 50;

/** Opus de música, como `tuneOpusMusic` de `opus_sdp.dart`. */
const OPUS_MUSIC: Readonly<Record<string, string>> = {
  stereo: "1",
  "sprop-stereo": "1",
  maxaveragebitrate: "96000",
  maxplaybackrate: "48000",
  useinbandfec: "1",
};

/** [sdp] con el Opus de música (estéreo, 96 kbps) en cada `a=fmtp`. */
export function tuneOpusMusic(sdp: string): string {
  return tuneOpusWith(sdp, OPUS_MUSIC);
}

/**
 * Volumen del audio compartido: [volume] (0..1) elegido aquí, 0 si está
 * silenciado y al 25 % mientras alguien habla. Las voces no cambian.
 */
export function sharedAudioVolume(volume: number, o: { muted: boolean; someoneSpeaking: boolean }): number {
  if (o.muted) return 0;
  const chosen = Math.min(1, Math.max(0, volume));
  return o.someoneSpeaking ? chosen * SHARED_AUDIO_DUCK : chosen;
}

/** Entrada suave: parte del volumen tras [elapsedMs], lineal de 0 a 1 en [overMs]. */
export function fadeIn(elapsedMs: number, overMs = SHARED_AUDIO_FADE_MS): number {
  if (overMs <= 0) return 1;
  return Math.min(1, Math.max(0, elapsedMs / overMs));
}

/** Lo que muestra la franja. */
export interface ShareView {
  sharerId: string;
  volume: number;
  muted: boolean;
  /** Alguien habla y el audio compartido baja. */
  ducked: boolean;
}

/** Quien comparte audio y su estado, oculto mientras la sala reconecta o si ya salió. */
export function visibleShare<P extends { id: string }>(state: {
  reconnecting: boolean;
  participants: readonly P[];
  share: ShareView | null;
}): { sharer: P; view: ShareView } | null {
  if (state.reconnecting || !state.share) return null;
  const sharer = state.participants.find((p) => p.id === state.share?.sharerId);
  return sharer ? { sharer, view: state.share } : null;
}

export interface SharedAudioOptions {
  /** Id propio en la frecu. */
  localId: string;
  iceServers: Promise<IceServer[]>;
  createPeer(config: { iceServers: IceServer[] }, peerId: string): PeerLike;
  send(message: ShareSdpMessage | ShareIceMessage): void;
  /** La pista del audio compartido, o `null` cuando deja de sonar. */
  onStream(stream: unknown): void;
  /** El volumen que debe sonar (0..1); solo cuando cambia. */
  onLevel(level: number): void;
  onChange(): void;
  clock?: Clock;
}

interface Receiver {
  peerId: string;
  pc: PeerLike | null;
  ready: boolean;
  pendingIce: IceCandidateInit[];
}

type ShareMessage = ShareAudioMessage | ShareSdpMessage | ShareIceMessage;

export class SharedAudio {
  private readonly clock: Clock;
  private iceServers: Promise<IceServer[]>;
  private sharerId: string | null = null;
  private receiver: Receiver | null = null;
  private volume = 1;
  private muted = false;
  private speaking = false;
  private fadeStart: number | null = null;
  private fadeTimer: unknown = null;
  private applied: number | null = null;
  private closed = false;

  constructor(private readonly opts: SharedAudioOptions) {
    this.clock = opts.clock ?? systemClock;
    this.iceServers = opts.iceServers;
  }

  /** Actualiza los servidores ICE para los enlaces de audio compartido que se creen desde ahora. */
  setIceServers(servers: IceServer[]): void {
    this.iceServers = Promise.resolve(servers);
  }

  get state(): ShareView | null {
    if (this.sharerId === null) return null;
    return { sharerId: this.sharerId, volume: this.volume, muted: this.muted, ducked: this.speaking };
  }

  /** Atiende `share_audio`, `share_offer` y `share_ice` (`share_answer` es de quien comparte). */
  async handle(msg: ShareMessage): Promise<void> {
    if (this.closed) return;
    if (msg.type === "share_audio") return this.onShareAudio(msg.peerId, msg.active);
    if (msg.to !== this.opts.localId) return;
    if (msg.type === "share_offer") return this.onOffer(msg.from, msg.sdp);
    if (msg.type === "share_ice") return this.onIce(msg);
  }

  /** Salió [peerId]: si compartía, deja de sonar. */
  peerLeft(peerId: string): void {
    if (this.sharerId === peerId) this.forgetSharer();
  }

  /** Al caer el anfitrión: detiene la reproducción y limpia la franja, listo para volver a oír. */
  clear(): void {
    if (this.closed || (this.sharerId === null && !this.receiver)) return;
    this.forgetSharer();
  }

  setVolume(volume: number): void {
    this.volume = Math.min(1, Math.max(0, volume));
    this.changed();
  }

  setMuted(muted: boolean): void {
    this.muted = muted;
    this.changed();
  }

  /** Si alguien habla (otra persona, o la propia en PTT). */
  setSpeaking(someone: boolean): void {
    if (someone === this.speaking) return;
    this.speaking = someone;
    this.changed();
  }

  /** Termina la sala: cierra el enlace y ya no atiende nada. */
  close(): void {
    this.closed = true;
    this.closeReceiver();
    this.sharerId = null;
  }

  private onShareAudio(peerId: string, active: boolean): void {
    if (peerId === this.opts.localId) return;
    if (!active) {
      if (this.sharerId === peerId) this.forgetSharer();
      return;
    }
    if (this.sharerId === peerId) return;
    this.closeReceiver();
    this.sharerId = peerId;
    this.opts.onChange();
  }

  private async onOffer(from: string, sdp: string): Promise<void> {
    // Una oferta de quien no comparte: alguien a quien el anfitrión no dejó.
    if (this.sharerId !== null && this.sharerId !== from) return;
    if (this.sharerId === null) {
      this.sharerId = from;
      this.opts.onChange();
    }
    this.closeReceiver();
    const receiver: Receiver = { peerId: from, pc: null, ready: false, pendingIce: [] };
    this.receiver = receiver;
    const iceServers = await this.iceServers;
    if (this.receiver !== receiver) return;
    const pc = this.opts.createPeer({ iceServers }, from);
    receiver.pc = pc;
    this.wire(receiver, pc);
    try {
      await pc.setRemoteDescription({ type: "offer", sdp });
      if (this.receiver !== receiver) return;
      const answer = tuneOpusMusic((await pc.createAnswer()).sdp ?? "");
      if (this.receiver !== receiver) return;
      await pc.setLocalDescription({ type: "answer", sdp: answer });
      if (this.receiver !== receiver) return;
      await this.markReady(receiver, pc);
      this.startFade();
      this.opts.send({ type: "share_answer", from: this.opts.localId, to: from, sdp: answer });
    } catch {
      // Una negociación fallida deja sin audio compartido; la voz sigue igual.
    }
  }

  private async onIce(msg: ShareIceMessage): Promise<void> {
    const receiver = this.receiver;
    if (!receiver || receiver.peerId !== msg.from) return;
    const candidate = { candidate: msg.candidate, sdpMid: msg.sdpMid ?? null, sdpMLineIndex: msg.sdpMLineIndex ?? null };
    if (!receiver.ready || !receiver.pc) {
      if (receiver.pendingIce.length < MAX_PENDING_ICE) receiver.pendingIce.push(candidate);
      return;
    }
    try {
      await receiver.pc.addIceCandidate(candidate);
    } catch {
      // Un candidato viejo o inválido no rompe el enlace.
    }
  }

  private async markReady(receiver: Receiver, pc: PeerLike): Promise<void> {
    receiver.ready = true;
    for (const candidate of receiver.pendingIce.splice(0)) {
      try {
        await pc.addIceCandidate(candidate);
      } catch {
        // Igual que arriba.
      }
    }
  }

  private wire(receiver: Receiver, pc: PeerLike): void {
    pc.onicecandidate = (e) => {
      const c = e.candidate;
      if (!c?.candidate || this.receiver !== receiver) return;
      this.opts.send({
        type: "share_ice",
        from: this.opts.localId,
        to: receiver.peerId,
        candidate: c.candidate,
        sdpMid: c.sdpMid ?? null,
        sdpMLineIndex: c.sdpMLineIndex ?? null,
      });
    };
    pc.ontrack = (e) => {
      if (this.receiver !== receiver) return;
      // Sin `msid` el navegador no arma un stream: se entrega la pista sola.
      const stream = e.streams[0] ?? (e as { track?: unknown }).track;
      if (stream) this.opts.onStream(stream);
    };
  }

  private forgetSharer(): void {
    this.closeReceiver();
    this.sharerId = null;
    this.opts.onChange();
  }

  private closeReceiver(): void {
    const receiver = this.receiver;
    this.receiver = null;
    this.clock.clearInterval(this.fadeTimer);
    this.fadeTimer = null;
    this.fadeStart = null;
    this.applied = null;
    if (!receiver) return;
    try {
      receiver.pc?.close();
    } catch {
      // Ya cerrado.
    }
    this.opts.onStream(null);
  }

  private startFade(): void {
    this.fadeStart = this.clock.now();
    this.applied = null;
    this.apply();
    this.clock.clearInterval(this.fadeTimer);
    this.fadeTimer = this.clock.setInterval(() => this.apply(), FADE_STEP_MS);
  }

  private changed(): void {
    this.apply();
    this.opts.onChange();
  }

  /** Fija el volumen del audio compartido mientras suena. */
  private apply(): void {
    if (!this.receiver || this.fadeStart === null) return;
    const fade = fadeIn(this.clock.now() - this.fadeStart);
    if (fade >= 1 && this.fadeTimer !== null) {
      this.clock.clearInterval(this.fadeTimer);
      this.fadeTimer = null;
    }
    const level = sharedAudioVolume(this.volume, { muted: this.muted, someoneSpeaking: this.speaking }) * fade;
    if (level === this.applied) return;
    this.applied = level;
    this.opts.onLevel(level);
  }
}

/* ---------- Salida de audio (sin DOM) ---------- */

export interface NavigatorLike {
  userAgent?: string;
  platform?: string;
  maxTouchPoints?: number;
}

export interface AudioElLike {
  srcObject: unknown;
  muted: boolean;
  volume: number;
  play(): Promise<void>;
}

export interface GainNodeLike {
  gain: { value: number };
  connect(dest: unknown): void;
}

export interface MediaSourceLike {
  connect(dest: unknown): void;
  disconnect(): void;
}

export interface AudioContextLike {
  readonly state: string;
  readonly destination: unknown;
  resume(): Promise<void>;
  createGain(): GainNodeLike;
  createMediaStreamSource(stream: unknown): MediaSourceLike;
}

export interface SharedAudioOutDeps {
  el: AudioElLike;
  navigator?: NavigatorLike | null;
  createContext?: () => AudioContextLike | null;
  toMediaStream: (streamOrTrack: unknown) => unknown;
}

/** En iOS/iPadOS Safari ignora `audio.volume` en la salida real aunque JS devuelva el valor escrito. */
export function isIosDevice(nav?: NavigatorLike | null): boolean {
  if (!nav) return false;
  const ua = nav.userAgent ?? "";
  if (/iP(hone|ad|od)/i.test(ua)) return true;
  return (/Macintosh/i.test(ua) || nav.platform === "MacIntel") && (nav.maxTouchPoints ?? 0) > 1;
}

/** Comprueba si `el.volume` acepta cambios en JS. */
export function volumeWorks(el: { volume: number }): boolean {
  try {
    el.volume = 0.5;
    const ok = Math.abs(el.volume - 0.5) < 0.01;
    el.volume = 1;
    return ok;
  } catch {
    return false;
  }
}

/** El volumen propio necesita `GainNode` en iOS/iPadOS o donde `audio.volume` no cambia. */
export function needsGainNode(el: { volume: number }, nav?: NavigatorLike | null): boolean {
  return isIosDevice(nav) || !volumeWorks(el);
}

/** Sincroniza el `<input type="range">` desde el estado salvo si tiene foco o se arrastra. */
export function shouldSyncRange(activeElement: unknown, range: unknown, dragging: boolean): boolean {
  return !dragging && activeElement !== range;
}

/** Control sin DOM del `<audio>` y del `GainNode` del audio compartido. */
export class SharedAudioOutput {
  private readonly fixedVolume: boolean;
  private ctx: AudioContextLike | null = null;
  private gain: GainNodeLike | null = null;
  private source: MediaSourceLike | null = null;
  private level = 0;
  private stalled = false;

  constructor(private readonly deps: SharedAudioOutDeps) {
    this.fixedVolume = needsGainNode(deps.el, deps.navigator);
    this.apply();
  }

  /** En el gesto: arranca el `<audio>` y, si hace falta, Web Audio. */
  unlock(): void {
    this.deps.el.play().catch(() => undefined);
    this.ensureContext();
    this.resumeIfNeeded();
    this.apply();
  }

  /** Suena [stream] (en `GainNode` silencia el `<audio>` antes de asignar `srcObject`). */
  attach(stream: unknown): void {
    const media = this.deps.toMediaStream(stream);
    this.ensureContext();
    if (this.ctx && this.gain) {
      this.deps.el.muted = true;
      this.deps.el.volume = 0;
    }
    if (this.deps.el.srcObject !== media) this.deps.el.srcObject = media;
    if (this.ctx && this.gain) {
      this.resumeIfNeeded();
      this.source?.disconnect();
      this.source = this.ctx.createMediaStreamSource(media);
      this.source.connect(this.gain);
    }
    this.apply();
    this.deps.el.play().catch(() => {
      this.stalled = true;
    });
  }

  /** El volumen que debe sonar (0..1); reanuda `AudioContext` si iOS lo suspendió. */
  setLevel(level: number): void {
    this.level = level;
    this.resumeIfNeeded();
    this.apply();
  }

  /** Un toque en la sala: vuelve a intentar lo que no suena. */
  retry(): void {
    this.resumeIfNeeded();
    if (!this.stalled) return;
    this.stalled = false;
    this.deps.el.play().catch(() => {
      this.stalled = true;
    });
  }

  /** Deja de sonar. */
  clear(): void {
    this.source?.disconnect();
    this.source = null;
    this.deps.el.srcObject = null;
    this.stalled = false;
    this.level = 0;
    this.apply();
  }

  private ensureContext(): void {
    if (!this.fixedVolume || this.ctx) return;
    this.ctx = this.deps.createContext?.() ?? null;
    if (!this.ctx) return;
    this.gain = this.ctx.createGain();
    this.gain.connect(this.ctx.destination);
  }

  private resumeIfNeeded(): void {
    if (this.ctx && this.ctx.state !== "running") this.ctx.resume().catch(() => undefined);
  }

  private apply(): void {
    const level = Math.min(1, Math.max(0, this.level));
    if (this.gain) {
      this.deps.el.muted = true;
      this.deps.el.volume = 0;
      this.gain.gain.value = level;
    } else {
      this.deps.el.muted = level <= 0;
      this.deps.el.volume = level;
    }
  }
}

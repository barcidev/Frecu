/**
 * El audio compartido en quien lo oye, como `ShareAudioRepositoryImpl` de
 * la app: quién comparte (`share_audio`), el enlace aparte de solo
 * recepción (`share_offer` respondido con `share_answer` y `share_ice`),
 * el Opus de música, el volumen propio, la atenuación mientras alguien
 * habla y la entrada suave. El invitado web no comparte (fuera de la épica).
 *
 * Sin DOM: recibe la fábrica de conexiones, los servidores ICE y el reloj.
 */

import { tuneOpusWith, type IceCandidateInit, type IceServer, type PeerLike } from "./mesh";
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
    const iceServers = await this.opts.iceServers;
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
      receiver.pendingIce.push(candidate);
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

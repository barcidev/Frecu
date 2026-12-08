/**
 * Malla WebRTC del invitado web: un `RTCPeerConnection` por persona, como
 * `PeerConnectionDataSource` de la app. Quien llega ofrece; cada persona
 * tiene su cola, así los mensajes se procesan en orden y los candidatos ICE
 * tempranos esperan a la descripción remota. Opus a 48 kbps con `tuneOpus`.
 *
 * Sin DOM: recibe la fábrica de conexiones, el micrófono y el reloj.
 */

import type { IceServer } from "./ice";
import { tuneOpus } from "./opus";
import type { IceMessage, SdpMessage } from "./protocol";
import { systemClock, type Clock } from "./session";

export {
  CLOUDFLARE_STUN,
  fetchIceServers,
  LazyIceServers,
  relayAllowed,
  relayRequested,
  TURN_REFRESH_MS,
  TURN_RETRY_MS,
  TURN_TIMEOUT_MS,
  withRelay,
} from "./ice";
export type { IceServer } from "./ice";
export { tuneOpus, tuneOpusWith } from "./opus";

/** Un enlace que no conecta en este tiempo queda desconectado. */
export const LINK_TIMEOUT_MS = 15_000;
/** Máximo de candidatos ICE o mensajes tempranos retenidos por par antes de la descripción remota. */
export const MAX_PENDING_ICE = 128;

/** Cola de señalización temprana acotada a [maxPerPeer] mensajes por par remitente. */
export class BoundedSignalQueue {
  private readonly perPeer = new Map<string, (SdpMessage | IceMessage)[]>();

  constructor(private readonly maxPerPeer: number = MAX_PENDING_ICE) {}

  push(message: SdpMessage | IceMessage): boolean {
    const list = this.perPeer.get(message.from);
    if (list) {
      if (list.length >= this.maxPerPeer) return false;
      list.push(message);
      return true;
    }
    this.perPeer.set(message.from, [message]);
    return true;
  }

  delete(peerId: string): void {
    this.perPeer.delete(peerId);
  }

  drain(): (SdpMessage | IceMessage)[] {
    const out: (SdpMessage | IceMessage)[] = [];
    for (const list of this.perPeer.values()) out.push(...list);
    this.perPeer.clear();
    return out;
  }

  clear(): void {
    this.perPeer.clear();
  }
}

export interface SessionDescription {
  type: "offer" | "answer";
  sdp: string;
}

interface Description {
  type: string;
  sdp?: string;
}

export interface IceCandidateInit {
  candidate: string;
  sdpMid: string | null;
  sdpMLineIndex: number | null;
}

export interface TrackLike {
  kind?: string;
  enabled: boolean;
  stop(): void;
}

export interface StreamLike {
  getTracks(): TrackLike[];
}

/** Lo que la malla usa de un `RTCPeerConnection`. */
export interface PeerLike {
  addTrack(track: TrackLike, stream: StreamLike): unknown;
  addTransceiver(kind: "audio", init: { direction: "recvonly" }): unknown;
  createOffer(): Promise<Description>;
  createAnswer(): Promise<Description>;
  setLocalDescription(d: SessionDescription): Promise<void>;
  setRemoteDescription(d: SessionDescription): Promise<void>;
  addIceCandidate(c: IceCandidateInit): Promise<void>;
  close(): void;
  readonly iceConnectionState: string;
  onicecandidate: ((e: { candidate: Partial<IceCandidateInit> | null }) => void) | null;
  ontrack: ((e: { streams: readonly unknown[] }) => void) | null;
  oniceconnectionstatechange: (() => void) | null;
}

/** Estado del enlace con una persona, como `PeerConnectionState` de la app. */
export type LinkState = "connecting" | "connected" | "reconnecting" | "disconnected";

export interface MeshOptions {
  localId: string;
  iceServers: IceServer[];
  /** El micrófono inicial (`setStream` lo cambia); sin él, la malla escucha. */
  localStream: StreamLike | null;
  createPeer(config: { iceServers: IceServer[] }, peerId: string): PeerLike;
  send(message: SdpMessage | IceMessage): void;
  onTrack(peerId: string, stream: unknown): void;
  onLink(peerId: string, link: LinkState): void;
  clock?: Clock;
}

interface Link {
  pc: PeerLike;
  hasRemote: boolean;
  timer: unknown;
  /** Rehacerlo en cuanto llegue la `answer` de su `offer` (micrófono nuevo). */
  renew: boolean;
}

export class Mesh {
  private readonly clock: Clock;
  private readonly links = new Map<string, Link>();
  private readonly queues = new Map<string, Promise<void>>();
  private readonly pendingIce = new Map<string, IceCandidateInit[]>();
  private iceServers: IceServer[];
  private closed = false;
  private stream: StreamLike | null;

  constructor(private readonly opts: MeshOptions) {
    this.clock = opts.clock ?? systemClock;
    this.iceServers = opts.iceServers;
    this.stream = opts.localStream;
  }

  /** Ofrece a [peerId] (quien ya estaba en la frecu). */
  connectTo(peerId: string): Promise<void> {
    return this.enqueue(peerId, () => this.offer(peerId));
  }

  /** El micrófono de los enlaces que se creen desde ahora (al concederlo o recuperarlo). */
  setStream(stream: StreamLike | null): void {
    this.stream = stream;
  }

  /** Los servidores ICE para los enlaces que se creen o rehagan desde ahora (al renovar TURN). */
  setIceServers(servers: IceServer[]): void {
    this.iceServers = servers;
  }

  /**
   * Rehace el enlace con [peerId] para que lleve el micrófono actual: la app
   * no renegocia un enlace, cierra el viejo y responde la `offer` con uno
   * nuevo. Si su `offer` aún espera la `answer`, lo rehace al llegarle.
   */
  renew(peerId: string): Promise<void> {
    return this.enqueue(peerId, async () => {
      const link = this.links.get(peerId);
      if (!link) return;
      if (link.hasRemote) await this.rebuild(peerId);
      else link.renew = true;
    });
  }

  /** Rehace el enlace con [peerId] aunque no haya terminado (uno caído o inexistente). */
  redo(peerId: string): Promise<void> {
    return this.enqueue(peerId, () => this.rebuild(peerId));
  }

  /** Atiende una `offer`, `answer` o `ice` de otra persona. */
  handle(message: SdpMessage | IceMessage): Promise<void> {
    const peerId = message.from;
    return this.enqueue(peerId, async () => {
      if (message.type === "ice") await this.addIce(peerId, candidateOf(message));
      else if (message.type === "offer") await this.answer(peerId, message.sdp);
      else await this.applyAnswer(peerId, message.sdp);
    });
  }

  /** Cierra solo el enlace con [peerId]. */
  close(peerId: string): void {
    const link = this.links.get(peerId);
    this.links.delete(peerId);
    this.pendingIce.delete(peerId);
    if (!link) return;
    this.clock.clearTimeout(link.timer);
    try {
      link.pc.close();
    } catch {
      // Ya cerrado.
    }
  }

  /** Cierra todos los enlaces; la malla ya no atiende nada más. */
  closeAll(): void {
    this.closed = true;
    for (const id of [...this.links.keys()]) this.close(id);
  }

  private async answer(peerId: string, sdp: string): Promise<void> {
    // Una offer sobre un enlace ya negociado: se cierra el viejo y se responde con uno nuevo.
    if (this.links.get(peerId)?.hasRemote) this.close(peerId);
    const link = this.linkFor(peerId);
    await link.pc.setRemoteDescription({ type: "offer", sdp });
    if (!this.isCurrent(peerId, link)) return;
    await this.remoteSet(peerId, link);
    const answer = tuned(await link.pc.createAnswer(), "answer");
    if (!this.isCurrent(peerId, link)) return;
    await link.pc.setLocalDescription(answer);
    if (!this.isCurrent(peerId, link)) return;
    this.opts.send({ type: "answer", from: this.opts.localId, to: peerId, sdp: answer.sdp });
  }

  private async applyAnswer(peerId: string, sdp: string): Promise<void> {
    const link = this.links.get(peerId);
    if (!link) return;
    await link.pc.setRemoteDescription({ type: "answer", sdp });
    if (!this.isCurrent(peerId, link)) return;
    await this.remoteSet(peerId, link);
    if (link.renew && this.isCurrent(peerId, link)) await this.rebuild(peerId);
  }

  private async offer(peerId: string): Promise<void> {
    const link = this.linkFor(peerId, true);
    const offer = tuned(await link.pc.createOffer(), "offer");
    if (!this.isCurrent(peerId, link)) return;
    await link.pc.setLocalDescription(offer);
    if (!this.isCurrent(peerId, link)) return;
    this.opts.send({ type: "offer", from: this.opts.localId, to: peerId, sdp: offer.sdp });
  }

  /** Cierra el enlace con [peerId] y vuelve a ofrecer con uno nuevo. */
  private async rebuild(peerId: string): Promise<void> {
    this.close(peerId);
    await this.offer(peerId);
  }

  private async addIce(peerId: string, candidate: IceCandidateInit): Promise<void> {
    const link = this.links.get(peerId);
    if (link?.hasRemote) {
      await link.pc.addIceCandidate(candidate);
      return;
    }
    const queue = this.pendingIce.get(peerId);
    if (queue) {
      if (queue.length >= MAX_PENDING_ICE) return;
      queue.push(candidate);
    } else {
      this.pendingIce.set(peerId, [candidate]);
    }
  }

  /** La descripción remota ya está: se aplican los candidatos que esperaban. */
  private async remoteSet(peerId: string, link: Link): Promise<void> {
    link.hasRemote = true;
    const pending = this.pendingIce.get(peerId) ?? [];
    this.pendingIce.delete(peerId);
    for (const candidate of pending) {
      try {
        await link.pc.addIceCandidate(candidate);
      } catch {
        // Un candidato viejo o inválido no rompe el enlace.
      }
    }
  }

  /** Encola [task] tras lo pendiente de [peerId]; lo que falle no frena la cola. */
  private enqueue(peerId: string, task: () => Promise<void>): Promise<void> {
    const previous = this.queues.get(peerId) ?? Promise.resolve();
    const next = previous.then(async () => {
      if (this.closed) return;
      try {
        await task();
      } catch {
        // Una negociación fallida deja el enlace como está (la app la registra y sigue).
      }
    });
    this.queues.set(peerId, next);
    return next;
  }

  private isCurrent(peerId: string, link: Link): boolean {
    return !this.closed && this.links.get(peerId) === link;
  }

  /** El enlace con [peerId]; uno nuevo lleva el micrófono o, si [offering] y no hay, un `recvonly`. */
  private linkFor(peerId: string, offering = false): Link {
    const existing = this.links.get(peerId);
    if (existing) return existing;
    const pc = this.opts.createPeer({ iceServers: this.iceServers }, peerId);
    const link: Link = { pc, hasRemote: false, timer: null, renew: false };
    this.links.set(peerId, link);
    this.wire(peerId, link);
    this.addMedia(pc, offering);
    this.opts.onLink(peerId, "connecting");
    link.timer = this.clock.setTimeout(() => {
      if (this.isCurrent(peerId, link) && linkOf(pc.iceConnectionState) !== "connected") {
        this.opts.onLink(peerId, "disconnected");
      }
    }, LINK_TIMEOUT_MS);
    return link;
  }

  private wire(peerId: string, link: Link): void {
    const { pc } = link;
    pc.onicecandidate = (e) => {
      const c = e.candidate;
      if (!c?.candidate || !this.isCurrent(peerId, link)) return;
      this.opts.send({
        type: "ice",
        from: this.opts.localId,
        to: peerId,
        candidate: c.candidate,
        sdpMid: c.sdpMid ?? null,
        sdpMLineIndex: c.sdpMLineIndex ?? null,
      });
    };
    pc.ontrack = (e) => {
      if (this.isCurrent(peerId, link) && e.streams[0]) this.opts.onTrack(peerId, e.streams[0]);
    };
    pc.oniceconnectionstatechange = () => {
      const state = linkOf(pc.iceConnectionState);
      if (state && this.isCurrent(peerId, link)) this.opts.onLink(peerId, state);
    };
  }

  private addMedia(pc: PeerLike, offering: boolean): void {
    const stream = this.stream;
    const tracks = stream?.getTracks() ?? [];
    if (stream && tracks.length > 0) {
      for (const track of tracks) pc.addTrack(track, stream);
    } else if (offering) {
      // Sin micrófono la malla igual escucha: sin sección de medios la offer no arrancaría ICE.
      // Al responder no hace falta: el transceptor de la offer remota ya recibe.
      pc.addTransceiver("audio", { direction: "recvonly" });
    }
  }
}

const LINKS: Record<string, LinkState> = {
  new: "connecting",
  checking: "connecting",
  connected: "connected",
  completed: "connected",
  disconnected: "reconnecting",
  failed: "disconnected",
  closed: "disconnected",
};

function linkOf(iceState: string): LinkState | undefined {
  return LINKS[iceState];
}

function candidateOf(m: IceMessage): IceCandidateInit {
  return { candidate: m.candidate, sdpMid: m.sdpMid ?? null, sdpMLineIndex: m.sdpMLineIndex ?? null };
}

function tuned(d: Description, type: SessionDescription["type"]): SessionDescription {
  return { type, sdp: tuneOpus(d.sdp ?? "") };
}

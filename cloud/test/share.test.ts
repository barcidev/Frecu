import { describe, expect, it } from "vitest";
import type { IceServer, PeerLike, SessionDescription, TrackLike } from "../guest/mesh";
import type { Participant, ShareIceMessage, ShareSdpMessage } from "../guest/protocol";
import { GuestSession, type Clock, type GuestSocket, type SocketEvents } from "../guest/session";
import {
  SHARED_AUDIO_DUCK,
  SHARED_AUDIO_FADE_MS,
  SharedAudio,
  fadeIn,
  sharedAudioVolume,
  tuneOpusMusic,
  visibleShare,
  type ShareView,
} from "../guest/share";

const OFFER_SDP = [
  "v=0",
  "m=audio 9 UDP/TLS/RTP/SAVPF 111",
  "a=rtpmap:111 opus/48000/2",
  "a=fmtp:111 minptime=10;stereo=1;sprop-stereo=1;maxaveragebitrate=96000",
  "a=sendonly",
  "",
].join("\r\n");

const ANSWER_SDP = ["v=0", "m=audio 9 UDP/TLS/RTP/SAVPF 111", "a=rtpmap:111 opus/48000/2", "a=fmtp:111 minptime=10;useinbandfec=1", "a=recvonly", ""].join(
  "\r\n",
);

/** `RTCPeerConnection` falso: registra lo que se le pide. */
class FakePeer implements PeerLike {
  calls: string[] = [];
  local?: SessionDescription;
  remote?: SessionDescription;
  candidates: unknown[] = [];
  tracks: TrackLike[] = [];
  transceivers: unknown[] = [];
  closed = false;
  iceConnectionState = "new";
  onicecandidate: PeerLike["onicecandidate"] = null;
  ontrack: PeerLike["ontrack"] = null;
  oniceconnectionstatechange: PeerLike["oniceconnectionstatechange"] = null;
  constructor(readonly config: { iceServers: IceServer[] }) {}
  addTrack(track: TrackLike): void {
    this.tracks.push(track);
  }
  addTransceiver(kind: string, init: { direction: string }): void {
    this.transceivers.push({ kind, ...init });
  }
  async createOffer(): Promise<SessionDescription> {
    throw new Error("quien oye no ofrece");
  }
  async createAnswer(): Promise<SessionDescription> {
    this.calls.push("createAnswer");
    return { type: "answer", sdp: ANSWER_SDP };
  }
  async setLocalDescription(d: SessionDescription): Promise<void> {
    this.calls.push(`local:${d.type}`);
    this.local = d;
  }
  async setRemoteDescription(d: SessionDescription): Promise<void> {
    this.calls.push(`remote:${d.type}`);
    this.remote = d;
  }
  async addIceCandidate(c: unknown): Promise<void> {
    this.calls.push("ice");
    this.candidates.push(c);
  }
  close(): void {
    this.closed = true;
  }
}

/** Reloj manual: los temporizadores corren solo con `advance`. */
class FakeClock implements Clock {
  t = 0;
  private seq = 0;
  private timers = new Map<number, { at: number; fn: () => void; every?: number }>();
  now = () => this.t;
  setTimeout = (fn: () => void, ms: number) => this.add(fn, ms);
  setInterval = (fn: () => void, ms: number) => this.add(fn, ms, ms);
  clearTimeout = (h: unknown) => void this.timers.delete(h as number);
  clearInterval = (h: unknown) => void this.timers.delete(h as number);
  private add(fn: () => void, ms: number, every?: number): number {
    const id = ++this.seq;
    this.timers.set(id, { at: this.t + ms, fn, every });
    return id;
  }
  advance(ms: number): void {
    const end = this.t + ms;
    for (;;) {
      let next: [number, { at: number; fn: () => void; every?: number }] | undefined;
      for (const e of this.timers) if (e[1].at <= end && (!next || e[1].at < next[1].at)) next = e;
      if (!next) break;
      const [id, timer] = next;
      this.t = timer.at;
      if (timer.every) timer.at += timer.every;
      else this.timers.delete(id);
      timer.fn();
    }
    this.t = end;
  }
}

const SERVERS: IceServer[] = [{ urls: "turn:turn.cloudflare.com:3478", username: "u", credential: "c" }];

function listener() {
  const clock = new FakeClock();
  const peers: FakePeer[] = [];
  const sent: (ShareSdpMessage | ShareIceMessage)[] = [];
  const streams: unknown[] = [];
  const levels: number[] = [];
  const share = new SharedAudio({
    localId: "peer_3",
    iceServers: Promise.resolve(SERVERS),
    createPeer: (config) => {
      const pc = new FakePeer(config);
      peers.push(pc);
      return pc;
    },
    send: (m) => sent.push(m),
    onStream: (s) => streams.push(s),
    onLevel: (l) => levels.push(l),
    onChange: () => undefined,
    clock,
  });
  const level = () => levels[levels.length - 1];
  return { share, clock, peers, sent, streams, levels, level };
}

/* ---------- Opus de música y volumen ---------- */

describe("AC4: Opus de música en la respuesta", () => {
  it("AC4: fija stereo, sprop-stereo, 96 kbps, 48 kHz y FEC, conserva lo demás y es idempotente", () => {
    const tuned = tuneOpusMusic(ANSWER_SDP);
    expect(tuned).toContain(
      "a=fmtp:111 minptime=10;useinbandfec=1;stereo=1;sprop-stereo=1;maxaveragebitrate=96000;maxplaybackrate=48000",
    );
    expect(tuned).toContain("\r\n");
    expect(tuneOpusMusic(tuned)).toBe(tuned);
  });
});

describe("AC5: volumen del audio compartido", () => {
  it("AC5: el elegido; 0 en silencio; al 25 % mientras alguien habla", () => {
    expect(sharedAudioVolume(0.8, { muted: false, someoneSpeaking: false })).toBe(0.8);
    expect(sharedAudioVolume(0.8, { muted: true, someoneSpeaking: false })).toBe(0);
    expect(sharedAudioVolume(0.8, { muted: false, someoneSpeaking: true })).toBeCloseTo(0.8 * SHARED_AUDIO_DUCK);
    expect(sharedAudioVolume(2, { muted: false, someoneSpeaking: false })).toBe(1);
    expect(SHARED_AUDIO_DUCK).toBe(0.25);
  });

  it("AC4: la entrada suave va de 0 a 1 en 1 s", () => {
    expect(SHARED_AUDIO_FADE_MS).toBe(1_000);
    expect(fadeIn(0)).toBe(0);
    expect(fadeIn(500)).toBe(0.5);
    expect(fadeIn(2_000)).toBe(1);
  });
});

/* ---------- Oír el audio compartido ---------- */

describe("AC4: oír a quien comparte", () => {
  it("AC4: share_audio activo marca a quien comparte", () => {
    const { share } = listener();
    expect(share.state).toBeNull();
    share.handle({ type: "share_audio", peerId: "peer_1", active: true });
    expect(share.state).toMatchObject({ sharerId: "peer_1", volume: 1, muted: false, ducked: false });
  });

  it("AC4: responde share_answer solo de recepción con el Opus de música, en un enlace aparte", async () => {
    const { share, peers, sent } = listener();
    share.handle({ type: "share_audio", peerId: "peer_1", active: true });
    await share.handle({ type: "share_offer", from: "peer_1", to: "peer_3", sdp: OFFER_SDP });
    expect(peers).toHaveLength(1);
    const pc = peers[0];
    expect(pc.config.iceServers).toEqual(SERVERS);
    expect(pc.tracks).toEqual([]);
    expect(pc.transceivers).toEqual([]);
    expect(pc.calls).toEqual(["remote:offer", "createAnswer", "local:answer"]);
    expect(pc.local?.sdp).toBe(tuneOpusMusic(ANSWER_SDP));
    expect(sent).toEqual([{ type: "share_answer", from: "peer_3", to: "peer_1", sdp: tuneOpusMusic(ANSWER_SDP) }]);
  });

  it("AC4: una oferta sin share_audio previo también marca a quien comparte", async () => {
    const { share, sent } = listener();
    await share.handle({ type: "share_offer", from: "peer_1", to: "peer_3", sdp: OFFER_SDP });
    expect(share.state?.sharerId).toBe("peer_1");
    expect(sent).toHaveLength(1);
  });

  it("AC4: los candidatos tempranos esperan a la descripción remota y los propios salen en share_ice", async () => {
    const { share, peers, sent } = listener();
    share.handle({ type: "share_audio", peerId: "peer_1", active: true });
    const offered = share.handle({ type: "share_offer", from: "peer_1", to: "peer_3", sdp: OFFER_SDP });
    await share.handle({ type: "share_ice", from: "peer_1", to: "peer_3", candidate: "candidate:early", sdpMid: "0", sdpMLineIndex: 0 });
    await offered;
    const pc = peers[0];
    expect(pc.candidates).toEqual([{ candidate: "candidate:early", sdpMid: "0", sdpMLineIndex: 0 }]);
    await share.handle({ type: "share_ice", from: "peer_1", to: "peer_3", candidate: "candidate:late" });
    expect(pc.candidates).toHaveLength(2);

    pc.onicecandidate?.({ candidate: { candidate: "candidate:mine", sdpMid: "0", sdpMLineIndex: 0 } });
    pc.onicecandidate?.({ candidate: null });
    expect(sent.filter((m) => m.type === "share_ice")).toEqual([
      { type: "share_ice", from: "peer_3", to: "peer_1", candidate: "candidate:mine", sdpMid: "0", sdpMLineIndex: 0 },
    ]);
  });

  it("AC4: la pista que llega suena aparte y entra suave en 1 s", async () => {
    const { share, peers, streams, clock, level } = listener();
    await share.handle({ type: "share_offer", from: "peer_1", to: "peer_3", sdp: OFFER_SDP });
    const stream = { id: "musica" };
    peers[0].ontrack?.({ streams: [stream] });
    expect(streams).toEqual([stream]);
    expect(level()).toBe(0);
    clock.advance(500);
    expect(level()).toBeCloseTo(0.5, 1);
    clock.advance(600);
    expect(level()).toBe(1);
  });

  it("AC4: se ignora la oferta de otra persona mientras alguien comparte, la propia y la dirigida a otro", async () => {
    const { share, peers } = listener();
    share.handle({ type: "share_audio", peerId: "peer_1", active: true });
    await share.handle({ type: "share_offer", from: "peer_2", to: "peer_3", sdp: OFFER_SDP });
    await share.handle({ type: "share_offer", from: "peer_1", to: "peer_4", sdp: OFFER_SDP });
    share.handle({ type: "share_audio", peerId: "peer_3", active: true });
    expect(peers).toEqual([]);
    expect(share.state?.sharerId).toBe("peer_1");
  });
});

describe("AC5: volumen propio, atenuación y fin", () => {
  async function playing() {
    const ctx = listener();
    await ctx.share.handle({ type: "share_offer", from: "peer_1", to: "peer_3", sdp: OFFER_SDP });
    ctx.clock.advance(SHARED_AUDIO_FADE_MS);
    return ctx;
  }

  it("AC5: el volumen y el silencio cambian solo el audio compartido, sin enviar nada", async () => {
    const { share, level, sent } = await playing();
    share.setVolume(0.4);
    expect(level()).toBeCloseTo(0.4);
    share.setMuted(true);
    expect(level()).toBe(0);
    expect(share.state).toMatchObject({ volume: 0.4, muted: true });
    share.setMuted(false);
    expect(level()).toBeCloseTo(0.4);
    expect(sent.map((m) => m.type)).toEqual(["share_answer"]);
  });

  it("AC5: mientras alguien habla baja al 25 %", async () => {
    const { share, level } = await playing();
    share.setSpeaking(true);
    expect(level()).toBeCloseTo(SHARED_AUDIO_DUCK);
    expect(share.state?.ducked).toBe(true);
    share.setSpeaking(false);
    expect(level()).toBe(1);
  });

  it("AC5: share_audio inactivo cierra el enlace, quita la franja y deja de sonar", async () => {
    const { share, peers, streams } = await playing();
    share.handle({ type: "share_audio", peerId: "peer_2", active: false });
    expect(share.state).not.toBeNull();
    share.handle({ type: "share_audio", peerId: "peer_1", active: false });
    expect(peers[0].closed).toBe(true);
    expect(share.state).toBeNull();
    expect(streams[streams.length - 1]).toBeNull();
  });

  it("AC5: si sale quien comparte, o termina la sala, también", async () => {
    const left = await playing();
    left.share.peerLeft("peer_2");
    expect(left.share.state).not.toBeNull();
    left.share.peerLeft("peer_1");
    expect(left.peers[0].closed).toBe(true);
    expect(left.share.state).toBeNull();

    const ended = await playing();
    ended.share.close();
    expect(ended.peers[0].closed).toBe(true);
    expect(ended.share.state).toBeNull();
    await ended.share.handle({ type: "share_offer", from: "peer_1", to: "peer_3", sdp: OFFER_SDP });
    expect(ended.peers).toHaveLength(1);
  });

  it("AC5: otra persona que empieza a compartir reemplaza el enlace anterior", async () => {
    const { share, peers } = await playing();
    share.handle({ type: "share_audio", peerId: "peer_2", active: true });
    expect(peers[0].closed).toBe(true);
    expect(share.state?.sharerId).toBe("peer_2");
    await share.handle({ type: "share_offer", from: "peer_2", to: "peer_3", sdp: OFFER_SDP });
    expect(peers).toHaveLength(2);
  });
});

describe("P281: ocultar y limpiar audio compartido al caer el anfitrión", () => {
  class FakeSocket implements GuestSocket {
    closed = false;
    constructor(private readonly on: SocketEvents) {}
    send(): void {}
    close(): void {
      this.closed = true;
    }
    open(): void {
      this.on.open();
    }
    receive(msg: unknown): void {
      this.on.message(JSON.stringify(msg));
    }
  }

  it("clear() detiene la reproducción y limpia el estado sin cerrar SharedAudio", async () => {
    const { share, peers, streams } = listener();
    share.setVolume(0.5);
    await share.handle({ type: "share_offer", from: "peer_1", to: "peer_3", sdp: OFFER_SDP });
    peers[0].ontrack?.({ streams: [{ id: "musica" }] });
    expect(share.state?.sharerId).toBe("peer_1");

    share.clear();
    expect(peers[0].closed).toBe(true);
    expect(share.state).toBeNull();
    expect(streams[streams.length - 1]).toBeNull();

    // Llamar clear() de nuevo sin audio compartido es inocuo.
    const countBefore = streams.length;
    share.clear();
    expect(streams).toHaveLength(countBefore);

    // Tras reconectar, el sucesor (o anfitrión) puede volver a compartir y conserva el volumen.
    await share.handle({ type: "share_offer", from: "peer_2", to: "peer_3", sdp: OFFER_SDP });
    expect(peers).toHaveLength(2);
    expect(share.state).toMatchObject({ sharerId: "peer_2", volume: 0.5 });
  });

  it("al recibir host_lost, la sesión entra en reconnecting y se limpia hasta volver a compartir", async () => {
    const clock = new FakeClock();
    const sockets: FakeSocket[] = [];
    const session = new GuestSession({
      url: "wss://frecu.example/rooms/0123456789abcdef0123456789abcdef/guest",
      name: "Sofi",
      code: "7788",
      clock,
      openSocket: (_url, on) => {
        const s = new FakeSocket(on);
        sockets.push(s);
        return s;
      },
    });
    const { share, peers, streams } = listener();
    session.subscribe((e) => {
      if (session.state.reconnecting) share.clear();
      if (e.type === "relay" && e.message.type !== "quick_message" && e.message.type !== "share_answer" && !session.state.reconnecting) {
        void share.handle(e.message);
      }
    });

    session.start();
    sockets[0].open();
    sockets[0].receive({
      type: "welcome",
      peerId: "peer_3",
      roomName: "Ruta",
      participants: [
        { id: "peer_1", displayName: "Andrés", isHost: true },
        { id: "peer_2", displayName: "Ana", remote: true },
        { id: "peer_3", displayName: "Sofi", remote: true, web: true },
      ],
    });
    sockets[0].receive({
      type: "room_state",
      state: {
        term: 1,
        handover: true,
        name: "Ruta",
        accessCode: "7788",
        reach: "internet",
        internetId: "0123456789abcdef0123456789abcdef",
        hostSecret: "s",
        members: [
          { id: "peer_1", displayName: "Andrés", joinedAt: "2026-11-11T10:00:00.000Z" },
          { id: "peer_2", displayName: "Ana", joinedAt: "2026-11-11T10:01:00.000Z" },
        ],
      },
    });
    await share.handle({ type: "share_offer", from: "peer_1", to: "peer_3", sdp: OFFER_SDP });
    peers[0].ontrack?.({ streams: [{ id: "musica" }] });
    expect(share.state?.sharerId).toBe("peer_1");

    sockets[0].receive({ t: "host_lost" });
    expect(session.state.reconnecting).toBe(true);
    expect(peers[0].closed).toBe(true);
    expect(share.state).toBeNull();
    expect(streams[streams.length - 1]).toBeNull();
  });

  it("visibleShare oculta la franja y la marca de quien comparte mientras reconnecting es true", () => {
    const host: Participant = { id: "peer_1", displayName: "Andrés", isHost: true, isSpeaking: false, isMuted: false, remote: false, web: false };
    const guest: Participant = { id: "peer_2", displayName: "Ana", isHost: false, isSpeaking: false, isMuted: false, remote: true, web: false };
    const shareView: ShareView = { sharerId: "peer_1", volume: 1, muted: false, ducked: false };
    const base = {
      reconnecting: false,
      participants: [host, guest],
      share: shareView,
    };

    expect(visibleShare(base)).toEqual({ sharer: host, view: shareView });
    expect(visibleShare({ ...base, reconnecting: true })).toBeNull();
    expect(visibleShare({ ...base, share: null })).toBeNull();
    expect(visibleShare({ ...base, participants: [guest] })).toBeNull();
  });
});

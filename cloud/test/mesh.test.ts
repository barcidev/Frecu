import { describe, expect, it } from "vitest";
import {
  CLOUDFLARE_STUN,
  Mesh,
  fetchIceServers,
  tuneOpus,
  type IceServer,
  type LinkState,
  type PeerLike,
  type SessionDescription,
  type StreamLike,
  type TrackLike,
} from "../guest/mesh";
import type { IceMessage, SdpMessage } from "../guest/protocol";
import type { Clock } from "../guest/session";

const OFFER_SDP = [
  "v=0",
  "m=audio 9 UDP/TLS/RTP/SAVPF 111 0",
  "a=rtpmap:111 opus/48000/2",
  "a=fmtp:111 minptime=10;useinbandfec=0",
  "a=rtpmap:0 PCMU/8000",
  "",
].join("\r\n");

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
    this.calls.push("createOffer");
    return { type: "offer", sdp: OFFER_SDP };
  }
  async createAnswer(): Promise<SessionDescription> {
    this.calls.push("createAnswer");
    return { type: "answer", sdp: OFFER_SDP };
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
  ice(state: string): void {
    this.iceConnectionState = state;
    this.oniceconnectionstatechange?.();
  }
}

class FakeClock implements Clock {
  t = 0;
  private timers = new Map<number, { at: number; fn: () => void }>();
  private seq = 0;
  now = () => this.t;
  setTimeout = (fn: () => void, ms: number) => {
    this.timers.set(++this.seq, { at: this.t + ms, fn });
    return this.seq;
  };
  clearTimeout = (h: unknown) => void this.timers.delete(h as number);
  setInterval = () => 0;
  clearInterval = () => undefined;
  advance(ms: number): void {
    this.t += ms;
    for (const [id, timer] of [...this.timers]) {
      if (timer.at <= this.t) {
        this.timers.delete(id);
        timer.fn();
      }
    }
  }
}

const mic: TrackLike = { kind: "audio", enabled: false, stop: () => undefined };
const micStream: StreamLike = { getTracks: () => [mic] };

function setup(o: { stream?: StreamLike | null } = {}) {
  const peers = new Map<string, FakePeer[]>();
  const sent: (SdpMessage | IceMessage)[] = [];
  const tracks: [string, unknown][] = [];
  const links: [string, LinkState][] = [];
  const clock = new FakeClock();
  const mesh = new Mesh({
    localId: "peer_3",
    iceServers: [{ urls: [CLOUDFLARE_STUN] }],
    localStream: o.stream === undefined ? micStream : o.stream,
    createPeer: (config, id) => {
      const pc = new FakePeer(config);
      peers.set(id, [...(peers.get(id) ?? []), pc]);
      return pc;
    },
    send: (m) => sent.push(m),
    onTrack: (id, stream) => tracks.push([id, stream]),
    onLink: (id, link) => links.push([id, link]),
    clock,
  });
  const pc = (id: string, i = 0) => peers.get(id)?.[i] as FakePeer;
  return { mesh, peers, pc, sent, tracks, links, clock };
}

const settle = () => new Promise((r) => setTimeout(r, 0));

describe("AC2: malla WebRTC del invitado web", () => {
  it("AC2: ofrece a quien ya estaba con su micrófono y Opus a 48 kbps", async () => {
    const { mesh, pc, sent } = setup();
    await mesh.connectTo("peer_1");
    const peer = pc("peer_1");
    expect(peer.config.iceServers).toEqual([{ urls: [CLOUDFLARE_STUN] }]);
    expect(peer.tracks).toEqual([mic]);
    expect(peer.transceivers).toEqual([]);
    expect(peer.calls).toEqual(["createOffer", "local:offer"]);
    expect(peer.local?.sdp).toContain(
      "a=fmtp:111 minptime=10;useinbandfec=1;maxaveragebitrate=48000;maxplaybackrate=48000;stereo=0",
    );
    expect(sent).toEqual([{ type: "offer", from: "peer_3", to: "peer_1", sdp: peer.local?.sdp }]);
  });

  it("AC2: sin micrófono ofrece con un transceptor de solo recepción", async () => {
    const { mesh, pc } = setup({ stream: null });
    await mesh.connectTo("peer_1");
    expect(pc("peer_1").tracks).toEqual([]);
    expect(pc("peer_1").transceivers).toEqual([{ kind: "audio", direction: "recvonly" }]);
  });

  it("AC2: aplica la answer y luego los candidatos", async () => {
    const { mesh, pc } = setup();
    await mesh.connectTo("peer_1");
    await mesh.handle({ type: "answer", from: "peer_1", to: "peer_3", sdp: "v=0 answer" });
    await mesh.handle({ type: "ice", from: "peer_1", to: "peer_3", candidate: "c1", sdpMid: "0", sdpMLineIndex: 0 });
    expect(pc("peer_1").remote).toEqual({ type: "answer", sdp: "v=0 answer" });
    expect(pc("peer_1").candidates).toEqual([{ candidate: "c1", sdpMid: "0", sdpMLineIndex: 0 }]);
  });

  it("AC2: los candidatos que llegan antes de la descripción remota se aplican después", async () => {
    const { mesh, pc } = setup();
    await mesh.connectTo("peer_1");
    await mesh.handle({ type: "ice", from: "peer_1", to: "peer_3", candidate: "c1" });
    expect(pc("peer_1").candidates).toEqual([]);
    await mesh.handle({ type: "answer", from: "peer_1", to: "peer_3", sdp: "v=0" });
    expect(pc("peer_1").calls.slice(-2)).toEqual(["remote:answer", "ice"]);
    expect(pc("peer_1").candidates).toEqual([{ candidate: "c1", sdpMid: null, sdpMLineIndex: null }]);
  });

  it("AC2: responde la offer de quien llega después con Opus a 48 kbps", async () => {
    const { mesh, pc, sent } = setup();
    await mesh.handle({ type: "offer", from: "peer_4", to: "peer_3", sdp: OFFER_SDP });
    const peer = pc("peer_4");
    expect(peer.calls).toEqual(["remote:offer", "createAnswer", "local:answer"]);
    expect(peer.tracks).toEqual([mic]);
    expect(sent).toEqual([{ type: "answer", from: "peer_3", to: "peer_4", sdp: peer.local?.sdp }]);
    expect(peer.local?.sdp).toContain("maxaveragebitrate=48000");
  });

  it("AC2: una offer sobre un enlace ya negociado cierra el viejo y responde con uno nuevo", async () => {
    const { mesh, pc } = setup();
    await mesh.handle({ type: "offer", from: "peer_4", to: "peer_3", sdp: OFFER_SDP });
    await mesh.handle({ type: "offer", from: "peer_4", to: "peer_3", sdp: OFFER_SDP });
    expect(pc("peer_4", 0).closed).toBe(true);
    expect(pc("peer_4", 1).calls).toEqual(["remote:offer", "createAnswer", "local:answer"]);
  });

  it("AC2: envía sus candidatos ICE y avisa de las pistas remotas", async () => {
    const { mesh, pc, sent, tracks } = setup();
    await mesh.connectTo("peer_1");
    sent.length = 0;
    const peer = pc("peer_1");
    peer.onicecandidate?.({ candidate: { candidate: "c9", sdpMid: "0", sdpMLineIndex: 0 } });
    peer.onicecandidate?.({ candidate: null });
    peer.onicecandidate?.({ candidate: { candidate: "", sdpMid: "0", sdpMLineIndex: 0 } });
    expect(sent).toEqual([
      { type: "ice", from: "peer_3", to: "peer_1", candidate: "c9", sdpMid: "0", sdpMLineIndex: 0 },
    ]);
    const stream = { id: "s" };
    peer.ontrack?.({ streams: [stream] });
    expect(tracks).toEqual([["peer_1", stream]]);
  });

  it("AC2: el estado ICE llega como estado del enlace", async () => {
    const { mesh, pc, links } = setup();
    await mesh.connectTo("peer_1");
    for (const s of ["checking", "connected", "disconnected", "completed", "failed"]) pc("peer_1").ice(s);
    expect(links).toEqual([
      ["peer_1", "connecting"],
      ["peer_1", "connecting"],
      ["peer_1", "connected"],
      ["peer_1", "reconnecting"],
      ["peer_1", "connected"],
      ["peer_1", "disconnected"],
    ]);
  });

  it("AC2: un enlace que no conecta en 15 s queda desconectado", async () => {
    const { mesh, pc, links, clock } = setup();
    await mesh.connectTo("peer_1");
    await mesh.connectTo("peer_2");
    pc("peer_2").ice("connected");
    clock.advance(14_999);
    expect(links.filter(([, l]) => l === "disconnected")).toEqual([]);
    clock.advance(1);
    expect(links.filter(([, l]) => l === "disconnected")).toEqual([["peer_1", "disconnected"]]);
  });

  it("AC2: close cierra el enlace de una persona y closeAll todos", async () => {
    const { mesh, pc, sent } = setup();
    await mesh.connectTo("peer_1");
    await mesh.connectTo("peer_2");
    mesh.close("peer_1");
    expect(pc("peer_1").closed).toBe(true);
    expect(pc("peer_2").closed).toBe(false);
    sent.length = 0;
    pc("peer_1").onicecandidate?.({ candidate: { candidate: "c", sdpMid: null, sdpMLineIndex: null } });
    expect(sent).toEqual([]);
    mesh.closeAll();
    expect(pc("peer_2").closed).toBe(true);
    await mesh.handle({ type: "offer", from: "peer_5", to: "peer_3", sdp: OFFER_SDP });
    await settle();
    expect(pc("peer_5")).toBeUndefined();
  });
});

describe("AC2: Opus como la app (tuneOpus)", () => {
  it("AC2: fusiona los parámetros de voz en el fmtp de Opus y respeta el salto de línea", () => {
    const out = tuneOpus(OFFER_SDP);
    expect(out.split("\r\n")).toContain(
      "a=fmtp:111 minptime=10;useinbandfec=1;maxaveragebitrate=48000;maxplaybackrate=48000;stereo=0",
    );
    expect(out).toContain("a=rtpmap:0 PCMU/8000");
    expect(tuneOpus(out)).toBe(out);
  });

  it("AC2: sin fmtp lo añade tras el rtpmap; sin Opus no toca nada", () => {
    const sdp = "v=0\nm=audio 9 RTP 109\na=rtpmap:109 OPUS/48000/2\na=sendrecv";
    expect(tuneOpus(sdp).split("\n")).toEqual([
      "v=0",
      "m=audio 9 RTP 109",
      "a=rtpmap:109 OPUS/48000/2",
      "a=fmtp:109 maxaveragebitrate=48000;maxplaybackrate=48000;useinbandfec=1;stereo=0",
      "a=sendrecv",
    ]);
    const plain = "v=0\na=rtpmap:0 PCMU/8000";
    expect(tuneOpus(plain)).toBe(plain);
  });
});

describe("AC1: servidores ICE de TURN", () => {
  const ok = (body: unknown) => async () => ({ ok: true, json: async () => body });

  it("AC1: pide POST /rooms/<id>/turn y usa sus iceServers", async () => {
    const servers = [{ urls: ["turn:turn.cloudflare.com:3478"], username: "u", credential: "c" }, { urls: CLOUDFLARE_STUN }];
    const seen: [string, string][] = [];
    const got = await fetchIceServers(async (url, init) => {
      seen.push([url, init.method]);
      return ok({ iceServers: servers })();
    }, "0123456789abcdef0123456789abcdef");
    expect(seen).toEqual([["/rooms/0123456789abcdef0123456789abcdef/turn", "POST"]]);
    expect(got).toEqual(servers);
  });

  it("AC1: sin respuesta válida queda el STUN de Cloudflare", async () => {
    const fallback = [{ urls: [CLOUDFLARE_STUN] }];
    expect(await fetchIceServers(async () => ({ ok: false, json: async () => ({}) }), "x")).toEqual(fallback);
    expect(await fetchIceServers(ok({ iceServers: [] }), "x")).toEqual(fallback);
    expect(await fetchIceServers(ok({ iceServers: [{ urls: 3 }] }), "x")).toEqual(fallback);
    expect(await fetchIceServers(ok("nada"), "x")).toEqual(fallback);
    expect(
      await fetchIceServers(async () => {
        throw new Error("red");
      }, "x"),
    ).toEqual(fallback);
  });

  it("AC1: si TURN no responde en 5 s queda el STUN de Cloudflare", async () => {
    const clock = new FakeClock();
    const pending = fetchIceServers(() => new Promise(() => undefined), "x", clock);
    clock.advance(5_000);
    expect(await pending).toEqual([{ urls: [CLOUDFLARE_STUN] }]);
  });
});

import { describe, expect, it } from "vitest";
import { Mesh, type IceServer, type PeerLike, type SessionDescription, type StreamLike, type TrackLike } from "../guest/mesh";
import type { IceMessage, SdpMessage } from "../guest/protocol";
import type { Clock } from "../guest/session";

/* ---------- Dobles ---------- */

class FakeClock implements Clock {
  t = 1_000_000;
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

/** `RTCPeerConnection` falso: registra pistas, transceptores y descripciones. */
class FakePeer implements PeerLike {
  tracks: TrackLike[] = [];
  transceivers: unknown[] = [];
  local?: SessionDescription;
  remote?: SessionDescription;
  closed = false;
  iceConnectionState = "new";
  onicecandidate: PeerLike["onicecandidate"] = null;
  ontrack: PeerLike["ontrack"] = null;
  oniceconnectionstatechange: PeerLike["oniceconnectionstatechange"] = null;
  addTrack(track: TrackLike): void {
    this.tracks.push(track);
  }
  addTransceiver(kind: string, init: { direction: string }): void {
    this.transceivers.push({ kind, ...init });
  }
  async createOffer(): Promise<SessionDescription> {
    return { type: "offer", sdp: "v=0 offer" };
  }
  async createAnswer(): Promise<SessionDescription> {
    return { type: "answer", sdp: "v=0 answer" };
  }
  async setLocalDescription(d: SessionDescription): Promise<void> {
    this.local = d;
  }
  async setRemoteDescription(d: SessionDescription): Promise<void> {
    this.remote = d;
  }
  async addIceCandidate(): Promise<void> {}
  close(): void {
    this.closed = true;
  }
}

const mic: TrackLike = { kind: "audio", enabled: false, stop: () => undefined };
const micStream: StreamLike = { getTracks: () => [mic] };

function meshSetup(stream: StreamLike | null = null) {
  const peers = new Map<string, FakePeer[]>();
  const sent: (SdpMessage | IceMessage)[] = [];
  const mesh = new Mesh({
    localId: "peer_3",
    iceServers: [] as IceServer[],
    localStream: stream,
    createPeer: (_config, id) => {
      const pc = new FakePeer();
      peers.set(id, [...(peers.get(id) ?? []), pc]);
      return pc;
    },
    send: (m) => sent.push(m),
    onTrack: () => undefined,
    onLink: () => undefined,
    clock: new FakeClock(),
  });
  const pcs = (id: string) => peers.get(id) ?? [];
  return { mesh, pcs, sent };
}

/* ---------- T1: malla sin micrófono y rehecha al concederlo ---------- */

describe("AC1: sin micrófono la malla solo escucha", () => {
  it("AC1: al ofrecer suma un transceptor recvonly y ninguna pista", async () => {
    const { mesh, pcs } = meshSetup();
    await mesh.connectTo("peer_1");
    expect(pcs("peer_1")[0].tracks).toEqual([]);
    expect(pcs("peer_1")[0].transceivers).toEqual([{ kind: "audio", direction: "recvonly" }]);
  });

  it("AC1: al responder no suma un transceptor propio: recibe con el de la offer", async () => {
    const { mesh, pcs, sent } = meshSetup();
    await mesh.handle({ type: "offer", from: "peer_4", to: "peer_3", sdp: "v=0 offer" });
    expect(pcs("peer_4")[0].transceivers).toEqual([]);
    expect(pcs("peer_4")[0].tracks).toEqual([]);
    expect(sent.map((m) => m.type)).toEqual(["answer"]);
  });
});

describe("AC2: al conceder el micrófono se rehace cada enlace", () => {
  it("AC2: un enlace negociado se cierra y se vuelve a ofrecer con el micrófono", async () => {
    const { mesh, pcs, sent } = meshSetup();
    await mesh.connectTo("peer_1");
    await mesh.handle({ type: "answer", from: "peer_1", to: "peer_3", sdp: "v=0 answer" });
    await mesh.handle({ type: "offer", from: "peer_4", to: "peer_3", sdp: "v=0 offer" });
    sent.length = 0;

    mesh.setStream(micStream);
    await Promise.all([mesh.renew("peer_1"), mesh.renew("peer_4")]);

    for (const id of ["peer_1", "peer_4"]) {
      const [old, fresh] = pcs(id);
      expect(old.closed).toBe(true);
      expect(fresh.tracks).toEqual([mic]);
      expect(fresh.transceivers).toEqual([]);
      expect(fresh.local?.type).toBe("offer");
    }
    expect(sent.map((m) => [m.type, m.to])).toEqual([
      ["offer", "peer_1"],
      ["offer", "peer_4"],
    ]);
  });

  it("AC2: un enlace con su offer sin answer se rehace al llegarle la answer", async () => {
    const { mesh, pcs, sent } = meshSetup();
    await mesh.connectTo("peer_1");
    mesh.setStream(micStream);
    await mesh.renew("peer_1");
    expect(pcs("peer_1")).toHaveLength(1);

    await mesh.handle({ type: "answer", from: "peer_1", to: "peer_3", sdp: "v=0 answer" });
    const [old, fresh] = pcs("peer_1");
    expect(old.remote?.type).toBe("answer");
    expect(old.closed).toBe(true);
    expect(fresh.tracks).toEqual([mic]);
    expect(sent.map((m) => m.type)).toEqual(["offer", "offer"]);
  });

  it("AC2: renew a quien no tiene enlace no hace nada y los enlaces nuevos ya llevan el micrófono", async () => {
    const { mesh, pcs, sent } = meshSetup();
    mesh.setStream(micStream);
    await mesh.renew("peer_9");
    expect(pcs("peer_9")).toEqual([]);
    await mesh.connectTo("peer_2");
    expect(pcs("peer_2")[0].tracks).toEqual([mic]);
    expect(pcs("peer_2")[0].transceivers).toEqual([]);
    expect(sent.map((m) => m.to)).toEqual(["peer_2"]);
  });

  it("AC2: redo rehace el enlace aunque su offer siga sin answer", async () => {
    const { mesh, pcs, sent } = meshSetup(micStream);
    await mesh.connectTo("peer_1");
    await mesh.redo("peer_1");
    const [old, fresh] = pcs("peer_1");
    expect(old.closed).toBe(true);
    expect(fresh.local?.type).toBe("offer");
    expect(sent.map((m) => m.type)).toEqual(["offer", "offer"]);
  });
});

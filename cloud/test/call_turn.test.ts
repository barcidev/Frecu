// AC10: el invitado web pide TURN después del `welcome` (socket ya abierto), con un reintento a 1 s si recibe 403.
// AC5 (SEC-017): tope de 128 entradas por par en pendingIce (Mesh, SharedAudio) y early (BoundedSignalQueue).
// AC7 (FUNC-001): renovación automática TURN cada 50 min y al reconectar (`rejoined`), actualizando Mesh y SharedAudio, y limpieza al salir.
import { env } from "cloudflare:test";
import { describe, expect, it } from "vitest";
import {
  BoundedSignalQueue,
  CLOUDFLARE_STUN,
  LazyIceServers,
  MAX_PENDING_ICE,
  Mesh,
  TURN_REFRESH_MS,
  TURN_RETRY_MS,
  type IceServer,
  type PeerLike,
  type SessionDescription,
} from "../guest/mesh";
import type { Clock } from "../guest/session";
import { SharedAudio } from "../guest/share";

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
  get pendingTimers(): number {
    return this.timers.size;
  }
  advance(ms: number): void {
    const end = this.t + ms;
    for (;;) {
      let next: [number, { at: number; fn: () => void }] | undefined;
      for (const e of this.timers) if (e[1].at <= end && (!next || e[1].at < next[1].at)) next = e;
      if (!next) break;
      const [id, timer] = next;
      this.t = timer.at;
      this.timers.delete(id);
      timer.fn();
    }
    this.t = end;
  }
}

class FakePeer implements PeerLike {
  candidates: unknown[] = [];
  closed = false;
  iceConnectionState = "new";
  onicecandidate: PeerLike["onicecandidate"] = null;
  ontrack: PeerLike["ontrack"] = null;
  oniceconnectionstatechange: PeerLike["oniceconnectionstatechange"] = null;
  constructor(readonly config: { iceServers: IceServer[] }) {}
  addTrack(): void {}
  addTransceiver(): void {}
  async createOffer(): Promise<SessionDescription> {
    return { type: "offer", sdp: "v=0" };
  }
  async createAnswer(): Promise<SessionDescription> {
    return { type: "answer", sdp: "v=0" };
  }
  async setLocalDescription(): Promise<void> {}
  async setRemoteDescription(): Promise<void> {}
  async addIceCandidate(c: unknown): Promise<void> {
    this.candidates.push(c);
  }
  close(): void {
    this.closed = true;
  }
}

const ROOM = "0123456789abcdef0123456789abcdef";
const SERVERS = [{ urls: ["turn:turn.cloudflare.com:3478"], username: "u1", credential: "c1" }];
const SERVERS_2 = [{ urls: ["turn:turn.cloudflare.com:3478"], username: "u2", credential: "c2" }];
const SERVERS_3 = [{ urls: ["turns:turn.cloudflare.com:5349"], username: "u3", credential: "c3" }];

function reply(status: number, body: unknown = {}) {
  return { ok: status >= 200 && status < 300, status, json: async () => body };
}

/** Deja correr las promesas pendientes. */
async function flush(): Promise<void> {
  for (let i = 0; i < 8; i++) await Promise.resolve();
}

describe("AC10: TURN del invitado web tras el welcome", () => {
  it("AC10: no pide nada hasta el welcome y pide una sola vez", async () => {
    const clock = new FakeClock();
    const calls: string[] = [];
    const ice = new LazyIceServers(
      ROOM,
      async (url) => {
        calls.push(url);
        return reply(200, { iceServers: SERVERS });
      },
      clock,
    );
    await flush();
    expect(calls).toEqual([]);
    ice.start();
    ice.start();
    expect(await ice.servers).toEqual(SERVERS);
    expect(calls).toEqual([`/rooms/${ROOM}/turn`]);
    ice.stop();
  });

  it("AC10: con 403 reintenta una vez a 1 s y usa las credenciales", async () => {
    const clock = new FakeClock();
    const statuses = [403, 200];
    let calls = 0;
    const ice = new LazyIceServers(
      ROOM,
      async () => reply(statuses[calls++], { iceServers: SERVERS }),
      clock,
    );
    ice.start();
    await flush();
    expect(calls).toBe(1);
    clock.advance(TURN_RETRY_MS - 1);
    await flush();
    expect(calls).toBe(1);
    clock.advance(1);
    expect(await ice.servers).toEqual(SERVERS);
    expect(calls).toBe(2);
    ice.stop();
  });

  it("AC10: si el reintento también da 403 queda el STUN de Cloudflare", async () => {
    const clock = new FakeClock();
    let calls = 0;
    const ice = new LazyIceServers(ROOM, async () => (calls++, reply(403)), clock);
    ice.start();
    await flush();
    clock.advance(TURN_RETRY_MS);
    expect(await ice.servers).toEqual([{ urls: [CLOUDFLARE_STUN] }]);
    expect(calls).toBe(2);
    ice.stop();
  });

  it("AC10: otro error no se reintenta", async () => {
    const clock = new FakeClock();
    let calls = 0;
    const ice = new LazyIceServers(ROOM, async () => (calls++, reply(502)), clock);
    ice.start();
    expect(await ice.servers).toEqual([{ urls: [CLOUDFLARE_STUN] }]);
    expect(calls).toBe(1);
    ice.stop();
  });
});

describe("AC7: renovación TURN cada 50 min y al reconectar (rejoined)", () => {
  it("AC7: renueva automáticamente cada 50 min (3_000_000 ms), propaga a Mesh y SharedAudio, y cancela al cerrar", async () => {
    expect(TURN_REFRESH_MS).toBe(3_000_000);
    const clock = new FakeClock();
    const responses = [SERVERS, SERVERS_2, SERVERS_3];
    let calls = 0;
    const refreshed: IceServer[][] = [];
    const meshPeers: FakePeer[] = [];
    const sharePeers: FakePeer[] = [];

    const ice = new LazyIceServers(
      ROOM,
      async () => reply(200, { iceServers: responses[calls++] ?? SERVERS_3 }),
      clock,
      (servers) => {
        refreshed.push(servers);
        mesh.setIceServers(servers);
        share.setIceServers(servers);
      },
    );

    const mesh = new Mesh({
      localId: "peer_3",
      iceServers: SERVERS,
      localStream: null,
      createPeer: (config) => {
        const pc = new FakePeer(config);
        meshPeers.push(pc);
        return pc;
      },
      send: () => undefined,
      onTrack: () => undefined,
      onLink: () => undefined,
      clock,
    });
    const share = new SharedAudio({
      localId: "peer_3",
      iceServers: ice.latest(),
      createPeer: (config) => {
        const pc = new FakePeer(config);
        sharePeers.push(pc);
        return pc;
      },
      send: () => undefined,
      onStream: () => undefined,
      onLevel: () => undefined,
      onChange: () => undefined,
      clock,
    });

    ice.start();
    expect(await ice.servers).toEqual(SERVERS);
    expect(calls).toBe(1);

    clock.advance(TURN_REFRESH_MS - 1);
    await flush();
    expect(calls).toBe(1);

    clock.advance(1);
    await flush();
    expect(calls).toBe(2);
    expect(refreshed).toEqual([SERVERS_2]);
    expect(await ice.latest()).toEqual(SERVERS_2);

    await mesh.connectTo("peer_1");
    expect(meshPeers[0].config.iceServers).toEqual(SERVERS_2);
    await share.handle({ type: "share_offer", from: "peer_1", to: "peer_3", sdp: "v=0" });
    expect(sharePeers[0].config.iceServers).toEqual(SERVERS_2);

    // Simula renovación al recibir `rejoined`.
    await ice.refresh();
    expect(calls).toBe(3);
    expect(refreshed).toEqual([SERVERS_2, SERVERS_3]);
    await mesh.redo("peer_1");
    expect(meshPeers[1].config.iceServers).toEqual(SERVERS_3);
    await share.handle({ type: "share_offer", from: "peer_1", to: "peer_3", sdp: "v=0" });
    expect(sharePeers[1].config.iceServers).toEqual(SERVERS_3);

    // Al cerrar Call (`stop()`), se cancela el temporizador y no vuelve a pedir TURN.
    ice.stop();
    clock.advance(TURN_REFRESH_MS * 3);
    await flush();
    expect(calls).toBe(3);
    mesh.closeAll();
    share.close();
  });

  it("AC7: si una renovación falla y devuelve solo STUN, conserva las credenciales TURN previas", async () => {
    const clock = new FakeClock();
    let calls = 0;
    const refreshed: IceServer[][] = [];
    const ice = new LazyIceServers(
      ROOM,
      async () => {
        calls++;
        return calls === 1 ? reply(200, { iceServers: SERVERS }) : reply(502);
      },
      clock,
      (servers) => refreshed.push(servers),
    );
    ice.start();
    expect(await ice.servers).toEqual(SERVERS);
    clock.advance(TURN_REFRESH_MS);
    await flush();
    expect(calls).toBe(2);
    expect(refreshed).toEqual([]);
    expect(await ice.latest()).toEqual(SERVERS);
    ice.stop();
  });
});

describe("AC5: tope de 128 entradas por par en pendingIce y early", () => {
  it("AC5: Mesh.pendingIce descarta el exceso sobre 128 por par sin afectar otros pares", async () => {
    expect(MAX_PENDING_ICE).toBe(128);
    const peers = new Map<string, FakePeer>();
    const mesh = new Mesh({
      localId: "peer_3",
      iceServers: [{ urls: [CLOUDFLARE_STUN] }],
      localStream: null,
      createPeer: (config, id) => {
        const pc = new FakePeer(config);
        peers.set(id, pc);
        return pc;
      },
      send: () => undefined,
      onTrack: () => undefined,
      onLink: () => undefined,
      clock: new FakeClock(),
    });

    for (let i = 0; i < 300; i++) {
      await mesh.handle({ type: "ice", from: "peer_1", to: "peer_3", candidate: `c-${i}` });
    }
    await mesh.handle({ type: "ice", from: "peer_2", to: "peer_3", candidate: "other-0" });

    await mesh.handle({ type: "offer", from: "peer_1", to: "peer_3", sdp: "v=0" });
    await mesh.handle({ type: "offer", from: "peer_2", to: "peer_3", sdp: "v=0" });

    expect(peers.get("peer_1")!.candidates).toHaveLength(128);
    expect(peers.get("peer_1")!.candidates[0]).toEqual({ candidate: "c-0", sdpMid: null, sdpMLineIndex: null });
    expect(peers.get("peer_1")!.candidates[127]).toEqual({ candidate: "c-127", sdpMid: null, sdpMLineIndex: null });
    expect(peers.get("peer_2")!.candidates).toHaveLength(1);
    mesh.closeAll();
  });

  it("AC5: BoundedSignalQueue (early en Call) acota a 128 entradas por par y limpia en delete/drain", () => {
    const q = new BoundedSignalQueue();
    let acceptedA = 0;
    for (let i = 0; i < 300; i++) {
      if (q.push({ type: "ice", from: "peer_1", to: "peer_3", candidate: `a-${i}` })) acceptedA++;
    }
    expect(acceptedA).toBe(128);
    expect(q.push({ type: "ice", from: "peer_2", to: "peer_3", candidate: "b-0" })).toBe(true);
    q.delete("peer_2");
    const drained = q.drain();
    expect(drained).toHaveLength(128);
    expect(drained[0]).toMatchObject({ from: "peer_1", candidate: "a-0" });
    expect(drained[127]).toMatchObject({ from: "peer_1", candidate: "a-127" });
    expect(q.drain()).toEqual([]);
  });

  it("AC5: SharedAudio.pendingIce acota a 128 candidatos tempranos", async () => {
    let releaseIce!: (servers: IceServer[]) => void;
    const icePromise = new Promise<IceServer[]>((r) => (releaseIce = r));
    const peers: FakePeer[] = [];
    const share = new SharedAudio({
      localId: "peer_3",
      iceServers: icePromise,
      createPeer: (config) => {
        const pc = new FakePeer(config);
        peers.push(pc);
        return pc;
      },
      send: () => undefined,
      onStream: () => undefined,
      onLevel: () => undefined,
      onChange: () => undefined,
      clock: new FakeClock(),
    });

    const offered = share.handle({ type: "share_offer", from: "peer_1", to: "peer_3", sdp: "v=0" });
    for (let i = 0; i < 200; i++) {
      await share.handle({ type: "share_ice", from: "peer_1", to: "peer_3", candidate: `s-${i}` });
    }
    releaseIce(SERVERS);
    await offered;
    expect(peers[0].candidates).toHaveLength(128);
    share.close();
  });
});

describe("AC6: limpieza de STATES en components.js y RoomScreen", () => {
  it("AC6: components.js expone releaseState y limpia STATES al hidratar; invitado.js libera claves al destruir RoomScreen", async () => {
    const componentsRes = await env.ASSETS.fetch("https://join.frecu.app/vendor/components.js");
    expect(componentsRes.status).toBe(200);
    const componentsJs = await componentsRes.text();
    expect(componentsJs).toContain("releaseState");
    expect(componentsJs).toContain("releaseStates");
    expect(componentsJs).toContain("STATES.delete(");

    const guestRes = await env.ASSETS.fetch("https://join.frecu.app/invitado.js");
    expect(guestRes.status).toBe(200);
    const guestJs = await guestRes.text();
    expect(guestJs).toContain("releaseStates");
  });
});

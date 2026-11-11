import { describe, expect, it } from "vitest";
import { Mesh, type IceServer, type PeerLike, type SessionDescription, type StreamLike, type TrackLike } from "../guest/mesh";
import { joinMessage, type IceMessage, type SdpMessage } from "../guest/protocol";
import { GuestSession, type Clock, type GuestSocket, type SessionEvent, type SocketEvents } from "../guest/session";
import { RETURN_GRACE_MS, TabWatch, firstTabTip, type PageLike } from "../guest/wake";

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

/* ---------- T2: espera tras una caída fuera de la pestaña y vuelta con su id ---------- */

/** Socket falso: guarda lo enviado y deja simular lo que llega. */
class FakeSocket implements GuestSocket {
  sent: Record<string, unknown>[] = [];
  closed = false;
  constructor(private readonly on: SocketEvents) {}
  send(data: string): void {
    this.sent.push(JSON.parse(data));
  }
  close(): void {
    this.closed = true;
  }
  open(): void {
    this.on.open();
  }
  receive(msg: unknown): void {
    this.on.message(JSON.stringify(msg));
  }
  drop(): void {
    this.on.close();
  }
  types(): unknown[] {
    return this.sent.map((m) => m.type);
  }
}

const WELCOME = {
  type: "welcome",
  peerId: "peer_3",
  roomName: "Ruta del domingo",
  note: 7,
  participants: [
    { id: "peer_1", displayName: "Andrés", isHost: true },
    { id: "peer_2", displayName: "Ana", remote: true },
    { id: "peer_3", displayName: "Sofi", remote: true, web: true },
  ],
};

function sessionSetup(o: { away?: boolean } = {}) {
  const clock = new FakeClock();
  const sockets: FakeSocket[] = [];
  const away = { value: o.away ?? true };
  const session = new GuestSession({
    url: "wss://frecu.example/rooms/abc/guest",
    name: "Sofi",
    code: "7788",
    clock,
    holdDrop: () => away.value,
    openSocket: (_url, on) => {
      const s = new FakeSocket(on);
      sockets.push(s);
      return s;
    },
  });
  const events: SessionEvent[] = [];
  session.subscribe((e) => events.push(e));
  session.start();
  sockets[0].open();
  sockets[0].receive(WELCOME);
  const last = () => sockets[sockets.length - 1];
  return { clock, session, sockets, events, away, last };
}

describe("AC5: join con su peerId", () => {
  it("AC5: joinMessage lleva el peerId solo si se lo dan", () => {
    expect(joinMessage("Sofi", "7788")).not.toHaveProperty("peerId");
    expect(joinMessage("Sofi", "7788", { peerId: "peer_3" })).toMatchObject({ type: "join", client: "web", peerId: "peer_3" });
  });
});

describe("AC5: una caída fuera de la pestaña espera y vuelve con su mismo id", () => {
  it("AC5: el cierre del socket no termina la sesión: queda en espera sin latido", () => {
    const { clock, session, sockets, events } = sessionSetup();
    sockets[0].drop();
    expect(session.state.phase.kind).toBe("joined");
    expect(session.state.reconnecting).toBe(true);
    expect(events.at(-1)).toEqual({ type: "suspended" });
    expect(sockets[0].closed).toBe(true);
    const sent = sockets[0].sent.length;
    clock.advance(60_000);
    expect(sockets[0].sent.length).toBe(sent);
    expect(session.state.phase.kind).toBe("joined");
    expect(sockets).toHaveLength(1);
  });

  it("AC5: 15 s sin pulso también dejan la sesión en espera", () => {
    const { clock, session, events } = sessionSetup();
    clock.advance(16_000);
    expect(session.state.phase.kind).toBe("joined");
    expect(events.filter((e) => e.type === "suspended")).toHaveLength(1);
  });

  it("AC5: resume abre otro socket y envía join con su peerId", () => {
    const { session, sockets, last } = sessionSetup();
    sockets[0].drop();
    expect(session.resume()).toBe(true);
    expect(sockets).toHaveLength(2);
    last().open();
    expect(last().sent[0]).toMatchObject({ type: "join", displayName: "Sofi", accessCode: "7788", peerId: "peer_3" });
  });

  it("AC5: con el mismo id vuelve a la frecu y conserva la hora de llegada", () => {
    const { clock, session, sockets, events, last } = sessionSetup();
    clock.advance(10_000);
    sockets[0].drop();
    session.resume();
    last().open();
    last().receive({ ...WELCOME, participants: WELCOME.participants.slice(0, 3) });
    expect(events.at(-1)).toEqual({ type: "rejoined", sameId: true, others: ["peer_1", "peer_2"], gone: [] });
    expect(session.state.reconnecting).toBe(false);
    expect(session.state.peerId).toBe("peer_3");
    clock.advance(5_000);
    last().receive({ type: "room_closed", reason: "host_closed" });
    expect(session.state.phase).toMatchObject({ kind: "closed", durationMs: 15_000, people: 3 });
  });

  it("AC5: con otro id lo avisa para rehacer toda la malla", () => {
    const { session, sockets, events, last } = sessionSetup();
    sockets[0].drop();
    session.resume();
    last().open();
    last().receive({
      ...WELCOME,
      peerId: "peer_4",
      participants: [WELCOME.participants[0], { id: "peer_4", displayName: "Sofi", web: true }],
    });
    expect(events.at(-1)).toEqual({ type: "rejoined", sameId: false, others: ["peer_1"], gone: ["peer_2"] });
    expect(session.state.peerId).toBe("peer_4");
  });

  it("AC5: lo que llega por el socket viejo ya no cuenta", () => {
    const { session, sockets, last } = sessionSetup();
    sockets[0].drop();
    session.resume();
    sockets[0].receive({ type: "room_closed", reason: "host_closed" });
    sockets[0].drop();
    expect(session.state.phase.kind).toBe("joined");
    last().open();
    expect(last().types()).toEqual(["join"]);
  });

  it("AC5: si el socket no abre (404) al volver, queda fuera del aire", () => {
    const { session, sockets, last } = sessionSetup();
    sockets[0].drop();
    session.resume();
    last().drop();
    expect(session.state.phase.kind).toBe("offAir");
  });

  it("AC5: si no abre en 5 s al volver, queda fuera del aire", () => {
    const { clock, session, sockets } = sessionSetup();
    sockets[0].drop();
    session.resume();
    clock.advance(5_000);
    expect(session.state.phase.kind).toBe("offAir");
  });

  it("AC5: si lo rechazan al volver, termina con el motivo", () => {
    const { session, sockets, last } = sessionSetup();
    sockets[0].drop();
    session.resume();
    last().open();
    last().receive({ type: "rejected", reason: "roomFull" });
    expect(session.state.phase).toEqual({ kind: "rejected", reason: "roomFull" });
  });

  it("AC5: resume sin estar en espera no hace nada", () => {
    const { session, sockets } = sessionSetup();
    expect(session.resume()).toBe(false);
    expect(sockets).toHaveLength(1);
  });

  it("AC5: salir mientras espera termina en left", () => {
    const { session, sockets } = sessionSetup();
    sockets[0].drop();
    session.leave();
    expect(session.state.phase.kind).toBe("left");
    expect(session.resume()).toBe(false);
  });
});

describe("AC6: una caída con la pestaña a la vista sigue siendo fuera del aire", () => {
  it("AC6: sin holdDrop, cerrar el socket tras el welcome es fuera del aire", () => {
    const { session, sockets } = sessionSetup({ away: false });
    sockets[0].drop();
    expect(session.state.phase.kind).toBe("offAir");
    expect(session.resume()).toBe(false);
  });

  it("AC6: una caída antes del welcome nunca espera", () => {
    const clock = new FakeClock();
    const sockets: FakeSocket[] = [];
    const session = new GuestSession({
      url: "wss://frecu.example/rooms/abc/guest",
      name: "Sofi",
      code: "7788",
      clock,
      holdDrop: () => true,
      openSocket: (_url, on) => {
        const s = new FakeSocket(on);
        sockets.push(s);
        return s;
      },
    });
    session.start();
    sockets[0].drop();
    expect(session.state.phase.kind).toBe("offAir");
  });
});

/* ---------- T3: Wake Lock, vuelta a la pestaña y aviso de la primera vez ---------- */

/** Página falsa: visibilidad y Wake Lock a mano. */
class FakePage implements PageLike {
  hiddenNow = false;
  requests = 0;
  released = 0;
  deny = false;
  private listeners = new Set<() => void>();
  requestWakeLock?: () => Promise<{ release(): Promise<void> }> = async () => {
    this.requests++;
    if (this.deny) throw new Error("NotAllowedError");
    return { release: async () => void this.released++ };
  };
  hidden(): boolean {
    return this.hiddenNow;
  }
  onVisibility(fn: () => void): () => void {
    this.listeners.add(fn);
    return () => this.listeners.delete(fn);
  }
  set(hidden: boolean): void {
    this.hiddenNow = hidden;
    for (const fn of this.listeners) fn();
  }
  get listening(): number {
    return this.listeners.size;
  }
}

const flush = () => new Promise((r) => setTimeout(r, 0));

function watchSetup() {
  const page = new FakePage();
  const clock = new FakeClock();
  const returns: number[] = [];
  const watch = new TabWatch({ page, clock, onReturn: (ms) => returns.push(ms) });
  return { page, clock, returns, watch };
}

describe("AC3: Wake Lock mientras está en la frecu", () => {
  it("AC3: lo pide al empezar, lo vuelve a pedir al volver y lo suelta al terminar", async () => {
    const { page, watch } = watchSetup();
    watch.start();
    await flush();
    expect(page.requests).toBe(1);
    page.set(true);
    page.set(false);
    await flush();
    expect(page.requests).toBe(2);
    watch.stop();
    await flush();
    expect(page.released).toBeGreaterThanOrEqual(1);
    expect(page.listening).toBe(0);
  });

  it("AC3: con la pestaña oculta no lo pide hasta volver", async () => {
    const { page, watch } = watchSetup();
    page.hiddenNow = true;
    watch.start();
    await flush();
    expect(page.requests).toBe(0);
    page.set(false);
    await flush();
    expect(page.requests).toBe(1);
  });

  it("AC3: sin Wake Lock o si el navegador lo niega, sigue igual", async () => {
    const { page, watch, returns } = watchSetup();
    page.deny = true;
    watch.start();
    await flush();
    page.set(true);
    page.set(false);
    await flush();
    expect(returns).toHaveLength(1);

    const bare = new FakePage();
    bare.requestWakeLock = undefined;
    const other = new TabWatch({ page: bare, clock: new FakeClock(), onReturn: () => undefined });
    other.start();
    bare.set(true);
    bare.set(false);
    other.stop();
    expect(bare.requests).toBe(0);
  });

  it("AC3: al volver avisa cuánto estuvo fuera y away dura la gracia tras volver", () => {
    const { page, clock, returns, watch } = watchSetup();
    watch.start();
    expect(watch.away).toBe(false);
    page.set(true);
    expect(watch.away).toBe(true);
    clock.advance(40_000);
    page.set(false);
    expect(returns).toEqual([40_000]);
    expect(watch.away).toBe(true);
    clock.advance(RETURN_GRACE_MS);
    expect(watch.away).toBe(false);
  });

  it("AC3: tras stop ya no avisa", () => {
    const { page, returns, watch } = watchSetup();
    watch.start();
    watch.stop();
    page.set(true);
    page.set(false);
    expect(returns).toEqual([]);
  });
});

describe("AC4: aviso de la primera vez", () => {
  it("AC4: toca una sola vez por navegador", () => {
    const data = new Map<string, string>();
    const storage = { getItem: (k: string) => data.get(k) ?? null, setItem: (k: string, v: string) => void data.set(k, v) };
    expect(firstTabTip(storage)).toBe(true);
    expect(firstTabTip(storage)).toBe(false);
  });

  it("AC4: sin almacenamiento, o si falla, lo muestra igual", () => {
    expect(firstTabTip(null)).toBe(true);
    const broken = {
      getItem: (): string | null => {
        throw new Error("SecurityError");
      },
      setItem: () => undefined,
    };
    expect(firstTabTip(broken)).toBe(true);
  });
});

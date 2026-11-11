// AC1: CUANDO el invitado web está en una frecu con sucesión (`room_state` con `handover`) y llega `{"t":"host_lost"}`, se cierra su socket o pasan 15 s sin mensajes ENTONCES no termina: queda reconectando y sigue el plan de caída de la app, en cada paso abre el mismo socket de invitado y envía `join` con su `peerId` y el `term` conocido. Si ningún paso recibe `welcome`, ve «Esta frecu no está al aire».
// AC2: CUANDO llega `host_handover` ENTONCES, al caer el socket del anfitrión que sale, vuelve al mismo socket con su id y su turno con esperas de 1, 2, 4, 8 y 15 s, y si ninguna funciona ve «Esta frecu no está al aire».
// AC3: CUANDO vuelve con su mismo id ENTONCES sigue en la frecu sin rehacer los enlaces que siguen conectados: solo cierra el del anfitrión que se fue (y de quien ya no está), vuelve a ofrecer a quien tenía el enlace caído o no lo tenía, y reenvía su `talk_state`. Si recibe otro id, rehace la malla como quien llega.
// AC6: CUANDO el invitado web lee `room_state` y `host_handover` ENTONCES toma el turno, si hay traspaso y el orden de la sucesión; y su `join` de vuelta lleva `peerId` y `term`, como el de la app.
import { describe, expect, it } from "vitest";
import { FOLLOW_WAITS, REJOIN_WELCOME_MS, failoverWaits, relink } from "../guest/handover";
import type { LinkState } from "../guest/mesh";
import { decode, encode, joinMessage } from "../guest/protocol";
import {
  CONNECT_TIMEOUT_MS,
  GuestSession,
  type Clock,
  type GuestSocket,
  type SessionEvent,
  type SocketEvents,
} from "../guest/session";

/* ---------- Reloj y socket falsos ---------- */

/** Reloj manual: los temporizadores corren solo con `advance`. */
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

/** Socket falso: guarda lo enviado y deja simular lo que llega. */
class FakeSocket implements GuestSocket {
  sent: Record<string, unknown>[] = [];
  closed = false;
  constructor(
    readonly url: string,
    private readonly on: SocketEvents,
  ) {}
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
    this.on.message(typeof msg === "string" ? msg : JSON.stringify(msg));
  }
  drop(): void {
    this.on.close();
  }
}

const URL = "wss://frecu.example/rooms/0123456789abcdef0123456789abcdef/guest";

const ANDRES = { id: "peer_1", displayName: "Andrés", isHost: true };
const ANA = { id: "peer_2", displayName: "Ana", remote: true };
const LEO = { id: "peer_4", displayName: "Leo", remote: true };
const SOFI = { id: "peer_3", displayName: "Sofi", remote: true, web: true };

const WELCOME = { type: "welcome", peerId: "peer_3", roomName: "Ruta", participants: [ANDRES, ANA, SOFI, LEO] };

/** `room_state` como lo envía la app: la sucesión sin el invitado web. */
function roomState(term: number, members: string[], handover = true) {
  return {
    type: "room_state",
    state: {
      term,
      handover,
      name: "Ruta",
      accessCode: "7788",
      reach: "internet",
      internetId: "0123456789abcdef0123456789abcdef",
      hostSecret: "s",
      members: members.map((id, i) => ({ id, displayName: id, joinedAt: `2026-11-11T10:0${i}:00.000Z` })),
    },
  };
}

function joined(state: unknown = roomState(1, ["peer_1", "peer_2", "peer_4"])) {
  const clock = new FakeClock();
  const sockets: FakeSocket[] = [];
  const session = new GuestSession({
    url: URL,
    name: "Sofi",
    code: "7788",
    clock,
    openSocket: (url, on) => {
      const s = new FakeSocket(url, on);
      sockets.push(s);
      return s;
    },
  });
  const events: SessionEvent[] = [];
  session.subscribe((e) => events.push(e));
  session.start();
  sockets[0].open();
  sockets[0].receive(WELCOME);
  if (state) sockets[0].receive(state);
  const last = () => sockets[sockets.length - 1];
  return { clock, session, sockets, events, last };
}

/* ---------- Mensajes ---------- */

describe("AC6: room_state, host_handover y join de vuelta", () => {
  it("AC6: lee de room_state el turno, si hay traspaso y el orden de la sucesión", () => {
    expect(decode(JSON.stringify(roomState(2, ["peer_2", "peer_4"])))).toEqual({
      type: "room_state",
      term: 2,
      handover: true,
      members: ["peer_2", "peer_4"],
    });
    expect(decode(JSON.stringify(roomState(1, ["peer_1"], false)))).toMatchObject({ handover: false });
  });

  it("AC6: un room_state o un host_handover incompletos se descartan", () => {
    for (const text of [
      '{"type":"room_state"}',
      '{"type":"room_state","state":{"term":"2","handover":true,"members":[]}}',
      '{"type":"room_state","state":{"term":2,"handover":true,"members":[{"displayName":"x"}]}}',
      '{"type":"host_handover","to":"peer_2"}',
      '{"type":"host_handover","term":2}',
    ]) {
      expect(decode(text)).toBeNull();
    }
  });

  it("AC6: lee host_handover con a quién y el turno, sin la dirección", () => {
    expect(decode('{"type":"host_handover","to":"peer_2","term":2,"address":"10.0.0.2","port":47800}')).toEqual({
      type: "host_handover",
      to: "peer_2",
      term: 2,
    });
  });

  it("AC6: el join de vuelta lleva peerId y term; el primero no", () => {
    expect(JSON.parse(encode(joinMessage("Sofi", "7788", { peerId: "peer_3", term: 2 })))).toEqual({
      type: "join",
      displayName: "Sofi",
      accessCode: "7788",
      protocolVersion: 1,
      client: "web",
      peerId: "peer_3",
      term: 2,
    });
    const first = JSON.parse(encode(joinMessage("Sofi", "7788")));
    expect(first).not.toHaveProperty("peerId");
    expect(first).not.toHaveProperty("term");
  });
});

/* ---------- Plan ---------- */

describe("AC1: plan de caída", () => {
  it("AC1: dos reintentos al anfitrión y dos pasos por cada persona de la sucesión sin él", () => {
    expect(failoverWaits(["peer_1", "peer_2", "peer_4"], "peer_1", "peer_3")).toEqual([
      1_000, 2_000, 1_000, 2_000, 1_000, 2_000,
    ]);
  });

  it("AC1: en su propio turno (una app anterior lo puso en la sucesión) pasa a la siguiente persona", () => {
    expect(failoverWaits(["peer_1", "peer_3", "peer_2"], "peer_1", "peer_3")).toEqual([1_000, 2_000, 1_000, 2_000]);
  });

  it("AC1: sin nadie más en la sucesión solo reintenta al anfitrión", () => {
    expect(failoverWaits(["peer_1"], "peer_1", "peer_3")).toEqual([1_000, 2_000]);
  });

  it("AC2: al seguir un traspaso espera 1, 2, 4, 8 y 15 s, como la app", () => {
    expect(FOLLOW_WAITS).toEqual([1_000, 2_000, 4_000, 8_000, 15_000]);
  });
});

/* ---------- Sesión ---------- */

describe("AC1: el anfitrión se cae", () => {
  it("AC1: con host_lost suelta el socket y sigue en la frecu reconectando", () => {
    const { session, sockets, events } = joined();
    sockets[0].receive({ t: "host_lost" });
    expect(sockets[0].closed).toBe(true);
    expect(session.state.phase).toEqual({ kind: "joined" });
    expect(session.state.reconnecting).toBe(true);
    expect(events).toContainEqual({ type: "state" });
  });

  it("AC1: cada paso abre el mismo socket y envía join con su id y el turno conocido", () => {
    const { clock, sockets, last } = joined(roomState(3, ["peer_1", "peer_2", "peer_4"]));
    sockets[0].receive({ t: "host_lost" });
    clock.advance(999);
    expect(sockets).toHaveLength(1);
    clock.advance(1);
    expect(sockets).toHaveLength(2);
    expect(last().url).toBe(URL);
    last().open();
    expect(last().sent).toEqual([
      { type: "join", displayName: "Sofi", accessCode: "7788", protocolVersion: 1, client: "web", peerId: "peer_3", term: 3 },
    ]);
  });

  it("AC1: el cierre del socket o 15 s sin mensajes también empiezan el plan", () => {
    const a = joined();
    a.sockets[0].drop();
    expect(a.session.state.phase.kind).toBe("joined");
    expect(a.session.state.reconnecting).toBe(true);
    const b = joined();
    b.clock.advance(16_000);
    expect(b.session.state.phase.kind).toBe("joined");
    expect(b.session.state.reconnecting).toBe(true);
    expect(b.sockets[0].closed).toBe(true);
  });

  it("AC1: con el welcome vuelve a la frecu, deja de reconectar y avisa a quién volvió", () => {
    const { clock, session, sockets, events, last } = joined();
    sockets[0].receive({ t: "host_lost" });
    clock.advance(1_000);
    last().drop();
    clock.advance(2_000);
    last().drop();
    clock.advance(1_000);
    expect(sockets).toHaveLength(4);
    last().open();
    last().receive({
      type: "welcome",
      peerId: "peer_3",
      roomName: "Ruta",
      participants: [{ ...ANA, isHost: true }, SOFI, LEO],
    });
    expect(session.state.reconnecting).toBe(false);
    expect(session.state.peerId).toBe("peer_3");
    expect(session.state.participants.find((p) => p.isHost)?.displayName).toBe("Ana");
    expect(events).toContainEqual({ type: "rejoined", sameId: true, others: ["peer_2", "peer_4"], gone: ["peer_1"] });
  });

  it("AC1: tras volver late y sigue la frecu por el socket nuevo", () => {
    const { clock, session, sockets, last } = joined();
    sockets[0].receive({ t: "host_lost" });
    clock.advance(1_000);
    last().open();
    last().receive(WELCOME);
    last().sent = [];
    clock.advance(5_000);
    expect(last().sent.map((m) => m.type)).toEqual(["ping"]);
    last().receive({ type: "peer_left", peerId: "peer_4" });
    expect(session.state.participants.map((p) => p.id)).not.toContain("peer_4");
  });

  it("AC1: un paso cuenta como fallido si se cierra, si lo rechaza, si no abre en 5 s o si no llega el welcome en 3 s", () => {
    const { clock, session, sockets, last } = joined();
    sockets[0].receive({ t: "host_lost" });
    clock.advance(1_000);
    last().drop(); // 404: no hay anfitrión todavía
    clock.advance(2_000);
    expect(sockets).toHaveLength(3);
    last().open();
    last().receive({ type: "rejected", reason: "stale_term" });
    expect(last().closed).toBe(true);
    clock.advance(1_000);
    expect(sockets).toHaveLength(4);
    clock.advance(CONNECT_TIMEOUT_MS);
    expect(last().closed).toBe(true);
    clock.advance(2_000);
    expect(sockets).toHaveLength(5);
    last().open();
    clock.advance(REJOIN_WELCOME_MS);
    expect(last().closed).toBe(true);
    expect(session.state.phase.kind).toBe("joined");
  });

  it("AC1: si ningún paso recibe welcome, la frecu queda fuera del aire", () => {
    const { clock, session, sockets, last } = joined(roomState(1, ["peer_1", "peer_2"]));
    sockets[0].receive({ t: "host_lost" });
    for (const wait of [1_000, 2_000, 1_000]) {
      clock.advance(wait);
      last().drop();
      expect(session.state.phase.kind).toBe("joined");
    }
    clock.advance(2_000);
    expect(sockets).toHaveLength(5);
    last().drop();
    expect(session.state.phase).toEqual({ kind: "offAir" });
    expect(session.state.reconnecting).toBe(false);
    clock.advance(60_000);
    expect(sockets).toHaveLength(5);
  });

  it("AC1: lo que llega por el socket viejo ya no cuenta", () => {
    const { clock, session, sockets, events } = joined();
    sockets[0].receive({ t: "host_lost" });
    const n = events.length;
    sockets[0].receive({ type: "peer_left", peerId: "peer_2" });
    sockets[0].drop();
    expect(events).toHaveLength(n);
    clock.advance(1_000);
    expect(sockets).toHaveLength(2);
    expect(session.state.participants.map((p) => p.id)).toContain("peer_2");
  });

  it("AC1: mientras reconecta no envía la señal de la malla", () => {
    const { clock, session, sockets, last } = joined();
    sockets[0].receive({ t: "host_lost" });
    clock.advance(1_000);
    last().open();
    session.send({ type: "talk_state", peerId: "peer_3", isSpeaking: true });
    expect(last().sent.map((m) => m.type)).toEqual(["join"]);
  });

  it("AC1: sin room_state, o sin traspaso, caerse sigue siendo fuera del aire", () => {
    const a = joined(null);
    a.sockets[0].receive({ t: "host_lost" });
    expect(a.session.state.phase).toEqual({ kind: "offAir" });
    const b = joined(roomState(1, ["peer_1", "peer_2"], false));
    b.sockets[0].drop();
    expect(b.session.state.phase).toEqual({ kind: "offAir" });
  });

  it("AC1: si vuelve con otro id, lo toma y lo avisa", () => {
    const { clock, session, sockets, events, last } = joined();
    sockets[0].receive({ t: "host_lost" });
    clock.advance(1_000);
    last().open();
    last().receive({ type: "welcome", peerId: "peer_5", participants: [{ ...ANA, isHost: true }, LEO, { ...SOFI, id: "peer_5" }] });
    expect(session.state.peerId).toBe("peer_5");
    expect(events).toContainEqual({ type: "rejoined", sameId: false, others: ["peer_2", "peer_4"], gone: ["peer_1"] });
  });
});

describe("AC2: traspaso voluntario", () => {
  it("AC2: tras host_handover, al caer el socket vuelve con su id y su turno con esperas de 1, 2, 4, 8 y 15 s", () => {
    const { clock, session, sockets, last } = joined(roomState(2, ["peer_1", "peer_2", "peer_4"]));
    sockets[0].receive({ type: "host_handover", to: "peer_2", term: 3 });
    expect(session.state.reconnecting).toBe(false);
    sockets[0].drop();
    expect(session.state.reconnecting).toBe(true);
    for (const wait of [1_000, 2_000, 4_000, 8_000]) {
      const n = sockets.length;
      clock.advance(wait - 1);
      expect(sockets).toHaveLength(n);
      clock.advance(1);
      expect(sockets).toHaveLength(n + 1);
      last().open();
      expect(last().sent[0]).toMatchObject({ type: "join", peerId: "peer_3", term: 2 });
      last().drop();
    }
    clock.advance(15_000);
    expect(sockets).toHaveLength(6);
    last().drop();
    expect(session.state.phase).toEqual({ kind: "offAir" });
  });

  it("AC2: con host_lost tras host_handover también sigue al heredero", () => {
    const { clock, session, sockets, last, events } = joined();
    sockets[0].receive({ type: "host_handover", to: "peer_2", term: 2 });
    sockets[0].receive({ t: "host_lost" });
    clock.advance(1_000);
    last().open();
    last().receive({ type: "welcome", peerId: "peer_3", participants: [{ ...ANA, isHost: true }, SOFI, LEO] });
    expect(session.state.reconnecting).toBe(false);
    expect(events).toContainEqual({ type: "rejoined", sameId: true, others: ["peer_2", "peer_4"], gone: ["peer_1"] });
  });
});

describe("AC3: la malla al volver", () => {
  const links = new Map<string, LinkState>([
    ["peer_1", "connected"],
    ["peer_2", "connected"],
    ["peer_4", "disconnected"],
    ["peer_5", "reconnecting"],
    ["peer_6", "connecting"],
  ]);

  it("AC3: con su mismo id cierra solo a quien se fue y rehace los enlaces caídos o que no tenía", () => {
    expect(
      relink({ sameId: true, others: ["peer_2", "peer_4", "peer_5", "peer_6", "peer_7"], gone: ["peer_1"], links }),
    ).toEqual({ close: ["peer_1"], redo: ["peer_4", "peer_5", "peer_7"] });
  });

  it("AC3: con otro id cierra todos los enlaces y ofrece a todos, como quien llega", () => {
    expect(relink({ sameId: false, others: ["peer_2", "peer_4"], gone: ["peer_1"], links })).toEqual({
      close: ["peer_1", "peer_2", "peer_4", "peer_5", "peer_6"],
      redo: ["peer_2", "peer_4"],
    });
  });
});

import { describe, expect, it } from "vitest";
import joinApp from "./fixtures/protocolo/join_app.json";
import joinWeb from "./fixtures/protocolo/join_web.json";
import peerJoinedWeb from "./fixtures/protocolo/peer_joined_web.json";
import welcomeWeb from "./fixtures/protocolo/welcome_web.json";
import { PROTOCOL_VERSION, decode, encode, joinMessage, type TalkStateMessage } from "../guest/protocol";
import {
  BEAT,
  BEAT_ACK,
  GuestSession,
  formatDuration,
  guestSocketUrl,
  type Clock,
  type GuestSocket,
  type SessionEvent,
  type SocketEvents,
} from "../guest/session";
import { Talk } from "../guest/talk";

describe("AC6: mensajes de contrato con la app", () => {
  it("AC6: el join del invitado web es igual a join_web.json", () => {
    const join = joinMessage("Sofi", "7788");
    expect(JSON.parse(encode(join))).toEqual(joinWeb);
    expect(PROTOCOL_VERSION).toBe(1);
  });

  it("AC6: welcome_web.json se lee con web en el participante web", () => {
    const msg = decode(JSON.stringify(welcomeWeb));
    expect(msg?.type).toBe("welcome");
    if (msg?.type !== "welcome") return;
    expect(msg.peerId).toBe("peer_3");
    expect(msg.roomName).toBe("Ruta");
    expect(msg.participants).toEqual([
      { id: "peer_1", displayName: "Andrés", isHost: true, isSpeaking: false, isMuted: false, remote: false, web: false },
      { id: "peer_3", displayName: "Sofi", isHost: false, isSpeaking: false, isMuted: false, remote: true, web: true },
    ]);
  });

  it("AC6: peer_joined_web.json se lee con web: true", () => {
    const msg = decode(JSON.stringify(peerJoinedWeb));
    expect(msg?.type).toBe("peer_joined");
    if (msg?.type !== "peer_joined") return;
    expect(msg.participant).toMatchObject({ id: "peer_3", displayName: "Sofi", remote: true, web: true });
  });

  it("AC6: join_app.json no lleva client: la app no es un invitado web", () => {
    expect(joinApp).not.toHaveProperty("client");
    expect(joinWeb).toHaveProperty("client", "web");
  });
});

describe("AC6: lectura de mensajes", () => {
  it("AC6: un participante sin los campos aditivos toma los valores por defecto", () => {
    const msg = decode(
      JSON.stringify({ type: "peer_joined", participant: { id: "peer_2", displayName: "Ana" } }),
    );
    expect(msg).toEqual({
      type: "peer_joined",
      participant: { id: "peer_2", displayName: "Ana", isHost: false, isSpeaking: false, isMuted: false, remote: false, web: false },
    });
  });

  it("AC6: lee la nota del welcome solo si es un semitono válido", () => {
    const base = { type: "welcome", peerId: "peer_2", participants: [] };
    expect(decode(JSON.stringify({ ...base, note: 7 }))).toMatchObject({ note: 7 });
    expect(decode(JSON.stringify({ ...base, note: 30 }))).not.toHaveProperty("note");
    expect(decode(JSON.stringify({ ...base, note: null }))).not.toHaveProperty("note");
  });

  it("AC6: lee offer, answer, ice, talk_state, ping, pong, peer_left, rejected y room_closed", () => {
    expect(decode('{"type":"offer","from":"peer_1","to":"peer_3","sdp":"v=0"}')).toEqual({
      type: "offer", from: "peer_1", to: "peer_3", sdp: "v=0",
    });
    expect(decode('{"type":"answer","from":"peer_1","to":"peer_3","sdp":"v=0"}')?.type).toBe("answer");
    expect(
      decode('{"type":"ice","from":"peer_1","to":"peer_3","candidate":"candidate:1","sdpMid":"0","sdpMLineIndex":0}'),
    ).toEqual({ type: "ice", from: "peer_1", to: "peer_3", candidate: "candidate:1", sdpMid: "0", sdpMLineIndex: 0 });
    expect(decode('{"type":"talk_state","peerId":"peer_2","isSpeaking":false,"muted":true}')).toEqual({
      type: "talk_state", peerId: "peer_2", isSpeaking: false, muted: true,
    });
    expect(decode('{"type":"pong","timestamp":5}')).toEqual({ type: "pong", timestamp: 5 });
    expect(decode('{"type":"ping","timestamp":5}')).toEqual({ type: "ping", timestamp: 5 });
    expect(decode('{"type":"peer_left","peerId":"peer_2"}')).toEqual({ type: "peer_left", peerId: "peer_2" });
    expect(decode('{"type":"rejected","reason":"roomFull"}')).toEqual({ type: "rejected", reason: "roomFull" });
    expect(decode('{"type":"room_closed","reason":"host_left"}')).toEqual({ type: "room_closed", reason: "host_left" });
  });

  it("AC6: el sobre host_lost de la nube se reconoce", () => {
    expect(decode('{"t":"host_lost"}')).toEqual({ type: "host_lost" });
  });

  it("AC6: un mensaje inválido o de un tipo que el invitado no usa se descarta", () => {
    for (const text of [
      "no es json",
      "[]",
      "null",
      '{"type":"offer","from":"peer_1"}',
      '{"type":"talk_state","peerId":"peer_2"}',
      '{"type":"quick_message","peerId":"peer_2","kind":"ok"}',
      '{"type":"welcome","peerId":"peer_2","participants":[{"id":3}]}',
    ]) {
      expect(decode(text)).toBeNull();
    }
  });

  it("AC6: talk_state, ping, leave y la señal WebRTC se escriben como en la app", () => {
    expect(JSON.parse(encode({ type: "talk_state", peerId: "peer_3", isSpeaking: true }))).toEqual({
      type: "talk_state", peerId: "peer_3", isSpeaking: true,
    });
    expect(JSON.parse(encode({ type: "leave" }))).toEqual({ type: "leave" });
    expect(JSON.parse(encode({ type: "ping", timestamp: 9 }))).toEqual({ type: "ping", timestamp: 9 });
  });
});

/* ---------- Sesión de invitado con un socket y un reloj falsos ---------- */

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
  types(): unknown[] {
    return this.sent.map((m) => m.type);
  }
}

const ROOM_ID = "0123456789abcdef0123456789abcdef";
const WELCOME = {
  type: "welcome",
  peerId: "peer_3",
  roomName: "Ruta del domingo",
  note: 7,
  participants: [
    { id: "peer_1", displayName: "Andrés", isHost: true, remote: false },
    { id: "peer_2", displayName: "Ana", remote: true },
    { id: "peer_3", displayName: "Sofi", remote: true, web: true },
  ],
};

function setup() {
  const clock = new FakeClock();
  const sockets: FakeSocket[] = [];
  const session = new GuestSession({
    url: guestSocketUrl({ protocol: "https:", host: "frecu.example" }, ROOM_ID),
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
  return { clock, session, socket: sockets[0], sockets, events };
}

function joined() {
  const s = setup();
  s.socket.open();
  s.socket.receive(WELCOME);
  return s;
}

describe("AC1: entrar a la frecu", () => {
  it("AC1: abre el socket de invitado del mismo host (wss con https, ws con http)", () => {
    expect(guestSocketUrl({ protocol: "https:", host: "frecu.example" }, ROOM_ID)).toBe(
      `wss://frecu.example/rooms/${ROOM_ID}/guest`,
    );
    expect(guestSocketUrl({ protocol: "http:", host: "localhost:8787" }, ROOM_ID)).toBe(
      `ws://localhost:8787/rooms/${ROOM_ID}/guest`,
    );
    const { socket, session } = setup();
    expect(socket.url).toBe(`wss://frecu.example/rooms/${ROOM_ID}/guest`);
    expect(session.state.phase).toEqual({ kind: "connecting" });
  });

  it("AC1: al abrir envía el join web con nombre, código, versión y client", () => {
    const { socket } = setup();
    expect(socket.sent).toEqual([]);
    socket.open();
    expect(socket.sent).toEqual([joinWeb_("Sofi", "7788")]);
  });

  it("AC1: con welcome entra con su id, el nombre y la nota de la frecu y los participantes", () => {
    const { session, events } = joined();
    const st = session.state;
    expect(st.phase).toEqual({ kind: "joined" });
    expect(st.peerId).toBe("peer_3");
    expect(st.roomName).toBe("Ruta del domingo");
    expect(st.note).toBe(7);
    expect(st.participants.map((p) => p.displayName)).toEqual(["Andrés", "Ana", "Sofi"]);
    expect(st.participants.find((p) => p.isHost)?.displayName).toBe("Andrés");
    expect(events).toContainEqual({ type: "welcome", others: ["peer_1", "peer_2"] });
  });

  it("AC1: ignora lo que llega antes del welcome salvo el rechazo", () => {
    const { socket, session, events } = setup();
    socket.open();
    socket.receive({ type: "offer", from: "peer_1", to: "peer_3", sdp: "v=0" });
    socket.receive({ type: "peer_joined", participant: { id: "peer_9", displayName: "X" } });
    expect(events.filter((e) => e.type !== "state")).toEqual([]);
    expect(session.state.participants).toEqual([]);
  });
});

describe("AC2: malla, participantes y latido", () => {
  it("AC2: pasa a la malla las offer, answer e ice dirigidas a él", () => {
    const { socket, events } = joined();
    const offer = { type: "offer", from: "peer_4", to: "peer_3", sdp: "v=0" };
    const ice = { type: "ice", from: "peer_1", to: "peer_3", candidate: "c", sdpMid: "0", sdpMLineIndex: 0 };
    socket.receive(offer);
    socket.receive(ice);
    socket.receive({ type: "answer", from: "peer_1", to: "peer_9", sdp: "v=0" });
    expect(events.filter((e) => e.type === "signal")).toEqual([
      { type: "signal", message: offer },
      { type: "signal", message: ice },
    ]);
  });

  it("AC2: peer_joined suma a la persona y peer_left la quita", () => {
    const { socket, session, events } = joined();
    socket.receive({ type: "peer_joined", participant: { id: "peer_4", displayName: "Leo", remote: true } });
    expect(session.state.participants.map((p) => p.id)).toEqual(["peer_1", "peer_2", "peer_3", "peer_4"]);
    expect(events).toContainEqual({ type: "peer_joined", peerId: "peer_4" });
    socket.receive({ type: "peer_left", peerId: "peer_2" });
    expect(session.state.participants.map((p) => p.id)).toEqual(["peer_1", "peer_3", "peer_4"]);
    expect(events).toContainEqual({ type: "peer_left", peerId: "peer_2" });
  });

  it("AC2: talk_state marca quién habla y quién se silenció", () => {
    const { socket, session } = joined();
    socket.receive({ type: "talk_state", peerId: "peer_2", isSpeaking: true });
    expect(session.state.participants[1]).toMatchObject({ isSpeaking: true, isMuted: false });
    socket.receive({ type: "talk_state", peerId: "peer_2", isSpeaking: false, muted: true });
    expect(session.state.participants[1]).toMatchObject({ isSpeaking: false, isMuted: true });
    socket.receive({ type: "talk_state", peerId: "peer_2", isSpeaking: false });
    expect(session.state.participants[1]).toMatchObject({ isMuted: false });
  });

  it("AC2: envía ping cada 5 s", () => {
    const { socket, clock } = joined();
    socket.sent = [];
    clock.advance(5_000);
    expect(socket.sent).toEqual([{ type: "ping", timestamp: clock.now() }]);
    socket.receive({ type: "pong", timestamp: clock.now() });
    clock.advance(5_000);
    expect(socket.types()).toEqual(["ping", "ping"]);
  });

  it("AC2: 15 s sin ningún mensaje del anfitrión cuentan como caída", () => {
    const { socket, session, clock } = joined();
    clock.advance(10_000);
    socket.receive({ type: "pong", timestamp: 1 });
    clock.advance(14_000);
    expect(session.state.phase.kind).toBe("joined");
    clock.advance(2_000);
    expect(session.state.phase).toEqual({ kind: "offAir" });
    expect(socket.closed).toBe(true);
  });

  it("AC6: ya dentro prueba el beat; con beat_ack manda beat cada 5 s y ping cada 30 s", () => {
    expect(BEAT).toBe('{"type":"beat"}');
    expect(BEAT_ACK).toBe('{"type":"beat_ack"}');
    const { socket, clock } = joined();
    expect(socket.types()).toEqual(["join", "beat"]);
    socket.receive(BEAT_ACK);
    socket.sent = [];
    for (let i = 0; i < 6; i++) {
      clock.advance(5_000);
      socket.receive(BEAT_ACK);
    }
    expect(socket.types()).toEqual(["beat", "beat", "beat", "beat", "beat", "beat", "ping"]);
  });

  it("AC6: sin beat_ack (Worker anterior) sigue con ping cada 5 s y sin beat", () => {
    const { socket, clock } = joined();
    socket.sent = [];
    clock.advance(5_000);
    socket.receive({ type: "pong", timestamp: 1 });
    clock.advance(5_000);
    expect(socket.types()).toEqual(["ping", "ping"]);
  });

  it("AC7: el beat_ack mantiene vivo el socket, pero 45 s sin el anfitrión cuentan como caída", () => {
    const { socket, session, clock } = joined();
    socket.receive(BEAT_ACK);
    for (let i = 0; i < 8; i++) {
      clock.advance(5_000);
      socket.receive(BEAT_ACK);
    }
    expect(session.state.phase.kind).toBe("joined");
    clock.advance(6_000);
    expect(session.state.phase).toEqual({ kind: "offAir" });
  });

  it("AC7: con beat_ack, 15 s sin ningún mensaje siguen contando como caída", () => {
    const { socket, session, clock } = joined();
    socket.receive(BEAT_ACK);
    clock.advance(14_000);
    expect(session.state.phase.kind).toBe("joined");
    clock.advance(2_000);
    expect(session.state.phase).toEqual({ kind: "offAir" });
  });

  it("AC7: el pong del ping de 30 s mantiene al anfitrión vivo", () => {
    const { socket, session, clock } = joined();
    socket.receive(BEAT_ACK);
    for (let i = 0; i < 24; i++) {
      clock.advance(5_000);
      socket.receive(BEAT_ACK);
      if (socket.sent.at(-1)?.type === "ping") socket.receive({ type: "pong", timestamp: 1 });
    }
    expect(session.state.phase.kind).toBe("joined");
  });

  it("AC2: send solo escribe mientras está en la frecu", () => {
    const { socket, session } = joined();
    socket.sent = [];
    session.send({ type: "talk_state", peerId: "peer_3", isSpeaking: true });
    expect(socket.sent).toEqual([{ type: "talk_state", peerId: "peer_3", isSpeaking: true }]);
    session.leave();
    session.send({ type: "talk_state", peerId: "peer_3", isSpeaking: false });
    expect(socket.types()).toEqual(["talk_state", "leave"]);
  });
});

describe("AC4: rechazos y fuera del aire", () => {
  it("AC4: rejected termina con su motivo y el cierre del socket no lo cambia", () => {
    for (const reason of ["invalidAccessCode", "roomFull", "versionMismatch"]) {
      const { socket, session } = setup();
      socket.open();
      socket.receive({ type: "rejected", reason });
      socket.drop();
      expect(session.state.phase).toEqual({ kind: "rejected", reason });
      expect(socket.closed).toBe(true);
    }
  });

  it("AC4: un socket que se cierra sin abrir (404 o 503) es fuera del aire", () => {
    const { socket, session } = setup();
    socket.drop();
    expect(session.state.phase).toEqual({ kind: "offAir" });
  });

  it("AC4: un socket que no abre en 5 s es fuera del aire", () => {
    const { socket, session, clock } = setup();
    clock.advance(4_999);
    expect(session.state.phase.kind).toBe("connecting");
    clock.advance(1);
    expect(session.state.phase).toEqual({ kind: "offAir" });
    expect(socket.closed).toBe(true);
  });

  it("AC4: caerse después del welcome sin room_closed, o host_lost, es fuera del aire", () => {
    const a = joined();
    a.socket.drop();
    expect(a.session.state.phase).toEqual({ kind: "offAir" });
    const b = joined();
    b.socket.receive({ t: "host_lost" });
    expect(b.session.state.phase).toEqual({ kind: "offAir" });
    expect(b.socket.closed).toBe(true);
  });

  it("AC4: tras terminar no hay más latidos ni avisos", () => {
    const { socket, clock, events } = joined();
    socket.drop();
    const n = events.length;
    socket.sent = [];
    clock.advance(60_000);
    socket.receive({ type: "peer_left", peerId: "peer_2" });
    expect(socket.sent).toEqual([]);
    expect(events.length).toBe(n);
  });
});

describe("AC5: salir y fin de la transmisión", () => {
  it("AC5: leave envía leave, cierra el socket y termina en left", () => {
    const { socket, session } = joined();
    socket.sent = [];
    session.leave();
    expect(socket.sent).toEqual([{ type: "leave" }]);
    expect(socket.closed).toBe(true);
    expect(session.state.phase).toEqual({ kind: "left" });
  });

  it("AC5: room_closed termina con la duración desde el welcome y el máximo de personas", () => {
    const { socket, session, clock } = joined();
    socket.receive({ type: "peer_joined", participant: { id: "peer_4", displayName: "Leo" } });
    socket.receive({ type: "peer_left", peerId: "peer_4" });
    socket.receive({ type: "peer_left", peerId: "peer_2" });
    for (let i = 0; i < 25; i++) {
      clock.advance(5_000);
      socket.receive({ type: "pong", timestamp: clock.now() });
    }
    clock.advance(2_000);
    socket.receive({ type: "room_closed", reason: "host_left" });
    expect(session.state.phase).toEqual({ kind: "closed", reason: "host_left", durationMs: 127_000, people: 4 });
    expect(socket.closed).toBe(true);
  });

  it("AC5: la duración se escribe como en la app", () => {
    expect(formatDuration(0)).toBe("00:00");
    expect(formatDuration(65_400)).toBe("01:05");
    expect(formatDuration(42 * 60_000 + 17_000)).toBe("42:17");
    expect(formatDuration(3_600_000 + 5 * 60_000 + 9_000)).toBe("1:05:09");
  });
});

function joinWeb_(displayName: string, accessCode: string) {
  return { ...joinWeb, displayName, accessCode };
}

/* ---------- Hablar: PTT, micrófono abierto y silencio ---------- */

function talkSetup(o: { track?: boolean } = {}) {
  const clock = new FakeClock();
  const track = { enabled: true, stop: () => undefined };
  const sent: TalkStateMessage[] = [];
  let changes = 0;
  const talk = new Talk({
    peerId: "peer_3",
    track: o.track === false ? null : track,
    send: (m) => sent.push(m),
    clock,
    onChange: () => changes++,
  });
  return { talk, track, sent, clock, changes: () => changes };
}

describe("AC3: hablar con PTT y micrófono abierto", () => {
  it("AC3: empieza en PTT sin transmitir", () => {
    const { talk, track, sent } = talkSetup();
    expect(talk.state).toMatchObject({ mode: "ptt", transmitting: false, muted: false, available: true });
    expect(track.enabled).toBe(false);
    expect(sent).toEqual([]);
  });

  it("AC3: en PTT transmite solo mientras se mantiene y avisa con talk_state", () => {
    const { talk, track, sent, clock } = talkSetup();
    talk.press();
    expect(track.enabled).toBe(true);
    expect(talk.state).toMatchObject({ transmitting: true, since: clock.now() });
    talk.press();
    clock.advance(4_000);
    talk.release();
    talk.release();
    expect(track.enabled).toBe(false);
    expect(talk.state.transmitting).toBe(false);
    expect(sent).toEqual([
      { type: "talk_state", peerId: "peer_3", isSpeaking: true },
      { type: "talk_state", peerId: "peer_3", isSpeaking: false },
    ]);
  });

  it("AC3: en Abierto transmite siempre; tocar silencia y vuelve a abrir", () => {
    const { talk, track, sent } = talkSetup();
    talk.setMode("open");
    expect(track.enabled).toBe(true);
    expect(talk.state).toMatchObject({ mode: "open", transmitting: true, muted: false });
    talk.tap();
    expect(track.enabled).toBe(false);
    expect(talk.state).toMatchObject({ transmitting: false, muted: true });
    talk.tap();
    expect(track.enabled).toBe(true);
    expect(sent).toEqual([
      { type: "talk_state", peerId: "peer_3", isSpeaking: false },
      { type: "talk_state", peerId: "peer_3", isSpeaking: false, muted: true },
      { type: "talk_state", peerId: "peer_3", isSpeaking: false },
    ]);
  });

  it("AC3: en Abierto mantener el botón no hace nada y volver a PTT deja de transmitir", () => {
    const { talk, track, sent } = talkSetup();
    talk.setMode("open");
    talk.tap();
    talk.press();
    expect(track.enabled).toBe(false);
    talk.setMode("ptt");
    expect(track.enabled).toBe(false);
    expect(talk.state).toMatchObject({ mode: "ptt", muted: false, transmitting: false });
    expect(sent.at(-1)).toEqual({ type: "talk_state", peerId: "peer_3", isSpeaking: false });
    talk.setMode("ptt");
    expect(sent.length).toBe(3);
  });

  it("AC3: soltar al cambiar a Abierto mientras se mantiene", () => {
    const { talk, sent } = talkSetup();
    talk.press();
    talk.setMode("open");
    talk.release();
    expect(talk.state).toMatchObject({ mode: "open", transmitting: true });
    expect(sent.map((m) => m.isSpeaking)).toEqual([true, false]);
  });

  it("AC3: reenvía su estado cuando entra alguien", () => {
    const { talk, sent } = talkSetup();
    talk.announce();
    talk.press();
    talk.announce();
    talk.release();
    talk.setMode("open");
    talk.tap();
    talk.announce();
    expect(sent).toEqual([
      { type: "talk_state", peerId: "peer_3", isSpeaking: false },
      { type: "talk_state", peerId: "peer_3", isSpeaking: true },
      { type: "talk_state", peerId: "peer_3", isSpeaking: true },
      { type: "talk_state", peerId: "peer_3", isSpeaking: false },
      { type: "talk_state", peerId: "peer_3", isSpeaking: false },
      { type: "talk_state", peerId: "peer_3", isSpeaking: false, muted: true },
      { type: "talk_state", peerId: "peer_3", isSpeaking: false, muted: true },
    ]);
  });

  it("AC3: sin micrófono no transmite ni cambia de modo", () => {
    const { talk, sent } = talkSetup({ track: false });
    expect(talk.state.available).toBe(false);
    talk.press();
    talk.setMode("open");
    talk.tap();
    expect(talk.state).toMatchObject({ mode: "ptt", transmitting: false });
    expect(sent).toEqual([]);
  });

  it("AC3: avisa a la vista en cada cambio", () => {
    const { talk, changes } = talkSetup();
    talk.press();
    talk.release();
    talk.setMode("open");
    expect(changes()).toBe(3);
  });
});

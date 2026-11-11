import { describe, expect, it } from "vitest";
import { shareLink } from "../guest/invite";
import { ISLAND_EVENT_MS, Messages, PRESETS, SOS_REMIND_MS, VIBRATION } from "../guest/messages";
import { decode, decodeRelay, encode, type QuickMessage } from "../guest/protocol";
import { GuestSession, type Clock, type GuestSocket, type SessionEvent, type SocketEvents } from "../guest/session";

/* ---------- Protocolo de mensajes rápidos y audio compartido ---------- */

describe("AC1, AC2, AC4: mensajes rápidos y audio compartido en el protocolo", () => {
  it("AC2: quick_message se lee con su peerId y su kind; un kind desconocido se descarta", () => {
    expect(decodeRelay('{"type":"quick_message","peerId":"peer_2","kind":"stop"}')).toEqual({
      type: "quick_message",
      peerId: "peer_2",
      kind: "stop",
    });
    expect(decodeRelay('{"type":"quick_message","peerId":"peer_2","kind":"sos"}')).toMatchObject({ kind: "sos" });
    for (const text of [
      '{"type":"quick_message","peerId":"peer_2","kind":"party"}',
      '{"type":"quick_message","kind":"ok"}',
      '{"type":"talk_state","peerId":"peer_2","isSpeaking":true}',
      "no es json",
    ]) {
      expect(decodeRelay(text)).toBeNull();
    }
  });

  it("AC1: quick_message se escribe como en la app", () => {
    expect(JSON.parse(encode({ type: "quick_message", peerId: "peer_3", kind: "fuel" }))).toEqual({
      type: "quick_message",
      peerId: "peer_3",
      kind: "fuel",
    });
  });

  it("AC4: share_audio, share_offer, share_answer y share_ice se leen como en la app", () => {
    expect(decodeRelay('{"type":"share_audio","peerId":"peer_1","active":true}')).toEqual({
      type: "share_audio",
      peerId: "peer_1",
      active: true,
    });
    expect(decodeRelay('{"type":"share_offer","from":"peer_1","to":"peer_3","sdp":"v=0"}')).toEqual({
      type: "share_offer",
      from: "peer_1",
      to: "peer_3",
      sdp: "v=0",
    });
    expect(decodeRelay('{"type":"share_answer","from":"peer_1","to":"peer_3","sdp":"v=0"}')).toMatchObject({
      type: "share_answer",
    });
    expect(
      decodeRelay('{"type":"share_ice","from":"peer_1","to":"peer_3","candidate":"candidate:1","sdpMid":"0","sdpMLineIndex":0}'),
    ).toEqual({ type: "share_ice", from: "peer_1", to: "peer_3", candidate: "candidate:1", sdpMid: "0", sdpMLineIndex: 0 });
    expect(decodeRelay('{"type":"share_audio","peerId":"peer_1"}')).toBeNull();
    expect(decodeRelay('{"type":"share_offer","from":"peer_1","to":"peer_3"}')).toBeNull();
    // La voz sigue en sus propios tipos: nadie confunde los enlaces.
    expect(decode('{"type":"share_offer","from":"peer_1","to":"peer_3","sdp":"v=0"}')).toBeNull();
  });

  it("AC4: share_answer y share_ice se escriben como en la app", () => {
    expect(JSON.parse(encode({ type: "share_answer", from: "peer_3", to: "peer_1", sdp: "v=0" }))).toEqual({
      type: "share_answer",
      from: "peer_3",
      to: "peer_1",
      sdp: "v=0",
    });
    expect(
      JSON.parse(encode({ type: "share_ice", from: "peer_3", to: "peer_1", candidate: "c", sdpMid: "0", sdpMLineIndex: 0 })),
    ).toEqual({ type: "share_ice", from: "peer_3", to: "peer_1", candidate: "c", sdpMid: "0", sdpMLineIndex: 0 });
  });
});

/* ---------- La sesión los pasa tal cual una vez en la sala ---------- */

const manualClock: Clock = {
  now: () => 0,
  setTimeout: () => 0,
  clearTimeout: () => undefined,
  setInterval: () => 0,
  clearInterval: () => undefined,
};

function joinedSession(): { session: GuestSession; events: SessionEvent[]; receive(msg: unknown): void } {
  const box: { on?: SocketEvents } = {};
  const socket: GuestSocket = { send: () => undefined, close: () => undefined };
  const session = new GuestSession({
    url: "wss://frecu.test/rooms/r/guest",
    name: "Bea",
    code: "123456",
    clock: manualClock,
    openSocket: (_url, events) => {
      box.on = events;
      return socket;
    },
  });
  const events: SessionEvent[] = [];
  session.subscribe((e) => events.push(e));
  session.start();
  const receive = (msg: unknown) => box.on?.message(JSON.stringify(msg));
  box.on?.open();
  return { session, events, receive };
}

describe("AC2, AC4: la sesión pasa los mensajes rápidos y el audio compartido", () => {
  it("AC2: antes del welcome se ignoran; en la sala salen en un aviso relay", () => {
    const { events, receive } = joinedSession();
    receive({ type: "quick_message", peerId: "peer_1", kind: "ok" });
    expect(events.filter((e) => e.type === "relay")).toEqual([]);

    receive({
      type: "welcome",
      peerId: "peer_3",
      participants: [
        { id: "peer_1", displayName: "Andrés", isHost: true },
        { id: "peer_3", displayName: "Bea" },
      ],
    });
    receive({ type: "quick_message", peerId: "peer_1", kind: "ok" });
    receive({ type: "share_audio", peerId: "peer_1", active: true });
    receive({ type: "quick_message", peerId: "peer_1", kind: "party" });
    expect(events.filter((e) => e.type === "relay")).toEqual([
      { type: "relay", message: { type: "quick_message", peerId: "peer_1", kind: "ok" } },
      { type: "relay", message: { type: "share_audio", peerId: "peer_1", active: true } },
    ]);
  });
});

/* ---------- Mensajes rápidos y SOS sin DOM ---------- */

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
  get pending(): number {
    return this.timers.size;
  }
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

const NAMES: Record<string, string> = { peer_1: "Andrés", peer_2: "Ana", peer_4: "Leo", peer_3: "Bea" };

function messages() {
  const clock = new FakeClock();
  const sent: QuickMessage[] = [];
  const vibrations: (readonly number[])[] = [];
  let changes = 0;
  const m = new Messages({
    peerId: "peer_3",
    send: (msg) => sent.push(msg),
    nameOf: (id) => NAMES[id],
    vibrate: (pattern) => vibrations.push(pattern),
    onChange: () => changes++,
    clock,
  });
  return { m, clock, sent, vibrations, changes: () => changes };
}

describe("AC1: enviar un mensaje rápido", () => {
  it("AC1: la hoja ofrece los cuatro mensajes de la app, sin SOS", () => {
    expect(PRESETS).toEqual(["behind", "stop", "fuel", "ok"]);
  });

  it("AC1: envía quick_message con su peerId y su kind, y la isla dice «Enviado» durante 2,6 s", () => {
    const { m, clock, sent, vibrations } = messages();
    m.send("stop");
    expect(sent).toEqual([{ type: "quick_message", peerId: "peer_3", kind: "stop" }]);
    expect(m.event).toEqual({ kind: "sent", message: "stop" });
    expect(vibrations).toEqual([VIBRATION.tick]);
    clock.advance(ISLAND_EVENT_MS - 1);
    expect(m.event).not.toBeNull();
    clock.advance(1);
    expect(m.event).toBeNull();
  });

  it("AC1: el navegador no envía SOS", () => {
    const { m, sent } = messages();
    m.send("sos");
    expect(sent).toEqual([]);
    expect(m.event).toBeNull();
  });
});

describe("AC2: recibir un mensaje rápido", () => {
  it("AC2: la isla dice quién y qué durante 2,6 s y vibra", () => {
    const { m, clock, vibrations, changes } = messages();
    m.receive({ type: "quick_message", peerId: "peer_2", kind: "fuel" });
    expect(m.event).toEqual({ kind: "received", peerId: "peer_2", name: "Ana", message: "fuel" });
    expect(vibrations).toEqual([VIBRATION.talk]);
    expect(changes()).toBe(1);
    clock.advance(ISLAND_EVENT_MS);
    expect(m.event).toBeNull();
    expect(changes()).toBe(2);
  });

  it("AC2: otro mensaje reemplaza al anterior y vuelve a contar los 2,6 s", () => {
    const { m, clock } = messages();
    m.receive({ type: "quick_message", peerId: "peer_2", kind: "fuel" });
    clock.advance(2_000);
    m.receive({ type: "quick_message", peerId: "peer_4", kind: "onMyWay" });
    clock.advance(2_000);
    expect(m.event).toEqual({ kind: "received", peerId: "peer_4", name: "Leo", message: "onMyWay" });
    clock.advance(600);
    expect(m.event).toBeNull();
  });

  it("AC2: de alguien que no está en la frecu, o el propio, se ignora", () => {
    const { m, vibrations } = messages();
    m.receive({ type: "quick_message", peerId: "peer_9", kind: "ok" });
    m.receive({ type: "quick_message", peerId: "peer_3", kind: "ok" });
    expect(m.event).toBeNull();
    expect(vibrations).toEqual([]);
  });
});

describe("AC3: SOS recibido", () => {
  it("AC3: un SOS por persona, el más antiguo primero, vibra al llegar y cada 5 s mientras quede uno", () => {
    const { m, clock, vibrations } = messages();
    m.receive({ type: "quick_message", peerId: "peer_2", kind: "sos" });
    m.receive({ type: "quick_message", peerId: "peer_4", kind: "sos" });
    m.receive({ type: "quick_message", peerId: "peer_2", kind: "sos" });
    expect(m.alerts).toEqual([
      { peerId: "peer_2", name: "Ana" },
      { peerId: "peer_4", name: "Leo" },
    ]);
    expect(m.event).toBeNull();
    expect(vibrations).toEqual([VIBRATION.sos, VIBRATION.sos]);
    clock.advance(SOS_REMIND_MS);
    expect(vibrations).toHaveLength(3);

    m.dismiss("peer_2");
    m.dismiss("peer_4");
    expect(m.alerts).toEqual([]);
    clock.advance(SOS_REMIND_MS * 3);
    expect(vibrations).toHaveLength(3);
  });

  it("AC3: «Voy en camino» la cierra y envía onMyWay; «Entendido» solo la cierra", () => {
    const { m, sent } = messages();
    m.receive({ type: "quick_message", peerId: "peer_2", kind: "sos" });
    m.receive({ type: "quick_message", peerId: "peer_4", kind: "sos" });
    m.dismiss("peer_2", true);
    expect(sent).toEqual([{ type: "quick_message", peerId: "peer_3", kind: "onMyWay" }]);
    expect(m.alerts).toEqual([{ peerId: "peer_4", name: "Leo" }]);
    m.dismiss("peer_4");
    expect(sent).toHaveLength(1);
    expect(m.alerts).toEqual([]);
  });

  it("AC3: al terminar la sala se olvidan y no vuelve a vibrar", () => {
    const { m, clock, vibrations } = messages();
    m.receive({ type: "quick_message", peerId: "peer_2", kind: "sos" });
    m.receive({ type: "quick_message", peerId: "peer_4", kind: "ok" });
    m.dispose();
    expect(m.alerts).toEqual([]);
    expect(m.event).toBeNull();
    expect(clock.pending).toBe(0);
    clock.advance(SOS_REMIND_MS * 2);
    expect(vibrations).toHaveLength(2);
  });
});

/* ---------- «Compartir enlace» ---------- */

const URL_WITH_CODE = "https://frecu.test/j/0123456789abcdef0123456789abcdef#c=123456&n=7";

describe("AC6: «Compartir enlace»", () => {
  it("AC6: abre la hoja del sistema con la URL completa, fragmento incluido", async () => {
    const shared: unknown[] = [];
    const copied: string[] = [];
    const result = await shareLink(URL_WITH_CODE, {
      share: async (data) => void shared.push(data),
      copy: async (text) => (copied.push(text), true),
    });
    expect(result).toBe("shared");
    expect(shared).toEqual([{ url: URL_WITH_CODE }]);
    expect(copied).toEqual([]);
  });

  it("AC6: sin la hoja del sistema copia el enlace", async () => {
    const copied: string[] = [];
    const result = await shareLink(URL_WITH_CODE, { copy: async (text) => (copied.push(text), true) });
    expect(result).toBe("copied");
    expect(copied).toEqual([URL_WITH_CODE]);
  });

  it("AC6: si la hoja falla copia el enlace, pero si la cancela no hace nada", async () => {
    const copied: string[] = [];
    const copy = async (text: string) => (copied.push(text), true);
    const denied = Object.assign(new Error("no"), { name: "NotAllowedError" });
    const aborted = Object.assign(new Error("cancelada"), { name: "AbortError" });
    expect(await shareLink(URL_WITH_CODE, { share: () => Promise.reject(denied), copy })).toBe("copied");
    expect(await shareLink(URL_WITH_CODE, { share: () => Promise.reject(aborted), copy })).toBe("cancelled");
    expect(copied).toEqual([URL_WITH_CODE]);
  });

  it("AC6: si tampoco se puede copiar, lo dice", async () => {
    expect(await shareLink(URL_WITH_CODE, { copy: async () => false })).toBe("failed");
    expect(await shareLink(URL_WITH_CODE, { copy: () => Promise.reject(new Error("x")) })).toBe("failed");
  });
});

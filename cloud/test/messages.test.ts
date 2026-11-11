import { describe, expect, it } from "vitest";
import { decode, decodeRelay, encode } from "../guest/protocol";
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

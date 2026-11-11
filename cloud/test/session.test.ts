import { describe, expect, it } from "vitest";
import joinApp from "./fixtures/protocolo/join_app.json";
import joinWeb from "./fixtures/protocolo/join_web.json";
import peerJoinedWeb from "./fixtures/protocolo/peer_joined_web.json";
import welcomeWeb from "./fixtures/protocolo/welcome_web.json";
import { PROTOCOL_VERSION, decode, encode, joinMessage } from "../guest/protocol";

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

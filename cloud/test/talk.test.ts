import { describe, expect, it } from "vitest";
import type { TalkStateMessage } from "../guest/protocol";
import type { Clock } from "../guest/session";
import {
  MIC_METER_INTERVAL_MS,
  OPEN_MIC_HOLD_MS,
  OPEN_MIC_THRESHOLD_DB,
  Talk,
  VoiceActivityDetector,
  selfNodeLevelFn,
  syncPttTalk,
  voiceMeterLevel,
  type MicAnalyserLike,
  type MicAudioContextLike,
  type MicSourceLike,
  type PttLevelTarget,
  type TalkState,
} from "../guest/talk";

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
  activeTimers = () => this.timers.size;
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

class FakeAnalyser implements MicAnalyserLike {
  fftSize = 0;
  disconnected = 0;
  rms = 0;
  getFloatTimeDomainData?: (array: Float32Array) => void;

  constructor(byteOnly = false) {
    if (!byteOnly) {
      this.getFloatTimeDomainData = (array: Float32Array) => {
        array.fill(this.rms);
      };
    }
  }

  getByteTimeDomainData(array: Uint8Array): void {
    const val = Math.round(128 + this.rms * 127);
    array.fill(Math.max(0, Math.min(255, val)));
  }

  disconnect(): void {
    this.disconnected += 1;
  }
}

class FakeMicSource implements MicSourceLike {
  connectedTo: unknown[] = [];
  disconnected = 0;
  connect(dest: unknown): void {
    this.connectedTo.push(dest);
  }
  disconnect(): void {
    this.disconnected += 1;
  }
}

class FakeMicContext implements MicAudioContextLike {
  state = "suspended";
  resumeCalls = 0;
  closeCalls = 0;
  sources: FakeMicSource[] = [];
  analysers: FakeAnalyser[] = [];
  readonly streamSeen: unknown[] = [];

  constructor(private readonly byteOnly = false) {}

  resume(): Promise<void> {
    this.resumeCalls += 1;
    this.state = "running";
    return Promise.resolve();
  }

  close(): Promise<void> {
    this.closeCalls += 1;
    this.state = "closed";
    return Promise.resolve();
  }

  createAnalyser(): MicAnalyserLike {
    const analyser = new FakeAnalyser(this.byteOnly);
    this.analysers.push(analyser);
    return analyser;
  }

  createMediaStreamSource(stream: unknown): MicSourceLike {
    this.streamSeen.push(stream);
    const source = new FakeMicSource();
    this.sources.push(source);
    return source;
  }
}

function openTalkSetup(opts: { byteOnly?: boolean; withContext?: boolean; withStream?: boolean } = {}) {
  const clock = new FakeClock();
  const track = { enabled: true };
  const stream = opts.withStream === false ? null : { id: "mic-stream" };
  const sent: TalkStateMessage[] = [];
  const levels: number[] = [];
  const contexts: FakeMicContext[] = [];
  let changes = 0;
  const talk = new Talk({
    peerId: "peer_3",
    track,
    stream,
    createAudioContext:
      opts.withContext === false
        ? () => null
        : () => {
            const ctx = new FakeMicContext(opts.byteOnly);
            contexts.push(ctx);
            return ctx;
          },
    send: (m) => sent.push(m),
    onLevel: (l) => levels.push(l),
    onChange: () => changes++,
    clock,
  });
  return { talk, track, stream, sent, levels, contexts, clock, changes: () => changes };
}

/* ---------- Escala VU y VoiceActivityDetector ---------- */

describe("AC1: detector de actividad vocal y escala VU", () => {
  it("AC1: convierte amplitud lineal a la escala VU (−48 dBFS a 0 dBFS)", () => {
    expect(voiceMeterLevel(0)).toBe(0);
    expect(voiceMeterLevel(-0.1)).toBe(0);
    expect(voiceMeterLevel(Math.pow(10, -48 / 20))).toBeCloseTo(0, 4);
    expect(voiceMeterLevel(Math.pow(10, -36 / 20))).toBeCloseTo(0.25, 4);
    expect(voiceMeterLevel(Math.pow(10, -24 / 20))).toBeCloseTo(0.5, 4);
    expect(voiceMeterLevel(1)).toBe(1);
    expect(voiceMeterLevel(2)).toBe(1);
  });

  it("AC1: usa umbral −36 dBFS y retención de 400 ms como la app", () => {
    expect(OPEN_MIC_THRESHOLD_DB).toBe(-36);
    expect(OPEN_MIC_HOLD_MS).toBe(400);

    const clock = new FakeClock();
    const events: boolean[] = [];
    const vad = new VoiceActivityDetector({ onChanged: (a) => events.push(a), clock });

    // Ruido por debajo de -36 dBFS (~0.01585): no activa.
    vad.add(0.01);
    expect(vad.isActive).toBe(false);
    expect(events).toEqual([]);

    // Voz por encima del umbral: activa al instante.
    vad.add(0.05);
    expect(vad.isActive).toBe(true);
    expect(events).toEqual([true]);

    // Cae por debajo, pero a los 300 ms vuelve a superar: renueva el hold.
    vad.add(0.002);
    clock.advance(300);
    expect(vad.isActive).toBe(true);
    vad.add(0.04);
    vad.add(0.002);
    clock.advance(399);
    expect(vad.isActive).toBe(true);

    // Al cumplirse 400 ms sin voz sobre el umbral, se apaga.
    clock.advance(1);
    expect(vad.isActive).toBe(false);
    expect(events).toEqual([true, false]);

    // Si sigue sobre el umbral al vencer el timer, permanece activo.
    vad.add(0.1);
    clock.advance(600);
    expect(vad.isActive).toBe(true);
    expect(events).toEqual([true, false, true]);

    // reset() vuelve al silencio sin emitir callback.
    vad.reset();
    expect(vad.isActive).toBe(false);
    clock.advance(1_000);
    expect(events).toEqual([true, false, true]);
  });
});

/* ---------- Talk en micrófono abierto con AnalyserNode ---------- */

describe("AC1: Talk mide nivel real y emite talk_state en modo abierto", () => {
  it("AC1: en PTT no crea AudioContext y usa pressed para speaking", () => {
    const { talk, contexts, clock } = openTalkSetup();
    expect(contexts).toHaveLength(0);
    expect(talk.state.speaking).toBe(false);
    expect(talk.state.level).toBe(0);

    talk.press();
    expect(talk.state.speaking).toBe(true);
    clock.advance(200);
    expect(contexts).toHaveLength(0);
  });

  it("AC1: al pasar a open conecta AnalyserNode, mide RMS y emite talk_state isSpeaking true/false", () => {
    const { talk, stream, sent, levels, contexts, clock } = openTalkSetup();
    talk.setMode("open");
    expect(contexts).toHaveLength(1);
    const ctx = contexts[0];
    expect(ctx.resumeCalls).toBe(1);
    expect(ctx.streamSeen).toEqual([stream]);
    expect(ctx.sources[0].connectedTo).toEqual([ctx.analysers[0]]);
    expect(ctx.analysers[0].fftSize).toBeGreaterThanOrEqual(256);
    expect(sent).toEqual([{ type: "talk_state", peerId: "peer_3", isSpeaking: false }]);

    // Silencio / ruido de fondo (-50 dBFS): sigue isSpeaking=false.
    ctx.analysers[0].rms = Math.pow(10, -50 / 20);
    clock.advance(MIC_METER_INTERVAL_MS);
    expect(talk.state.speaking).toBe(false);
    expect(sent).toHaveLength(1);

    // Voz (-24 dBFS): emite isSpeaking=true y entrega nivel VU ~0.5.
    ctx.analysers[0].rms = Math.pow(10, -24 / 20);
    clock.advance(MIC_METER_INTERVAL_MS);
    expect(talk.state.speaking).toBe(true);
    expect(talk.state.level).toBeCloseTo(0.5, 2);
    expect(levels.at(-1)).toBeCloseTo(0.5, 2);
    expect(sent.at(-1)).toEqual({ type: "talk_state", peerId: "peer_3", isSpeaking: true });

    // Reenviar estado al entrar otro par mantiene isSpeaking=true.
    talk.announce();
    expect(sent.at(-1)).toEqual({ type: "talk_state", peerId: "peer_3", isSpeaking: true });

    // Baja a silencio: mantiene isSpeaking durante 400 ms y luego emite false.
    ctx.analysers[0].rms = 0;
    clock.advance(MIC_METER_INTERVAL_MS);
    expect(talk.state.level).toBe(0);
    expect(talk.state.speaking).toBe(true);

    clock.advance(OPEN_MIC_HOLD_MS - MIC_METER_INTERVAL_MS);
    expect(talk.state.speaking).toBe(false);
    expect(sent.at(-1)).toEqual({ type: "talk_state", peerId: "peer_3", isSpeaking: false });
  });

  it("AC1: funciona con respaldo getByteTimeDomainData si falta getFloatTimeDomainData", () => {
    const { talk, contexts, sent, clock } = openTalkSetup({ byteOnly: true });
    talk.setMode("open");
    const analyser = contexts[0].analysers[0];
    analyser.rms = 0.25; // ~ -12 dBFS -> VU ~0.75
    clock.advance(MIC_METER_INTERVAL_MS);
    expect(talk.state.speaking).toBe(true);
    expect(talk.state.level).toBeCloseTo(0.75, 1);
    expect(sent.at(-1)).toEqual({ type: "talk_state", peerId: "peer_3", isSpeaking: true });
  });

  it("AC1: limpia intervalo, nodos y AudioContext al silenciar, volver a PTT o cerrar (dispose)", () => {
    const { talk, contexts, sent, levels, clock } = openTalkSetup();
    talk.setMode("open");
    const ctx = contexts[0];
    const analyser = ctx.analysers[0];
    analyser.rms = 0.1;
    clock.advance(MIC_METER_INTERVAL_MS);
    expect(talk.state.speaking).toBe(true);

    // Silenciar (tap) desconecta fuente, detiene timer, reinicia VAD y nivel a 0.
    talk.tap();
    expect(talk.state.muted).toBe(true);
    expect(talk.state.speaking).toBe(false);
    expect(talk.state.level).toBe(0);
    expect(levels.at(-1)).toBe(0);
    expect(sent.at(-1)).toEqual({ type: "talk_state", peerId: "peer_3", isSpeaking: false, muted: true });
    expect(ctx.sources[0].disconnected).toBe(1);
    expect(clock.activeTimers()).toBe(0);

    // Al volver a abrir (tap) reconecta sin crear otro AudioContext.
    talk.tap();
    expect(contexts).toHaveLength(1);
    expect(ctx.sources).toHaveLength(2);
    expect(ctx.analysers).toHaveLength(2);
    ctx.analysers[1].rms = 0.1;
    clock.advance(MIC_METER_INTERVAL_MS);
    expect(talk.state.speaking).toBe(true);

    // Al cambiar a PTT desconecta y limpia timer.
    talk.setMode("ptt");
    expect(talk.state.speaking).toBe(false);
    expect(talk.state.level).toBe(0);
    expect(clock.activeTimers()).toBe(0);
    expect(ctx.sources[1].disconnected).toBe(1);

    // Al volver a open y luego dispose() (cambio de pista o salida), cierra AudioContext.
    talk.setMode("open");
    talk.dispose();
    expect(clock.activeTimers()).toBe(0);
    expect(ctx.closeCalls).toBe(1);
    expect(talk.state.level).toBe(0);
    const sentBefore = sent.length;
    const levelsBefore = levels.length;
    clock.advance(500);
    expect(sent).toHaveLength(sentBefore);
    expect(levels).toHaveLength(levelsBefore);
  });

  it("AC1: sin AudioContext o sin stream no falla y mantiene isSpeaking=false en open", () => {
    const noCtx = openTalkSetup({ withContext: false });
    noCtx.talk.setMode("open");
    noCtx.clock.advance(500);
    expect(noCtx.talk.state.speaking).toBe(false);
    expect(noCtx.talk.state.level).toBe(0);
    noCtx.talk.dispose();

    const noStream = openTalkSetup({ withStream: false });
    noStream.talk.setMode("open");
    noStream.clock.advance(500);
    expect(noStream.talk.state.speaking).toBe(false);
    expect(noStream.contexts).toHaveLength(0);
    noStream.talk.dispose();
  });
});

/* ---------- Nivel real en UI: ptt.level y nodo propio en la malla ---------- */

function makePtt(): PttLevelTarget {
  return { mode: "ptt", dis: true, tx: false, muted: false, level: 0, levelFn: null };
}

const synthetic = () => 0.88;

describe("AC1: syncPttTalk y selfNodeLevelFn pasan el nivel real a ptt.level y al nodo propio", () => {
  it("AC1: en abierto sin voz, ptt.level refleja el nivel real (levelFn null) y el nodo propio no anima", () => {
    const ptt = makePtt();
    const talk: TalkState = {
      mode: "open",
      transmitting: true,
      muted: false,
      available: true,
      since: null,
      speaking: false,
      level: 0.12,
    };

    syncPttTalk(ptt, talk, true, talk.level, synthetic);
    expect(ptt.mode).toBe("open");
    expect(ptt.tx).toBe(true);
    expect(ptt.dis).toBe(false);
    expect(ptt.levelFn).toBeNull();
    expect(ptt.level).toBeCloseTo(0.12, 4);

    const nodeFn = selfNodeLevelFn(talk, () => 0.12, synthetic);
    expect(nodeFn).toBeNull();
  });

  it("AC1: en abierto con voz, el nodo propio usa el nivel real en vivo y al silenciar vuelve a 0", () => {
    const ptt = makePtt();
    let liveLevel = 0.45;
    const talk: TalkState = {
      mode: "open",
      transmitting: true,
      muted: false,
      available: true,
      since: null,
      speaking: true,
      level: liveLevel,
    };

    syncPttTalk(ptt, talk, true, liveLevel, synthetic);
    expect(ptt.levelFn).toBeNull();
    expect(ptt.level).toBeCloseTo(0.45, 4);

    const nodeFn = selfNodeLevelFn(talk, () => liveLevel, synthetic);
    expect(nodeFn).not.toBeNull();
    expect(nodeFn?.(10)).toBeCloseTo(0.45, 4);

    // El nivel vivo cambia sin recrear la función del nodo.
    liveLevel = 0.72;
    expect(nodeFn?.(11)).toBeCloseTo(0.72, 4);

    // Recorta valores fuera de 0..1.
    syncPttTalk(ptt, talk, true, 1.5, synthetic);
    expect(ptt.level).toBe(1);
    syncPttTalk(ptt, talk, true, -0.3, synthetic);
    expect(ptt.level).toBe(0);

    // Al silenciar en abierto, ptt.level vuelve a 0 y el nodo propio se apaga.
    const muted: TalkState = { ...talk, transmitting: false, muted: true, speaking: false, level: 0 };
    syncPttTalk(ptt, muted, true, 0.5, synthetic);
    expect(ptt.level).toBe(0);
    expect(ptt.muted).toBe(true);
    expect(selfNodeLevelFn(muted, () => 0.5, synthetic)).toBeNull();
  });

  it("AC1: en PTT mantiene syntheticLevel cuando transmite y 0 cuando no", () => {
    const ptt = makePtt();
    const talkTx: TalkState = {
      mode: "ptt",
      transmitting: true,
      muted: false,
      available: true,
      since: 1000,
      speaking: true,
      level: 0,
    };

    syncPttTalk(ptt, talkTx, true, 0.5, synthetic);
    expect(ptt.level).toBe(0);
    expect(ptt.levelFn).toBe(synthetic);
    expect(selfNodeLevelFn(talkTx, () => 0.5, synthetic)).toBe(synthetic);

    const talkIdle: TalkState = { ...talkTx, transmitting: false, since: null, speaking: false };
    syncPttTalk(ptt, talkIdle, true, 0.5, synthetic);
    expect(ptt.levelFn).toBeNull();
    expect(selfNodeLevelFn(talkIdle, () => 0.5, synthetic)).toBeNull();
  });
});

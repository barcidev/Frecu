/**
 * El diagnóstico de la llamada (`?diag=1`, ver `diag.ts`): eventos de la
 * sesión, fase, socket y latido, `/turn` y el muestreo de los enlaces cada
 * 10 s (cada 2 s mientras alguien habla). Apagado no hace nada.
 */

import { DIAG_SNAPSHOT_MS, DIAG_SPEAKING_MS, DiagPeers, diag, shortId, type DiagPeer } from "./diag";
import type { LinkState } from "./mesh";
import type { GuestSocket, Phase, SessionEvent, SessionState, SocketEvents } from "./session";
import type { TalkState } from "./talk";

/** Lo que el diagnóstico lee de la llamada. */
export interface CallDiagSource {
  state(): SessionState;
  talk(): TalkState | null;
  links: Map<string, LinkState>;
  /** `live`, `ended` o `none`. */
  mic(): string;
  speaking(): boolean;
}

/** El latido del socket: enviados y hora de las últimas respuestas. */
const socketDiag = { beats: 0, pings: 0, beatAckAt: 0, pongAt: 0, messageAt: 0 };

export class CallDiag {
  private readonly peers = new DiagPeers();
  private timer = 0;
  private phase = "";

  constructor(private readonly src: CallDiagSource) {}

  start(): void {
    if (diag.enabled) this.loop();
  }

  stop(phase: Phase): void {
    clearTimeout(this.timer);
    this.timer = 0;
    diag.event("end", { phase: phase.kind, reason: "reason" in phase ? phase.reason : undefined });
  }

  /** Sigue un `RTCPeerConnection` nuevo (`mesh` o `share`) y lo devuelve. */
  track<T>(kind: string, pc: T): T {
    if (diag.enabled) this.peers.track(kind, pc as unknown as DiagPeer);
    return pc;
  }

  /** Un evento de la sesión en su línea, sin nombres ni candidatos. */
  event(e: SessionEvent): void {
    if (!diag.enabled || e.type === "state") return;
    if (e.type === "welcome") diag.event("welcome", { self: shortId(this.src.state().peerId), others: e.others.length });
    else if (e.type === "peer_joined" || e.type === "peer_left") diag.event(e.type, { peer: shortId(e.peerId) });
    else if (e.type === "rejoined") diag.event("rejoined", { sameId: e.sameId, others: e.others.length, gone: e.gone.length });
    else if (e.type === "signal") {
      if (e.message.type !== "ice") diag.event("signal", { type: e.message.type });
    } else if (e.type === "relay") diag.event("relay", { type: e.message.type });
    else diag.event(e.type);
  }

  /** La fase y la reconexión, cada vez que cambian. */
  state(): void {
    if (!diag.enabled) return;
    const st = this.src.state();
    const phase = `${st.phase.kind}${st.reconnecting ? "+reconnecting" : ""}`;
    if (phase === this.phase) return;
    this.phase = phase;
    const reason = "reason" in st.phase ? st.phase.reason : undefined;
    diag.event("phase", { phase, reason, people: st.participants.length });
  }

  /** Una foto cada 10 s, o cada 2 s mientras alguien habla. */
  private loop(): void {
    this.snapshot();
    void this.peers.snapshot();
    const every = this.src.speaking() ? DIAG_SPEAKING_MS : DIAG_SNAPSHOT_MS;
    this.timer = window.setTimeout(() => this.loop(), every);
  }

  private snapshot(): void {
    const st = this.src.state();
    const talk = this.src.talk();
    const conn = (navigator as { connection?: { effectiveType?: string; type?: string; downlink?: number; rtt?: number } }).connection;
    const now = Date.now();
    const ago = (at: number) => (at ? now - at : undefined);
    diag.event("snap", {
      phase: st.phase.kind,
      reconnecting: st.reconnecting,
      self: shortId(st.peerId),
      people: st.participants.length,
      speaking: st.participants.filter((p) => p.isSpeaking).map((p) => shortId(p.id)),
      selfTalk: talk?.speaking,
      mode: talk?.mode,
      links: [...this.src.links].map(([id, link]) => `${shortId(id)}:${link}`),
      beats: socketDiag.beats,
      pings: socketDiag.pings,
      beatAckAgoMs: ago(socketDiag.beatAckAt),
      pongAgoMs: ago(socketDiag.pongAt),
      msgAgoMs: ago(socketDiag.messageAt),
      vis: document.visibilityState,
      online: navigator.onLine,
      net: conn ? { type: conn.type, eff: conn.effectiveType, down: conn.downlink, rtt: conn.rtt } : undefined,
      mic: this.src.mic(),
    });
  }
}

/** Cuenta el latido de un mensaje (solo con el diagnóstico activo). */
function countBeat(data: unknown, out: boolean): void {
  if (!diag.enabled || typeof data !== "string") return;
  const type = /"type"\s*:\s*"([a-z_]+)"/.exec(data.slice(0, 40))?.[1];
  if (out) {
    if (type === "beat") socketDiag.beats++;
    else if (type === "ping") socketDiag.pings++;
    return;
  }
  const now = Date.now();
  socketDiag.messageAt = now;
  if (type === "beat_ack") socketDiag.beatAckAt = now;
  else if (type === "pong") socketDiag.pongAt = now;
}

/** El WebSocket del navegador, con los avisos que espera la sesión. */
export function browserSocket(url: string, on: SocketEvents): GuestSocket {
  const ws = new WebSocket(url);
  const opened = Date.now();
  ws.onopen = () => {
    diag.event("ws_open", { ms: Date.now() - opened });
    on.open();
  };
  ws.onmessage = (e) => {
    countBeat(e.data, false);
    on.message(e.data);
  };
  ws.onclose = (e) => {
    diag.event("ws_close", { code: e.code, clean: e.wasClean, ms: Date.now() - opened });
    on.close();
  };
  ws.onerror = () => {
    diag.event("ws_error", { ms: Date.now() - opened });
    on.close();
  };
  return {
    send: (data) => {
      countBeat(data, true);
      ws.send(data);
    },
    close: () => ws.close(),
  };
}

/** El `fetch` de `/turn`, con su código HTTP y su tiempo en el diagnóstico. */
export async function diagFetch(url: string, init: { method: string }): Promise<Response> {
  const started = Date.now();
  try {
    const res = await fetch(url, init);
    diag.event("turn", { status: res.status, ms: Date.now() - started });
    return res;
  } catch (e) {
    diag.event("turn_error", { error: String(e), ms: Date.now() - started });
    throw e;
  }
}

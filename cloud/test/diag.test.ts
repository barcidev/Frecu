import { describe, expect, it } from "vitest";
import {
  DIAG_FLAG_KEY,
  DIAG_LOG_KEY,
  DiagLog,
  DiagPeers,
  formatKv,
  diag,
  diagEnabled,
  enableDiag,
  summarizeStats,
} from "../guest/diag";

class MemStorage {
  data = new Map<string, string>();
  quota = Infinity;
  getItem = (k: string) => this.data.get(k) ?? null;
  setItem = (k: string, v: string) => {
    if (v.length > this.quota) throw new Error("QuotaExceededError");
    this.data.set(k, v);
  };
  removeItem = (k: string) => void this.data.delete(k);
}

describe("diagnóstico del invitado web", () => {
  it("AC1: apagado por defecto: sin ?diag=1 ni marca no registra nada", () => {
    const s = new MemStorage();
    expect(diagEnabled("", s)).toBe(false);
    expect(diagEnabled("?relay=1", s)).toBe(false);
    expect(enableDiag("", s, {})).toBe(false);
    diag.event("welcome", { others: 1 });
    expect(s.getItem(DIAG_LOG_KEY)).toBeNull();
    expect(diag.enabled).toBe(false);
  });

  it("AC2: se activa con ?diag=1 o con la marca, con hora ISO con milisegundos, dump y clear", () => {
    expect(diagEnabled("?diag=1", null)).toBe(true);
    const flagged = new MemStorage();
    flagged.setItem(DIAG_FLAG_KEY, "1");
    expect(diagEnabled("", flagged)).toBe(true);

    const s = new MemStorage();
    const target: { frecuDiag?: { dump(): string; clear(): void } } = {};
    expect(enableDiag("?diag=1", s, target)).toBe(true);
    expect(s.getItem(DIAG_FLAG_KEY)).toBe("1");
    diag.event("welcome", { others: 2 });
    const dump = target.frecuDiag!.dump();
    expect(dump).toMatch(/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z diag_on/);
    expect(dump).toContain("welcome others=2");
    expect(s.getItem(DIAG_LOG_KEY)).toBe(dump);
    target.frecuDiag!.clear();
    expect(target.frecuDiag!.dump()).toBe("");
    expect(s.getItem(DIAG_LOG_KEY)).toBeNull();
    diag.enabled = false;
    diag.log = null;
  });

  it("AC2: retoma lo guardado de una carga anterior", () => {
    const s = new MemStorage();
    new DiagLog(s, () => 0).log("uno");
    const again = new DiagLog(s, () => 1000);
    again.log("dos");
    expect(again.dump().split("\n")).toEqual(["1970-01-01T00:00:00.000Z uno", "1970-01-01T00:00:01.000Z dos"]);
  });

  it("AC3: al pasar el tope descarta lo más viejo y conserva lo nuevo", () => {
    const s = new MemStorage();
    const log = new DiagLog(s, () => 0, 300);
    for (let i = 0; i < 50; i++) log.log(`linea-${i}`);
    const dump = log.dump();
    expect(dump.length).toBeLessThanOrEqual(300);
    expect(dump).toContain("linea-49");
    expect(dump).not.toContain("linea-0 ");
    expect(dump.split("\n")[0]).not.toContain("linea-0");
  });

  it("AC3: si el navegador no deja guardar (cuota), descarta lo viejo y guarda", () => {
    const s = new MemStorage();
    s.quota = 200;
    const log = new DiagLog(s, () => 0, 10_000);
    for (let i = 0; i < 30; i++) log.log(`linea-${i}`);
    const saved = s.getItem(DIAG_LOG_KEY)!;
    expect(saved.length).toBeLessThanOrEqual(200);
    expect(saved).toContain("linea-29");
  });

  it("AC6: el resumen de getStats da tipo y protocolo del par, sin direcciones", () => {
    const out = summarizeStats([
      { id: "T", type: "transport", selectedCandidatePairId: "P" },
      { id: "P", type: "candidate-pair", localCandidateId: "L", remoteCandidateId: "R", currentRoundTripTime: 0.123, bytesReceived: 10, bytesSent: 20 },
      { id: "L", type: "local-candidate", candidateType: "relay", protocol: "udp", relayProtocol: "tls", address: "203.0.113.7", ip: "203.0.113.7", port: 5000 },
      { id: "R", type: "remote-candidate", candidateType: "srflx", protocol: "udp", address: "198.51.100.9", ip: "198.51.100.9" },
      { id: "I", type: "inbound-rtp", kind: "audio", bytesReceived: 1000, packetsReceived: 50, packetsLost: 3, jitter: 0.012 },
      { id: "O", type: "outbound-rtp", kind: "audio", bytesSent: 900, packetsSent: 45 },
    ]);
    expect(out.pair).toBe("relay/udp(tls)->srflx");
    expect(out.rttMs).toBe(123);
    expect(out.in).toMatchObject({ bytes: 1000, lost: 3, jitterMs: 12, pkts: 50 });
    expect(out.out).toMatchObject({ bytes: 900 });
    const text = JSON.stringify(out);
    expect(text).not.toContain("203.0.113");
    expect(text).not.toContain("198.51.100");
  });

  it("AC4: por pista entrante: nivel, jitter buffer, cortes, aceleración y bitrate, en clave=valor", async () => {
    const s = new MemStorage();
    const target: { frecuDiag?: { dump(): string } } = {};
    enableDiag("?diag=1", s, target);
    let t = 0;
    let bytes = 10_000;
    const peers = new DiagPeers(() => t);
    peers.track("mesh", {
      connectionState: "connected",
      iceConnectionState: "connected",
      getStats: async () =>
        new Map([
          [
            "I",
            {
              id: "I", type: "inbound-rtp", kind: "audio", audioLevel: 0.25, jitter: 0.02,
              jitterBufferDelay: 12, jitterBufferEmittedCount: 100, packetsLost: 4, packetsReceived: 500,
              concealedSamples: 480, totalSamplesReceived: 48_000, concealmentEvents: 2,
              insertedSamplesForDeceleration: 30, removedSamplesForAcceleration: 10, bytesReceived: bytes,
            },
          ],
        ]),
    });
    await peers.snapshot();
    t = 2000;
    bytes = 16_000;
    await peers.snapshot();
    const last = target.frecuDiag!.dump().split("\n").at(-1)!;
    expect(last).toContain(" pc pc=mesh#");
    expect(last).toContain("conn=connected");
    expect(last).toContain("in.level=0.25");
    expect(last).toContain("in.jitterMs=20");
    expect(last).toContain("in.jbMs=120");
    expect(last).toContain("in.lost=4");
    expect(last).toContain("in.pkts=500");
    expect(last).toContain("in.concealedPct=1");
    expect(last).toContain("in.cuts=2");
    expect(last).toContain("in.decel=30");
    expect(last).toContain("in.accel=10");
    expect(last).toContain("in.kbps=24");
    diag.enabled = false;
    diag.log = null;
  });

  it("AC1 (P422): el ocultamiento no cuenta los silencios por DTX", () => {
    const inbound = (concealed: number, silent: number, total: number) =>
      summarizeStats([
        {
          id: "I", type: "inbound-rtp", kind: "audio",
          concealedSamples: concealed, silentConcealedSamples: silent, totalSamplesReceived: total,
        },
      ]).in as Record<string, unknown>;
    const some = inbound(10_480, 10_000, 58_000);
    expect(some.concealedPct).toBe(1);
    expect(some.concealedAllPct).toBe(18.1);
    expect(some.silentConcealed).toBe(10_000);
    // PTT suelto: todo el ocultamiento es silencio.
    const quiet = inbound(48_000, 48_000, 48_000);
    expect(quiet.concealedPct).toBe(0);
    expect(quiet.concealedAllPct).toBe(100);
  });

  it("clave=valor omite vacíos y cita textos con espacios", () => {
    expect(formatKv({ a: 1, b: undefined, c: "x y", d: { e: 0.12345 } })).toBe('a=1 c="x y" d.e=0.123');
  });
});

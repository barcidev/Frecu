/**
 * Registro de diagnóstico para pruebas reales (p. ej. en la calle, en moto).
 * Apagado por defecto: se activa con `?diag=1` en la página o con
 * `localStorage.setItem('frecu.diag','1')`. Guarda líneas con hora ISO (con
 * milisegundos) en `localStorage` bajo [DIAG_LOG_KEY], con tope, y se lee con
 * `frecuDiag.dump()` desde la consola. Sin datos personales: ni nombres, ni
 * código de acceso, ni IPs, ni ubicación; los ids van recortados.
 */

import type { StorageLike as BaseStorage } from "./invite";
import { systemClock, type Clock } from "./session";

/** `localStorage` o un doble de pruebas. */
export type StorageLike = BaseStorage & { removeItem?(key: string): void };

export const DIAG_FLAG_KEY = "frecu.diag";
export const DIAG_LOG_KEY = "frecu.diag.log";
/** Tope del registro, en caracteres: al pasarlo se descartan las líneas más viejas. */
export const DIAG_MAX_CHARS = 1_500_000;
/** Tiempo de espera para agrupar escrituras del registro en `localStorage`. */
export const DIAG_SAVE_DEBOUNCE_MS = 2_000;
/** Cada cuánto se toma la foto del estado mientras está en la frecu. */
export const DIAG_SNAPSHOT_MS = 10_000;
/** Mientras alguien habla, el muestreo de los enlaces va cada 2 s. */
export const DIAG_SPEAKING_MS = 2_000;

/** Datos mínimos del entorno usados para habilitar flags de depuración por URL. */
export interface DebugEnv {
  hostname?: string;
  debugAttr?: string;
}

/** Entorno actual del navegador (`location.hostname` y `data-debug` en `<html>`). */
export function currentDebugEnv(): DebugEnv {
  const g = globalThis as {
    location?: { hostname?: string };
    document?: { documentElement?: { dataset?: { debug?: string } } };
  };
  return {
    hostname: g.location?.hostname,
    debugAttr: g.document?.documentElement?.dataset?.debug,
  };
}

/** Solo permite flags de depuración (`?diag=1`, `relay=1`) en desarrollo, staging o con `data-debug="1"`. */
export function isDebugEnvironment(env: DebugEnv = currentDebugEnv()): boolean {
  if (env.debugAttr === "1") return true;
  const host = env.hostname ?? "";
  return host === "localhost" || host === "127.0.0.1" || host.startsWith("staging-");
}

/**
 * `clave=valor` separados por espacio; los objetos anidados con punto
 * (`in.jitterMs=12`). Los indefinidos no se escriben; los textos con espacios
 * van entre comillas.
 */
export function formatKv(data: Record<string, unknown>, prefix = ""): string {
  const parts: string[] = [];
  for (const [k, v] of Object.entries(data)) {
    const part = kvPart(prefix + k, v);
    if (part) parts.push(part);
  }
  return parts.join(" ");
}

function kvPart(key: string, v: unknown): string {
  if (v === undefined || v === null) return "";
  if (typeof v === "object" && !Array.isArray(v)) return formatKv(v as Record<string, unknown>, `${key}.`);
  if (typeof v === "number") return `${key}=${Number.isInteger(v) ? v : Math.round(v * 1000) / 1000}`;
  const text = Array.isArray(v) ? v.join(",") : String(v);
  return `${key}=${/[\s"=]/.test(text) ? JSON.stringify(text) : text}`;
}

/** Activo con `?diag=1` solo en entorno de depuración, o con la marca guardada explícitamente. */
export function diagEnabled(
  search: string,
  storage: StorageLike | null,
  env: DebugEnv = currentDebugEnv(),
): boolean {
  if (isDebugEnvironment(env) && new URLSearchParams(search).get("diag") === "1") return true;
  try {
    return storage?.getItem(DIAG_FLAG_KEY) === "1";
  } catch {
    return false;
  }
}

/** Un id de participante recortado: distingue a las personas sin guardarlo entero. */
export function shortId(id: string | null | undefined): string {
  return id ? id.slice(0, 6) : "-";
}

/** Las líneas del registro, con tope, guardadas en [storage] con debounce. */
export class DiagLog {
  private lines: string[] = [];
  private size = 0;
  private saveTimer: unknown = null;
  private dirty = false;

  constructor(
    private readonly storage: StorageLike | null,
    private readonly now: () => number = Date.now,
    private readonly maxChars: number = DIAG_MAX_CHARS,
    private readonly clock: Clock = systemClock,
    private readonly debounceMs: number = DIAG_SAVE_DEBOUNCE_MS,
  ) {
    let saved: string | null = null;
    try {
      saved = storage?.getItem(DIAG_LOG_KEY) ?? null;
    } catch {
      saved = null;
    }
    if (saved) for (const line of saved.split("\n")) this.push(line);
  }

  log(event: string, data?: Record<string, unknown>): void {
    let line = `${new Date(this.now()).toISOString()} ${event}`;
    if (data) {
      try {
        const kv = formatKv(data);
        if (kv) line += ` ${kv}`;
      } catch {
        line += " <sin datos>";
      }
    }
    this.push(line);
    this.scheduleSave();
  }

  /** Vuelca de inmediato a [storage] si hay líneas pendientes por guardar. */
  flush(): void {
    if (this.saveTimer !== null) {
      this.clock.clearTimeout(this.saveTimer);
      this.saveTimer = null;
    }
    if (!this.dirty) return;
    this.dirty = false;
    this.save();
  }

  dump(): string {
    return this.lines.join("\n");
  }

  clear(): void {
    if (this.saveTimer !== null) {
      this.clock.clearTimeout(this.saveTimer);
      this.saveTimer = null;
    }
    this.dirty = false;
    this.lines = [];
    this.size = 0;
    try {
      this.storage?.removeItem?.(DIAG_LOG_KEY);
    } catch {
      // Sin almacenamiento: queda vacío en memoria.
    }
  }

  private scheduleSave(): void {
    if (!this.storage) return;
    this.dirty = true;
    if (this.saveTimer !== null) this.clock.clearTimeout(this.saveTimer);
    this.saveTimer = this.clock.setTimeout(() => {
      this.saveTimer = null;
      this.flush();
    }, this.debounceMs);
  }

  private push(line: string): void {
    this.lines.push(line);
    this.size += line.length + 1;
    while (this.size > this.maxChars && this.lines.length > 1) this.dropOldest();
  }

  private dropOldest(): void {
    const old = this.lines.shift();
    if (old !== undefined) this.size -= old.length + 1;
  }

  /** Guarda; si el navegador no deja (cuota), descarta lo más viejo y prueba otra vez. */
  private save(): void {
    if (!this.storage) return;
    while (this.lines.length > 0) {
      try {
        this.storage.setItem(DIAG_LOG_KEY, this.dump());
        return;
      } catch {
        if (this.lines.length <= 1) return;
        const drop = Math.max(1, Math.floor(this.lines.length / 4));
        for (let i = 0; i < drop && this.lines.length > 1; i++) this.dropOldest();
      }
    }
  }
}

/** El registro de la página: un no-op mientras no se active con [enableDiag]. */
export const diag = {
  enabled: false,
  log: null as DiagLog | null,
  event(event: string, data?: Record<string, unknown>): void {
    this.log?.log(event, data);
  },
  flush(): void {
    this.log?.flush();
  },
};

/** Lo activa si toca y expone `window.frecuDiag`; devuelve si quedó activo. */
export function enableDiag(
  search: string,
  storage: StorageLike | null,
  target?: object,
  env: DebugEnv = currentDebugEnv(),
  clock: Clock = systemClock,
): boolean {
  if (!diagEnabled(search, storage, env)) return false;
  if (isDebugEnvironment(env) && new URLSearchParams(search).get("diag") === "1") {
    try {
      storage?.setItem(DIAG_FLAG_KEY, "1");
    } catch {
      // Sin almacenamiento: activo solo en esta carga.
    }
  }
  const log = new DiagLog(storage, Date.now, DIAG_MAX_CHARS, clock);
  diag.enabled = true;
  diag.log = log;
  if (target) {
    (target as { frecuDiag?: unknown }).frecuDiag = {
      dump: () => log.dump(),
      clear: () => log.clear(),
      flush: () => log.flush(),
      /** Apaga el diagnóstico para las próximas cargas (el registro se queda). */
      off: () => {
        try {
          storage?.removeItem?.(DIAG_FLAG_KEY);
        } catch {
          // Nada que apagar.
        }
      },
    };
    const events = target as { addEventListener?: (type: string, fn: () => void) => void };
    const onFlush = () => log.flush();
    events.addEventListener?.("pagehide", onFlush);
    events.addEventListener?.("beforeunload", onFlush);
  }
  log.log("diag_on", { ua: typeof navigator === "undefined" ? "-" : navigator.userAgent });
  return true;
}

type Stat = Record<string, unknown>;

/** Segundos a milisegundos enteros. */
function ms(seconds: unknown): number | undefined {
  return typeof seconds === "number" ? Math.round(seconds * 1000) : undefined;
}

/** Un número del stat, o nada. */
function num(s: Stat, key: string): number | undefined {
  return typeof s[key] === "number" ? (s[key] as number) : undefined;
}

/** El par de candidatos en uso, según lo que exponga el navegador. */
function selectedPair(all: Stat[], byId: Map<string, Stat>): Stat | undefined {
  const selected = all.find((s) => s.type === "candidate-pair" && s.selected === true);
  if (selected) return selected;
  const transport = all.find((s) => s.type === "transport" && typeof s.selectedCandidatePairId === "string");
  const viaTransport = transport ? byId.get(transport.selectedCandidatePairId as string) : undefined;
  return viaTransport ?? all.find((s) => s.type === "candidate-pair" && s.nominated === true && s.state === "succeeded");
}

/** Tipo y protocolo de cada lado (`relay/udp(tls)->srflx`), RTT y bytes; nunca direcciones. */
function pairSummary(pair: Stat, byId: Map<string, Stat>): Record<string, unknown> {
  const local = byId.get(pair.localCandidateId as string) ?? {};
  const remote = byId.get(pair.remoteCandidateId as string) ?? {};
  const relay = local.relayProtocol ? `(${String(local.relayProtocol)})` : "";
  return {
    pair: `${String(local.candidateType ?? "?")}/${String(local.protocol ?? "?")}${relay}->${String(remote.candidateType ?? "?")}`,
    rttMs: ms(pair.currentRoundTripTime),
    pairBytesIn: num(pair, "bytesReceived"),
    pairBytesOut: num(pair, "bytesSent"),
  };
}

/** Porcentaje con un decimal. */
const pct = (part: number, whole: number) => Math.round((part / whole) * 1000) / 10;

/**
 * Muestras ocultadas: `concealedPct` sin los silencios por DTX (con PTT
 * suelto todo se oculta en silencio), es decir los cortes reales del audio
 * que llegó, y `concealedAllPct` con ellos. Sin `silentConcealedSamples`, 0.
 */
function concealment(s: Stat): Record<string, unknown> {
  const total = num(s, "totalSamplesReceived");
  const concealed = num(s, "concealedSamples");
  const silentConcealed = num(s, "silentConcealedSamples");
  const base = { concealed, totalSamples: total, silentConcealed };
  if (!total || concealed === undefined) return base;
  const silent = Math.min(silentConcealed ?? 0, concealed);
  const voiced = total - silent;
  return {
    ...base,
    concealedPct: voiced > 0 ? pct(concealed - silent, voiced) : 0,
    concealedAllPct: pct(concealed, total),
  };
}

/** El audio que llega: nivel, jitter y su búfer, pérdidas, cortes audibles y ajustes de ritmo. */
function inboundSummary(s: Stat): Record<string, unknown> {
  const emitted = num(s, "jitterBufferEmittedCount");
  return {
    level: num(s, "audioLevel"),
    jitterMs: ms(s.jitter),
    jbMs: emitted ? Math.round(((num(s, "jitterBufferDelay") ?? 0) / emitted) * 1000) : undefined,
    lost: num(s, "packetsLost"),
    pkts: num(s, "packetsReceived"),
    ...concealment(s),
    cuts: num(s, "concealmentEvents"),
    decel: num(s, "insertedSamplesForDeceleration"),
    accel: num(s, "removedSamplesForAcceleration"),
    bytes: num(s, "bytesReceived"),
  };
}

/** Cada stat de audio a su resumen (`in`, `out`, `remoteIn`). */
const AUDIO_STATS: Record<string, [string, (s: Stat) => Record<string, unknown>]> = {
  "inbound-rtp": ["in", inboundSummary],
  "outbound-rtp": ["out", (s) => ({ bytes: num(s, "bytesSent"), packets: num(s, "packetsSent") })],
  "remote-inbound-rtp": [
    "remoteIn",
    (s) => ({ lost: num(s, "packetsLost"), jitterMs: ms(s.jitter), rttMs: ms(s.roundTripTime) }),
  ],
};

/**
 * Resumen de un `getStats()`: el par de candidatos elegido (tipo y protocolo,
 * nunca direcciones), RTT, jitter, perdidos y bytes del audio.
 */
export function summarizeStats(report: Iterable<Stat>): Record<string, unknown> {
  const byId = new Map<string, Stat>();
  for (const s of report) if (typeof s.id === "string") byId.set(s.id, s);
  const all = [...byId.values()];
  const pair = selectedPair(all, byId);
  const out: Record<string, unknown> = pair ? pairSummary(pair, byId) : {};
  for (const s of all) {
    const entry = s.kind === "audio" ? AUDIO_STATS[String(s.type)] : undefined;
    if (entry) out[entry[0]] = entry[1](s);
  }
  return out;
}

/** Lo mínimo de un `RTCPeerConnection` que sigue el diagnóstico. */
export interface DiagPeer {
  connectionState?: string;
  iceConnectionState?: string;
  addEventListener?(type: string, fn: () => void): void;
  getStats?(): Promise<{ values(): Iterable<Stat> }>;
}

/** Los enlaces vivos, para registrar sus cambios y sus estadísticas en cada foto. */
export class DiagPeers {
  private seq = 0;
  private readonly peers = new Map<string, DiagPeer>();
  /** Bytes de audio recibidos en la muestra anterior, para el bitrate entrante. */
  private readonly lastIn = new Map<string, { bytes: number; at: number }>();

  constructor(private readonly now: () => number = Date.now) {}

  /** Si hay enlaces que muestrear. */
  get size(): number {
    return this.peers.size;
  }

  track(kind: string, pc: DiagPeer): void {
    const tag = `${kind}#${++this.seq}`;
    this.peers.set(tag, pc);
    diag.event("pc_new", { pc: tag });
    const state = (what: string) => () => {
      diag.event("pc_state", { pc: tag, what, conn: pc.connectionState, ice: pc.iceConnectionState });
      if (pc.connectionState === "closed") this.forget(tag);
    };
    pc.addEventListener?.("connectionstatechange", state("conn"));
    pc.addEventListener?.("iceconnectionstatechange", state("ice"));
  }

  async snapshot(): Promise<void> {
    for (const [tag, pc] of [...this.peers]) {
      if (pc.connectionState === "closed") {
        this.forget(tag);
        continue;
      }
      let stats: Record<string, unknown> = {};
      try {
        if (pc.getStats) stats = summarizeStats((await pc.getStats()).values());
      } catch (e) {
        stats = { statsError: String(e) };
      }
      this.bitrate(tag, stats);
      diag.event("pc", { pc: tag, conn: pc.connectionState, ice: pc.iceConnectionState, ...stats });
    }
  }

  /** Agrega `in.kbps`: el bitrate entrante desde la muestra anterior. */
  private bitrate(tag: string, stats: Record<string, unknown>): void {
    const inbound = stats.in as { bytes?: number; kbps?: number } | undefined;
    if (typeof inbound?.bytes !== "number") return;
    const at = this.now();
    const prev = this.lastIn.get(tag);
    if (prev && at > prev.at && inbound.bytes >= prev.bytes) {
      inbound.kbps = Math.round(((inbound.bytes - prev.bytes) * 8) / (at - prev.at));
    }
    this.lastIn.set(tag, { bytes: inbound.bytes, at });
  }

  private forget(tag: string): void {
    this.peers.delete(tag);
    this.lastIn.delete(tag);
  }
}

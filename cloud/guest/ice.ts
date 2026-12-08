/**
 * Servidores ICE del invitado web: STUN de Cloudflare, TURN del Worker con
 * su espera y su renovación, y la prueba de solo relé (`relay=1`).
 */

import { currentDebugEnv, isDebugEnvironment, type DebugEnv } from "./diag";
import { systemClock, type Clock } from "./session";

/** STUN de Cloudflare: lo que queda si TURN no responde. */
export const CLOUDFLARE_STUN = "stun:stun.cloudflare.com:3478";
/** Espera máxima a TURN. */
export const TURN_TIMEOUT_MS = 5_000;
/**
 * `relay=1` en el fragmento (`#4827&relay=1`, `#c=…&relay=1`) o en la consulta
 * (`?relay=1`): solo para pruebas de consumo. Cualquier otro valor, o su
 * ausencia, no la activa.
 */
export function relayRequested(hash: string, search: string): boolean {
  const has = (raw: string, lead: string): boolean => new URLSearchParams(raw.startsWith(lead) ? raw.slice(1) : raw).get("relay") === "1";
  return has(hash, "#") || has(search, "?");
}

/** `relay=1` solo se permite cuando el entorno de depuración está habilitado explícitamente. */
export function relayAllowed(hash: string, search: string, env: DebugEnv = currentDebugEnv()): boolean {
  return isDebugEnvironment(env) && relayRequested(hash, search);
}

/** La configuración de un par; con [on], solo candidatos del relé TURN. Sin [on], la misma. */
export function withRelay<T extends object>(config: T, on: boolean): T & { iceTransportPolicy?: "relay" } {
  return on ? { ...config, iceTransportPolicy: "relay" } : config;
}

export interface IceServer {
  urls: string | string[];
  username?: string;
  credential?: string;
}

type FetchLike = (url: string, init: { method: string }) => Promise<{ ok: boolean; json(): Promise<unknown> }>;

/**
 * Los servidores ICE de `POST /rooms/<id>/turn` (STUN y TURN de Cloudflare).
 * Si no responde bien en 5 s, queda el STUN de Cloudflare, como la app.
 */
export async function fetchIceServers(
  fetchFn: FetchLike,
  roomId: string,
  clock: Clock = systemClock,
): Promise<IceServer[]> {
  const fallback: IceServer[] = [{ urls: [CLOUDFLARE_STUN] }];
  let timer: unknown;
  const timeout = new Promise<null>((resolve) => {
    timer = clock.setTimeout(() => resolve(null), TURN_TIMEOUT_MS);
  });
  const request = (async () => {
    const res = await fetchFn(`/rooms/${roomId}/turn`, { method: "POST" });
    return res.ok ? iceServersOf(await res.json()) : null;
  })().catch(() => null);
  const servers = await Promise.race([request, timeout]);
  clock.clearTimeout(timer);
  return servers ?? fallback;
}

function iceServersOf(body: unknown): IceServer[] | null {
  const list = (body as { iceServers?: unknown } | null)?.iceServers;
  if (!Array.isArray(list) || list.length === 0) return null;
  return list.every(isIceServer) ? (list as IceServer[]) : null;
}

function isIceServer(value: unknown): boolean {
  const urls = (value as { urls?: unknown } | null)?.urls;
  return typeof urls === "string" || (Array.isArray(urls) && urls.every((u) => typeof u === "string"));
}

/** Espera antes de repetir un `POST /turn` que dio 403. */
export const TURN_RETRY_MS = 1_000;
/** Cada cuánto se renuevan las credenciales TURN (10 min: vencen a los 15, `TURN_TTL_SECONDS = 900`). */
export const TURN_REFRESH_MS = 600_000;

type TurnFetch = (
  url: string,
  init: { method: string },
) => Promise<{ ok: boolean; status: number; json(): Promise<unknown> }>;

function carriesTurn(servers: IceServer[]): boolean {
  return servers.some((s) => {
    const urls = Array.isArray(s.urls) ? s.urls : [s.urls];
    return urls.some((u) => u.startsWith("turn:") || u.startsWith("turns:"));
  });
}

/**
 * Los servidores ICE del invitado. El Worker solo da TURN a una IP con socket
 * abierto en la sala, así que se piden al recibir el `welcome` ([start]); la
 * promesa [servers] existe desde antes para la malla y el audio compartido.
 * Un 403 (el socket aún no cuenta) se repite una vez tras [TURN_RETRY_MS].
 * Renueva automáticamente cada [TURN_REFRESH_MS] y bajo demanda en [refresh].
 */
export class LazyIceServers {
  readonly servers: Promise<IceServer[]>;
  private resolve!: (servers: IceServer[]) => void;
  private started = false;
  private stopped = false;
  private current: IceServer[] | null = null;
  private refreshTimer: unknown = null;
  private retryTimer: unknown = null;

  constructor(
    private readonly roomId: string,
    private readonly fetchFn: TurnFetch,
    private readonly clock: Clock = systemClock,
    private readonly onRefresh?: (servers: IceServer[]) => void,
  ) {
    this.servers = new Promise((resolve) => (this.resolve = resolve));
  }

  start(): void {
    if (this.started || this.stopped) return;
    this.started = true;
    void this.fetch().then((servers) => {
      this.current = servers;
      this.resolve(servers);
      if (!this.stopped) this.scheduleRefresh();
    });
  }

  /** Devuelve las credenciales más recientes si ya existen, o la promesa inicial. */
  latest(): Promise<IceServer[]> {
    return this.current ? Promise.resolve(this.current) : this.servers;
  }

  /** Pide credenciales nuevas (cada 10 min o tras `rejoined`); ignora respuestas sin TURN. */
  async refresh(): Promise<IceServer[] | null> {
    if (this.stopped) return null;
    if (!this.started) {
      this.start();
      return this.servers;
    }
    this.clearRefreshTimer();
    const servers = await this.fetch();
    if (this.stopped) return null;
    if (carriesTurn(servers)) {
      this.current = servers;
      this.onRefresh?.(servers);
    }
    this.scheduleRefresh();
    return this.current;
  }

  /** Cancela temporizadores pendientes al salir de la frecu. */
  stop(): void {
    this.stopped = true;
    this.clearRefreshTimer();
    if (this.retryTimer !== null) {
      this.clock.clearTimeout(this.retryTimer);
      this.retryTimer = null;
    }
  }

  private fetch(): Promise<IceServer[]> {
    return fetchIceServers((url, init) => this.retryForbidden(url, init), this.roomId, this.clock);
  }

  private scheduleRefresh(): void {
    this.clearRefreshTimer();
    this.refreshTimer = this.clock.setTimeout(() => {
      this.refreshTimer = null;
      void this.refresh();
    }, TURN_REFRESH_MS);
  }

  private clearRefreshTimer(): void {
    if (this.refreshTimer !== null) {
      this.clock.clearTimeout(this.refreshTimer);
      this.refreshTimer = null;
    }
  }

  private async retryForbidden(url: string, init: { method: string }) {
    const first = await this.fetchFn(url, init);
    if (first.status !== 403 || this.stopped) return first;
    await new Promise<void>((resolve) => {
      this.retryTimer = this.clock.setTimeout(() => {
        this.retryTimer = null;
        resolve();
      }, TURN_RETRY_MS);
    });
    if (this.stopped) return first;
    return this.fetchFn(url, init);
  }
}

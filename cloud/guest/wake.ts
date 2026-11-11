/**
 * La pestaña del invitado web: Wake Lock de pantalla mientras está en la
 * frecu, la vuelta a la pestaña tras salir de ella y el aviso de la primera
 * vez. Fuera de la pestaña el navegador suelta el bloqueo y puede cortar el
 * micrófono y el socket: al volver se pide de nuevo y se avisa a la llamada.
 *
 * Sin DOM: recibe la página (visibilidad y Wake Lock) y el reloj.
 */

import type { StorageLike } from "./invite";
import { PEER_TIMEOUT_MS, systemClock, type Clock } from "./session";

/**
 * Tras volver a la pestaña, una caída de la señalización todavía cuenta
 * como de fuera: el latido de 15 s puede notarla después de volver.
 */
export const RETURN_GRACE_MS = PEER_TIMEOUT_MS;

/** Clave del aviso «Deja esta pestaña abierta» (una vez por navegador). */
export const TAB_TIP_KEY = "frecu-aviso-pestana";

export interface WakeLockLike {
  release(): Promise<void>;
}

/** Lo que `TabWatch` usa de la página. */
export interface PageLike {
  hidden(): boolean;
  /** Avisa cada cambio de visibilidad; devuelve cómo dejar de oír. */
  onVisibility(fn: () => void): () => void;
  /** Wake Lock de pantalla, si el navegador lo tiene. */
  requestWakeLock?: () => Promise<WakeLockLike>;
}

export interface TabWatchOptions {
  page: PageLike;
  /** Volvió a la pestaña tras [awayMs] fuera de ella. */
  onReturn(awayMs: number): void;
  clock?: Clock;
}

export class TabWatch {
  private readonly clock: Clock;
  private lock: WakeLockLike | null = null;
  private acquiring = false;
  private running = false;
  private hiddenAt: number | null = null;
  private returnedAt = Number.NEGATIVE_INFINITY;
  private unlisten: (() => void) | null = null;

  constructor(private readonly opts: TabWatchOptions) {
    this.clock = opts.clock ?? systemClock;
  }

  /** Fuera de la pestaña, o de vuelta hace menos de `RETURN_GRACE_MS`. */
  get away(): boolean {
    return this.opts.page.hidden() || this.clock.now() - this.returnedAt < RETURN_GRACE_MS;
  }

  /** Empieza: pide el bloqueo si la pestaña está a la vista y vigila la visibilidad. */
  start(): void {
    if (this.running) return;
    this.running = true;
    if (this.opts.page.hidden()) this.hiddenAt = this.clock.now();
    else void this.acquire();
    this.unlisten = this.opts.page.onVisibility(() => this.changed());
  }

  /** Termina: suelta el bloqueo y deja de vigilar. */
  stop(): void {
    this.running = false;
    this.unlisten?.();
    this.unlisten = null;
    this.releaseLock();
  }

  private changed(): void {
    if (!this.running) return;
    if (this.opts.page.hidden()) {
      this.hiddenAt ??= this.clock.now();
      // El navegador ya lo soltó al ocultar la pestaña.
      this.releaseLock();
      return;
    }
    if (this.hiddenAt === null) return;
    const awayMs = this.clock.now() - this.hiddenAt;
    this.hiddenAt = null;
    this.returnedAt = this.clock.now();
    void this.acquire();
    this.opts.onReturn(awayMs);
  }

  private async acquire(): Promise<void> {
    const request = this.opts.page.requestWakeLock;
    if (!request || this.lock || this.acquiring) return;
    this.acquiring = true;
    try {
      const lock = await request();
      if (this.running && !this.opts.page.hidden()) this.lock = lock;
      else void lock.release().catch(() => undefined);
    } catch {
      // Sin permiso (ahorro de batería, pestaña oculta): la frecu sigue igual.
    } finally {
      this.acquiring = false;
    }
  }

  private releaseLock(): void {
    const lock = this.lock;
    this.lock = null;
    void lock?.release().catch(() => undefined);
  }
}

/** Si toca el aviso «Deja esta pestaña abierta»: la primera vez en este navegador (y lo marca). */
export function firstTabTip(storage: StorageLike | null): boolean {
  try {
    if (storage?.getItem(TAB_TIP_KEY)) return false;
    storage?.setItem(TAB_TIP_KEY, "1");
  } catch {
    // Navegación privada o almacenamiento bloqueado: se muestra igual.
  }
  return true;
}

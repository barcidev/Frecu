import { DurableObject } from "cloudflare:workers";

/** Símbolos del alias: sin 0, O, 1, I ni L, que se confunden al dictarlos. */
export const ALIAS_ALPHABET = "23456789ABCDEFGHJKMNPQRSTUVWXYZ";

/** Largo del alias (31⁶ ≈ 887 millones). */
export const ALIAS_LENGTH = 6;

/** Intentos al azar antes de rendirse si cada alias ya es de otra sala. */
export const ALIAS_ATTEMPTS = 8;

const ALIAS = new RegExp(`^[${ALIAS_ALPHABET}]{${ALIAS_LENGTH}}$`);

/** Mayor múltiplo del alfabeto que cabe en un byte: lo demás se descarta para no sesgar. */
const BYTE_LIMIT = 256 - (256 % ALIAS_ALPHABET.length);

const ROOM_KEY = "room";

/**
 * Un alias corto (`7KQ2X9`) y la sala que lo tiene mientras está al aire.
 *
 * Hay un Durable Object por alias (`idFromName(alias)`): atiende sus
 * peticiones de a una, así que dos salas nunca reservan el mismo alias.
 */
export class Alias extends DurableObject<Env> {
  /** Reserva el alias para [roomId] si está libre o ya es suyo. */
  async claim(roomId: string): Promise<boolean> {
    const owner = await this.ctx.storage.get<string>(ROOM_KEY);
    if (owner !== undefined && owner !== roomId) return false;
    if (owner === undefined) await this.ctx.storage.put(ROOM_KEY, roomId);
    return true;
  }

  /** Libera el alias solo si es de [roomId]. */
  async release(roomId: string): Promise<void> {
    if ((await this.ctx.storage.get<string>(ROOM_KEY)) === roomId) {
      await this.ctx.storage.deleteAll();
    }
  }

  /** La sala dueña del alias, o `null` si está libre. */
  async roomId(): Promise<string | null> {
    return (await this.ctx.storage.get<string>(ROOM_KEY)) ?? null;
  }
}

/** Un alias al azar de [ALIAS_LENGTH] símbolos de [ALIAS_ALPHABET]. */
export function randomAlias(): string {
  let alias = "";
  while (alias.length < ALIAS_LENGTH) {
    for (const byte of crypto.getRandomValues(new Uint8Array(ALIAS_LENGTH * 2))) {
      if (byte >= BYTE_LIMIT) continue;
      alias += ALIAS_ALPHABET[byte % ALIAS_ALPHABET.length];
      if (alias.length === ALIAS_LENGTH) break;
    }
  }
  return alias;
}

/** El alias en mayúsculas, o `undefined` si [text] no es un alias. */
export function normalizeAlias(text: string): string | undefined {
  const alias = text.toUpperCase();
  return ALIAS.test(alias) ? alias : undefined;
}

/**
 * Reserva para [roomId] un alias al azar; si el elegido ya es de otra sala,
 * prueba otro, hasta [ALIAS_ATTEMPTS] veces. `undefined` si todos chocan.
 */
export async function reserveAlias(
  ns: DurableObjectNamespace<Alias>,
  roomId: string,
  next: () => string = randomAlias,
): Promise<string | undefined> {
  for (let i = 0; i < ALIAS_ATTEMPTS; i++) {
    const alias = next();
    if (await ns.get(ns.idFromName(alias)).claim(roomId)) return alias;
  }
  return undefined;
}

/** Libera [alias] si sigue siendo de [roomId]. */
export async function releaseAlias(
  ns: DurableObjectNamespace<Alias>,
  alias: string,
  roomId: string,
): Promise<void> {
  await ns.get(ns.idFromName(alias)).release(roomId);
}

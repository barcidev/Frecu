/**
 * Caída y traspaso del anfitrión para el invitado web: el plan de caída de
 * la app (`FailoverPlan` en `room_reconnection.dart`) sin el paso de tomar
 * la frecu, porque el invitado web nunca la toma. Por internet, seguir a
 * cualquiera es volver al mismo socket de invitado con su id y su turno.
 *
 * Sin DOM: lo usan la sesión y la llamada.
 */

/** Reintentos al anfitrión antes de seguir la sucesión (`FailoverPlan.hostRetries`). */
export const HOST_RETRIES = 2;
/** Pasos por cada persona de la sucesión (`FailoverPlan.triesEach`). */
export const TRIES_EACH = 2;
/** Primera espera; se dobla en cada paso de la misma persona. */
export const BASE_WAIT_MS = 1_000;
/** Esperas al seguir un `host_handover`: el backoff de la app (1, 2, 4, 8 s, tope 15 s, 5 intentos). */
export const FOLLOW_WAITS: readonly number[] = [1_000, 2_000, 4_000, 8_000, 15_000];
/** Espera máxima al `welcome` de un intento de volver (`rejoinWelcomeTimeout`). */
export const REJOIN_WELCOME_MS = 3_000;

/** La sucesión de `room_state` que el invitado web necesita. */
export interface Succession {
  term: number;
  /** La frecu sobrevive al anfitrión. */
  handover: boolean;
  /** Ids en orden de sucesión, con el anfitrión primero. */
  members: string[];
}

/**
 * Esperas antes de cada paso del plan de caída: [HOST_RETRIES] al anfitrión
 * caído ([lostHost]) y [TRIES_EACH] por cada persona de [members] sin él. En
 * el turno propio ([self], si una app anterior lo puso en la sucesión) pasa
 * a la siguiente persona.
 */
export function failoverWaits(members: readonly string[], lostHost: string, self: string): number[] {
  const waits: number[] = [];
  const tries = (n: number) => {
    for (let i = 0; i < n; i++) waits.push(BASE_WAIT_MS * 2 ** i);
  };
  tries(HOST_RETRIES);
  for (const id of members) if (id !== lostHost && id !== self) tries(TRIES_EACH);
  return waits;
}

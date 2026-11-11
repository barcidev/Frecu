// AC1–AC4 del enlace corto: el Worker reserva un alias por frecu, se lo manda al anfitrión, guarda sus datos públicos (`room_info`), lo libera al cerrarse la frecu y sirve `/a/<alias>` y `/<alias>` con la vista previa.
import { env } from "cloudflare:workers";
import { describe, expect, it } from "vitest";
import {
  ALIAS_ALPHABET,
  ALIAS_LENGTH,
  normalizeAlias,
  randomAlias,
  releaseAlias,
  reserveAlias,
} from "../src/alias";

let counter = 0;
/** Un id de sala nuevo por prueba (32 hex). */
function newRoomId(): string {
  counter += 1;
  return `${Date.now().toString(16)}cd${counter.toString(16)}`
    .padStart(32, "0")
    .slice(-32);
}

/** Alias que no se repiten entre pruebas (válidos en el alfabeto). */
function freshAlias(): string {
  return randomAlias();
}

function aliasStub(alias: string) {
  return env.ALIAS.get(env.ALIAS.idFromName(alias));
}

describe("AC1: alias por frecu", () => {
  it("AC1: el alias tiene 6 caracteres del alfabeto sin 0, O, 1, I ni L", () => {
    expect(ALIAS_ALPHABET).toBe("23456789ABCDEFGHJKMNPQRSTUVWXYZ");
    expect(ALIAS_LENGTH).toBe(6);
    const seen = new Set<string>();
    for (let i = 0; i < 500; i++) {
      const alias = randomAlias();
      expect(alias).toMatch(/^[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{6}$/);
      for (const ch of alias) seen.add(ch);
    }
    // Con 3000 símbolos al azar salen todos los del alfabeto.
    expect(seen.size).toBe(ALIAS_ALPHABET.length);
  });

  it("AC1: normaliza mayúsculas y rechaza lo que no es un alias", () => {
    expect(normalizeAlias("7kq2x9")).toBe("7KQ2X9");
    expect(normalizeAlias("7KQ2X9")).toBe("7KQ2X9");
    expect(normalizeAlias("7KQ2X")).toBeUndefined();
    expect(normalizeAlias("7KQ2X90")).toBeUndefined();
    expect(normalizeAlias("OKQ2X9")).toBeUndefined();
    expect(normalizeAlias("1KQ2X9")).toBeUndefined();
    expect(normalizeAlias("rooms")).toBeUndefined();
  });

  it("AC1: un alias libre se reserva para la sala y es solo suyo", async () => {
    const room = newRoomId();
    const other = newRoomId();
    const alias = freshAlias();
    expect(await reserveAlias(env.ALIAS, room, () => alias)).toBe(alias);
    expect(await aliasStub(alias).roomId()).toBe(room);
    // La misma sala puede volver a reclamarlo; otra no.
    expect(await aliasStub(alias).claim(room)).toBe(true);
    expect(await aliasStub(alias).claim(other)).toBe(false);
  });

  it("AC1: si el alias elegido ya es de otra sala prueba otro al azar", async () => {
    const taken = freshAlias();
    const free = freshAlias();
    await reserveAlias(env.ALIAS, newRoomId(), () => taken);
    const tries = [taken, taken, free];
    const room = newRoomId();
    expect(await reserveAlias(env.ALIAS, room, () => tries.shift()!)).toBe(free);
    expect(tries).toEqual([]);
    expect(await aliasStub(free).roomId()).toBe(room);
  });

  it("AC1: si todos los intentos chocan no hay alias", async () => {
    const taken = freshAlias();
    await reserveAlias(env.ALIAS, newRoomId(), () => taken);
    expect(await reserveAlias(env.ALIAS, newRoomId(), () => taken)).toBeUndefined();
  });

  it("AC1: solo la sala dueña libera su alias", async () => {
    const room = newRoomId();
    const alias = freshAlias();
    await reserveAlias(env.ALIAS, room, () => alias);
    await releaseAlias(env.ALIAS, alias, newRoomId());
    expect(await aliasStub(alias).roomId()).toBe(room);
    await releaseAlias(env.ALIAS, alias, room);
    expect(await aliasStub(alias).roomId()).toBeNull();
    // Libre, otra sala puede reservarlo.
    const next = newRoomId();
    expect(await reserveAlias(env.ALIAS, next, () => alias)).toBe(alias);
  });
});

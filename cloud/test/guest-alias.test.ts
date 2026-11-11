import { describe, expect, it } from "vitest";
import { STRINGS } from "../guest/i18n";
import {
  appLink,
  parseLink,
  resolveAlias,
  shareContent,
  shareLink,
  type Invite,
  type ShortInvite,
} from "../guest/invite";

const ID = "0123456789abcdef0123456789abcdef";
const PAGE = { href: "https://join.frecu.app/7kq2x9#4827", origin: "https://join.frecu.app", host: "join.frecu.app" };

/** `fetch` falso que responde [status] con [body] y anota lo que se pidió. */
function fakeFetch(status: number, body?: unknown) {
  const calls: { url: string; init?: RequestInit }[] = [];
  const fetch = async (url: string, init?: RequestInit) => {
    calls.push({ url, init });
    return new Response(body === undefined ? "Esta frecu no está al aire" : JSON.stringify(body), { status });
  };
  return { fetch, calls };
}

describe("AC6: leer el enlace corto", () => {
  it("AC6: /<alias>#<código> da el alias y el código, también con #c=", () => {
    expect(parseLink("/7KQ2X9", "#4827")).toEqual({ alias: "7KQ2X9", code: "4827" });
    expect(parseLink("/7KQ2X9", "#c=4827")).toEqual({ alias: "7KQ2X9", code: "4827" });
    expect(parseLink("/7KQ2X9/", "#4827")).toEqual({ alias: "7KQ2X9", code: "4827" });
  });

  it("AC6: el alias en minúsculas se lee en mayúsculas", () => {
    expect(parseLink("/7kq2x9", "#4827")).toEqual({ alias: "7KQ2X9", code: "4827" });
  });

  it("AC6: sin código, el aviso de enlace sin código", () => {
    for (const hash of ["", "#", "#c=", "#n=7"]) {
      expect(parseLink("/7KQ2X9", hash)).toEqual({ error: "missingCode" });
    }
  });

  it("AC6: lo que no es un alias cuenta como enlace sin código", () => {
    for (const path of ["/7KQ2X0", "/7KQ2XI", "/7KQ2X", "/7KQ2X99", "/a/7KQ2X9", "/"]) {
      expect(parseLink(path, "#4827")).toEqual({ error: "missingCode" });
    }
  });

  it("AC6: el enlace largo /j/<id>#c=… sigue igual", () => {
    expect(parseLink(`/j/${ID}`, "#c=4827&n=7&name=Ruta")).toEqual({
      id: ID,
      code: "4827",
      note: 7,
      roomName: "Ruta",
    });
  });
});

describe("AC6: resolver el alias con /a/<alias>", () => {
  const short: ShortInvite = { alias: "7KQ2X9", code: "4827" };

  it("AC6: con la respuesta del Worker entra con el room real, el nombre y la nota", async () => {
    const { fetch, calls } = fakeFetch(200, { room: ID, name: "Ruta del domingo", n: 16 });
    const invite = await resolveAlias(short, fetch);
    expect(invite).toEqual({ id: ID, code: "4827", alias: "7KQ2X9", roomName: "Ruta del domingo", note: 16 });
    expect(calls).toHaveLength(1);
    expect(calls[0].url).toBe("/a/7KQ2X9");
    expect(calls[0].init?.cache).toBe("no-store");
    // El código nunca sale del navegador.
    expect(JSON.stringify(calls)).not.toContain("4827");
    expect(appLink(invite as Invite)).toBe(`frecu://join?x=${ID}&c=4827&n=16&name=Ruta+del+domingo`);
  });

  it("AC6: sin room_info (app anterior) entra sin nombre ni nota", async () => {
    const { fetch } = fakeFetch(200, { room: ID });
    expect(await resolveAlias(short, fetch)).toEqual({ id: ID, code: "4827", alias: "7KQ2X9" });
  });

  it("AC6: ignora un nombre vacío o una nota fuera de 0–23", async () => {
    const { fetch } = fakeFetch(200, { room: ID, name: "  ", n: 24 });
    expect(await resolveAlias(short, fetch)).toEqual({ id: ID, code: "4827", alias: "7KQ2X9" });
  });

  it("AC6: 404 lleva a «Esta frecu no está al aire»", async () => {
    const { fetch } = fakeFetch(404);
    expect(await resolveAlias(short, fetch)).toEqual({ error: "offAir" });
    expect(STRINGS.es.offAirTitle).toBe("Esta frecu no está al aire");
  });

  it("AC6: otro estado, un room inválido o un error de red, también fuera del aire", async () => {
    expect(await resolveAlias(short, fakeFetch(500, {}).fetch)).toEqual({ error: "offAir" });
    expect(await resolveAlias(short, fakeFetch(200, { room: "x" }).fetch)).toEqual({ error: "offAir" });
    expect(await resolveAlias(short, fakeFetch(200, "no").fetch)).toEqual({ error: "offAir" });
    expect(await resolveAlias(short, () => Promise.reject(new TypeError("red")))).toEqual({ error: "offAir" });
  });
});

describe("AC6: «Compartir enlace» por alias", () => {
  const byAlias: Invite = { id: ID, code: "4827", alias: "7KQ2X9" };

  it("AC6: si entró por alias comparte el enlace corto con el texto de la app", () => {
    expect(shareContent(byAlias, "Ruta del domingo", STRINGS.es, PAGE)).toEqual({
      text: "Únete a mi frecu «Ruta del domingo» en Frecu: join.frecu.app/7KQ2X9#4827",
    });
    expect(shareContent(byAlias, "Ruta del domingo", STRINGS.en, PAGE)).toEqual({
      text: "Join my frecu “Ruta del domingo” on Frecu: join.frecu.app/7KQ2X9#4827",
    });
  });

  it("AC6: sin nombre todavía comparte solo el enlace corto", () => {
    expect(shareContent(byAlias, undefined, STRINGS.es, PAGE)).toEqual({ url: "https://join.frecu.app/7KQ2X9#4827" });
  });

  it("AC6: si entró por el enlace largo comparte el largo como hoy", () => {
    const long: Invite = { id: ID, code: "4827" };
    const href = `https://join.frecu.app/j/${ID}#c=4827&n=7`;
    expect(shareContent(long, "Ruta", STRINGS.es, { ...PAGE, href })).toEqual({ url: href });
  });

  it("AC6: el texto va a la hoja del sistema o, sin ella, al portapapeles", async () => {
    const text = "Únete a mi frecu «Ruta» en Frecu: join.frecu.app/7KQ2X9#4827";
    const shared: unknown[] = [];
    expect(await shareLink({ text }, { share: async (d) => void shared.push(d), copy: async () => true })).toBe("shared");
    expect(shared).toEqual([{ text }]);
    const copied: string[] = [];
    expect(await shareLink({ text }, { copy: async (s) => (copied.push(s), true) })).toBe("copied");
    expect(copied).toEqual([text]);
  });
});

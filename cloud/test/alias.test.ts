// AC1–AC4 del enlace corto: el Worker reserva un alias por frecu, se lo manda al anfitrión, guarda sus datos públicos (`room_info`), lo libera al cerrarse la frecu y sirve `/a/<alias>` y `/<alias>` con la vista previa.
import { env, exports } from "cloudflare:workers";
import { runDurableObjectAlarm } from "cloudflare:test";
import { describe, expect, it } from "vitest";
import aliasFixture from "./fixtures/protocolo/alias.json";
import roomInfoFixture from "./fixtures/protocolo/room_info.json";
import {
  ALIAS_ALPHABET,
  ALIAS_LENGTH,
  normalizeAlias,
  randomAlias,
  releaseAlias,
  reserveAlias,
} from "../src/alias";
import { ROOM_INFO_NAME_MAX, parseRoomInfo } from "../src/room";

const BASE = "https://frecu.test";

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

function roomStub(id: string) {
  return env.ROOMS.get(env.ROOMS.idFromName(id));
}

function worker(): Fetcher {
  return exports.default as unknown as Fetcher;
}

/** Socket de prueba con cola de mensajes y de cierre. */
class TestSocket {
  readonly messages: string[] = [];
  private waiters: Array<() => void> = [];
  closed: { code: number; reason: string } | undefined;

  constructor(readonly ws: WebSocket) {
    ws.accept();
    ws.addEventListener("message", (e) => {
      this.messages.push(e.data as string);
      this.wake();
    });
    ws.addEventListener("close", (e) => {
      this.closed = { code: e.code, reason: e.reason };
      this.wake();
    });
  }

  send(data: string | object): void {
    this.ws.send(typeof data === "string" ? data : JSON.stringify(data));
  }

  async nextJson(): Promise<Record<string, unknown>> {
    await until(() => this.messages.length > 0, "un mensaje", this.waiters);
    return JSON.parse(this.messages.shift()!);
  }

  async waitClosed(): Promise<{ code: number; reason: string }> {
    await until(() => this.closed !== undefined, "el cierre", this.waiters);
    return this.closed!;
  }

  private wake(): void {
    const ws = this.waiters;
    this.waiters = [];
    for (const w of ws) w();
  }
}

async function until(
  cond: () => boolean | Promise<boolean>,
  what: string,
  waiters: Array<() => void> = [],
): Promise<void> {
  const deadline = Date.now() + 2000;
  while (!(await cond())) {
    if (Date.now() > deadline) throw new Error(`Se esperaba ${what}`);
    await new Promise<void>((resolve) => {
      waiters.push(resolve);
      setTimeout(resolve, 50);
    });
  }
}

let ipCounter = 0;
function newIp(): string {
  ipCounter += 1;
  return `198.51.${Math.floor(ipCounter / 250) + 40}.${(ipCounter % 250) + 1}`;
}

function fetchWorker(path: string, init: RequestInit = {}): Promise<Response> {
  const headers = new Headers(init.headers);
  if (!headers.has("CF-Connecting-IP")) headers.set("CF-Connecting-IP", newIp());
  return worker().fetch(`${BASE}${path}`, { ...init, headers });
}

async function upgrade(path: string, secret?: string): Promise<Response> {
  return fetchWorker(path, {
    headers: {
      Upgrade: "websocket",
      ...(secret === undefined ? {} : { Authorization: `Bearer ${secret}` }),
    },
  });
}

/** Conecta al anfitrión y devuelve también el alias que le manda el Worker. */
async function connectHost(
  id: string,
  term?: number,
): Promise<{ host: TestSocket; alias: string }> {
  const t = term === undefined ? "" : `?term=${term}`;
  const res = await upgrade(`/rooms/${id}/host${t}`, "mio");
  expect(res.status).toBe(101);
  const host = new TestSocket(res.webSocket!);
  const msg = await host.nextJson();
  expect(msg.t).toBe("alias");
  return { host, alias: msg.alias as string };
}

async function connectGuest(id: string, host: TestSocket): Promise<TestSocket> {
  const res = await upgrade(`/rooms/${id}/guest`);
  expect(res.status).toBe(101);
  const guest = new TestSocket(res.webSocket!);
  // El Durable Object solo avisa al anfitrión tras el `join` (`open` y su `msg`).
  guest.send(JSON.stringify({ type: "join" }));
  expect((await host.nextJson()).t).toBe("open");
  expect((await host.nextJson()).t).toBe("msg");
  return guest;
}

/** Espera a que el alias quede libre (la sala lo libera al cerrarse). */
async function waitReleased(alias: string): Promise<void> {
  await until(async () => (await aliasStub(alias).roomId()) === null, "el alias libre");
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

describe("AC1: el anfitrión recibe el alias de su frecu", () => {
  it("AC1: al conectar recibe {t:alias} con un alias reservado para su sala", async () => {
    const id = newRoomId();
    const { alias } = await connectHost(id, 1);
    expect(alias).toMatch(/^[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{6}$/);
    expect(await aliasStub(alias).roomId()).toBe(id);
    expect(await roomStub(id).publicInfo()).toEqual({ room: id, alias });
  });

  it("AC1: el sobre tiene la forma del fixture de contrato", async () => {
    expect(Object.keys(aliasFixture).sort()).toEqual(["alias", "t"]);
    expect(aliasFixture.t).toBe("alias");
    expect(normalizeAlias(aliasFixture.alias)).toBe(aliasFixture.alias);
    const { host } = await connectHost(newRoomId(), 1);
    expect(host.messages).toEqual([]);
  });

  it("AC1: al reconectar recibe el mismo alias", async () => {
    const id = newRoomId();
    const first = await connectHost(id, 1);
    const again = await connectHost(id, 1);
    expect((await first.host.waitClosed()).code).toBe(4000);
    expect(again.alias).toBe(first.alias);
  });

  it("AC1: el sucesor de un traspaso recibe el mismo alias", async () => {
    const id = newRoomId();
    const first = await connectHost(id, 1);
    first.host.ws.close(1000, "se fue");
    await first.host.waitClosed();
    const heir = await connectHost(id, 2);
    expect(heir.alias).toBe(first.alias);
    expect(await aliasStub(first.alias).roomId()).toBe(id);
  });

  it("AC1: un anfitrión sin turno (app anterior) también recibe su alias", async () => {
    const { alias } = await connectHost(newRoomId());
    expect(normalizeAlias(alias)).toBe(alias);
  });
});

describe("AC2: el alias se libera al cerrarse la frecu", () => {
  it("AC2: si vence la gracia sin sucesor, el alias queda libre", async () => {
    const id = newRoomId();
    const { host, alias } = await connectHost(id, 1);
    host.ws.close(1000, "se fue");
    await host.waitClosed();
    // En la gracia el alias sigue siendo de la sala.
    await new Promise((resolve) => setTimeout(resolve, 100));
    expect(await aliasStub(alias).roomId()).toBe(id);

    expect(await runDurableObjectAlarm(roomStub(id))).toBe(true);
    await waitReleased(alias);
    expect(await roomStub(id).publicInfo()).toEqual({ room: id });
    // Libre, otra sala puede reservarlo.
    const other = newRoomId();
    expect(await reserveAlias(env.ALIAS, other, () => alias)).toBe(alias);
  });

  it("AC2: si cae un anfitrión sin turno, el alias queda libre", async () => {
    const id = newRoomId();
    const { host, alias } = await connectHost(id);
    host.ws.close(1000, "se fue");
    await waitReleased(alias);
  });

  it("AC2: al volver tras el cierre, la sala recibe un alias nuevo reservado", async () => {
    const id = newRoomId();
    const first = await connectHost(id);
    first.host.ws.close(1000, "se fue");
    await waitReleased(first.alias);
    const again = await connectHost(id);
    expect(await aliasStub(again.alias).roomId()).toBe(id);
  });
});

describe("AC3: datos públicos de la frecu con room_info", () => {
  it("AC3: guarda el nombre y la nota sin reenviarlos a los invitados", async () => {
    const id = newRoomId();
    const { host, alias } = await connectHost(id, 1);
    const guest = await connectGuest(id, host);
    host.send(roomInfoFixture);
    await until(
      async () => (await roomStub(id).publicInfo())?.name !== undefined,
      "los datos públicos",
    );
    expect(await roomStub(id).publicInfo()).toEqual({
      room: id,
      alias,
      name: "Ruta del domingo",
      n: 16,
    });
    await new Promise((resolve) => setTimeout(resolve, 100));
    expect(guest.messages).toEqual([]);
  });

  it("AC3: el fixture de contrato lleva solo t, name y n", () => {
    expect(Object.keys(roomInfoFixture).sort()).toEqual(["n", "name", "t"]);
    expect(parseRoomInfo(roomInfoFixture)).toEqual({ name: "Ruta del domingo", n: 16 });
  });

  it("AC3: descarta lo que no es un nombre o una nota válidos", () => {
    expect(parseRoomInfo({ t: "room_info", name: "  Ruta  ", n: 0 })).toEqual({ name: "Ruta", n: 0 });
    expect(parseRoomInfo({ t: "room_info", name: "   ", n: 24 })).toEqual({});
    expect(parseRoomInfo({ t: "room_info", name: 7, n: 1.5 })).toEqual({});
    expect(parseRoomInfo({ t: "room_info", n: -1, code: "7788" })).toEqual({});
    const long = "ñ".repeat(ROOM_INFO_NAME_MAX + 10);
    expect(parseRoomInfo({ t: "room_info", name: long }).name).toBe("ñ".repeat(ROOM_INFO_NAME_MAX));
  });

  it("AC3: un room_info nuevo reemplaza al anterior y el sucesor lo conserva", async () => {
    const id = newRoomId();
    const first = await connectHost(id, 1);
    first.host.send({ t: "room_info", name: "Ruta", n: 4 });
    first.host.send({ t: "room_info", name: "Ruta del domingo", n: 16 });
    await until(
      async () => (await roomStub(id).publicInfo())?.n === 16,
      "el último room_info",
    );
    first.host.ws.close(1000, "se fue");
    await first.host.waitClosed();
    await connectHost(id, 2);
    expect(await roomStub(id).publicInfo()).toMatchObject({ name: "Ruta del domingo", n: 16 });
  });
});

/** Abre una frecu con alias y publica su nombre y su nota. */
async function openRoom(
  info: Record<string, unknown> = { name: "Ruta del domingo", n: 16 },
): Promise<{ id: string; host: TestSocket; alias: string }> {
  const id = newRoomId();
  const { host, alias } = await connectHost(id, 1);
  host.send({ t: "room_info", ...info });
  await until(
    async () => Object.keys((await roomStub(id).publicInfo()) ?? {}).length > 2,
    "los datos públicos",
  );
  return { id, host, alias };
}

/** Un alias válido que ninguna sala tiene. */
function unusedAlias(): string {
  return randomAlias();
}

describe("AC3: GET /a/<alias>", () => {
  it("AC3: responde el id de sala, el nombre y la nota, sin caché ni el código", async () => {
    const { id, alias } = await openRoom();
    const res = await fetchWorker(`/a/${alias}`);
    expect(res.status).toBe(200);
    expect(res.headers.get("Content-Type")).toContain("application/json");
    expect(res.headers.get("Cache-Control")).toBe("no-store");
    expect(await res.json()).toEqual({ room: id, name: "Ruta del domingo", n: 16 });
  });

  it("AC3: no importan las mayúsculas", async () => {
    const { id, alias } = await openRoom();
    const res = await fetchWorker(`/a/${alias.toLowerCase()}`);
    expect(res.status).toBe(200);
    expect(((await res.json()) as { room: string }).room).toBe(id);
  });

  it("AC3: sin room_info (app anterior) responde solo el id de sala", async () => {
    const id = newRoomId();
    const { alias } = await connectHost(id, 1);
    const res = await fetchWorker(`/a/${alias}`);
    expect(await res.json()).toEqual({ room: id });
  });

  it("AC3: un alias que no existe responde 404 y uno mal formado, 400", async () => {
    expect((await fetchWorker(`/a/${unusedAlias()}`)).status).toBe(404);
    for (const bad of ["7KQ2X", "OKQ2X9", "7KQ2X9A", "%3Cb%3E"]) {
      expect((await fetchWorker(`/a/${bad}`)).status).toBe(400);
    }
    const post = await fetchWorker(`/a/${unusedAlias()}`, { method: "POST" });
    expect(post.status).toBe(405);
  });

  it("AC3: un alias que la sala ya no reconoce responde 404 y queda libre", async () => {
    const alias = unusedAlias();
    // Reservado para una sala que nunca lo guardó.
    expect(await aliasStub(alias).claim(newRoomId())).toBe(true);
    expect((await fetchWorker(`/a/${alias}`)).status).toBe(404);
    expect(await aliasStub(alias).roomId()).toBeNull();
  });
});

describe("AC2: el alias de una frecu cerrada", () => {
  it("AC2: tras cerrarse la frecu, GET /a/<alias> responde 404", async () => {
    const { id, host, alias } = await openRoom();
    host.ws.close(1000, "se fue");
    await host.waitClosed();
    await new Promise((resolve) => setTimeout(resolve, 100));
    // En la gracia sigue al aire.
    expect((await fetchWorker(`/a/${alias}`)).status).toBe(200);
    await runDurableObjectAlarm(roomStub(id));
    await waitReleased(alias);
    expect((await fetchWorker(`/a/${alias}`)).status).toBe(404);
  });
});

describe("AC4: GET /<alias> con vista previa", () => {
  function meta(html: string, property: string): string | undefined {
    const tag = html.match(new RegExp(`<meta property="${property}" content="([^"]*)"`));
    return tag?.[1];
  }

  it("AC4: sirve la página del invitado con og:title, og:description y og:image", async () => {
    const { alias } = await openRoom();
    const res = await fetchWorker(`/${alias}`);
    expect(res.status).toBe(200);
    expect(res.headers.get("Content-Type")).toContain("text/html");
    expect(res.headers.get("Cache-Control")).toBe("no-store");
    expect(res.headers.get("Content-Security-Policy")).toContain("script-src 'self'");
    const html = await res.text();
    expect(html).toContain('<main class="gw" id="app">');
    expect(meta(html, "og:title")).toBe("Ruta del domingo · Mi₅");
    expect(meta(html, "og:description")).toBe(
      "Te invitaron a una frecu. Entra desde el navegador o con la app Frecu.",
    );
    expect(meta(html, "og:image")).toBe("https://frecu.app/og.png");
    expect(html).toContain("<title>Ruta del domingo · Mi₅</title>");
    // Ni el id de sala ni nada que no sea público.
    expect(html).not.toMatch(/[0-9a-f]{32}/);
  });

  it("AC4: también en minúsculas", async () => {
    const { alias } = await openRoom({ name: "Sur", n: 0 });
    const html = await (await fetchWorker(`/${alias.toLowerCase()}`)).text();
    expect(meta(html, "og:title")).toBe("Sur · Do₄");
  });

  it("AC4: escapa el nombre en las metas y en el título", async () => {
    const { alias } = await openRoom({ name: `"><script>alert(1)</script>&'`, n: 9 });
    const html = await (await fetchWorker(`/${alias}`)).text();
    expect(html).not.toContain("<script>alert");
    expect(meta(html, "og:title")).toBe(
      "&quot;&gt;&lt;script&gt;alert(1)&lt;/script&gt;&amp;&#39; · La₄",
    );
    expect(html).toContain("<title>&quot;&gt;&lt;script&gt;alert(1)&lt;/script&gt;&amp;&#39; · La₄</title>");
  });

  it("AC4: sin nota, el título es solo el nombre; sin datos, «Frecu»", async () => {
    const named = await openRoom({ name: "Ruta" });
    expect(meta(await (await fetchWorker(`/${named.alias}`)).text(), "og:title")).toBe("Ruta");
    const id = newRoomId();
    const { alias } = await connectHost(id, 1);
    expect(meta(await (await fetchWorker(`/${alias}`)).text(), "og:title")).toBe("Frecu");
  });

  it("AC12: un alias que no existe responde 404 con caché pública de 10 s y HTML del invitado", async () => {
    const res = await fetchWorker(`/${unusedAlias()}`);
    expect(res.status).toBe(404);
    expect(res.headers.get("Cache-Control")).toBe("public, max-age=10");
    const html = await res.text();
    expect(meta(html, "og:title")).toBe("Frecu");
    expect(meta(html, "og:description")).toBe(
      "Te invitaron a una frecu. Entra desde el navegador o con la app Frecu.",
    );
    expect(meta(html, "og:image")).toBe("https://frecu.app/og.png");
  });

  it("AC12: HEAD en alias inexistente responde 404 sin cuerpo; otros métodos, 405; lo que no es alias, 404", async () => {
    const alias = unusedAlias();
    const head = await fetchWorker(`/${alias}`, { method: "HEAD" });
    expect(head.status).toBe(404);
    expect(head.headers.get("Cache-Control")).toBe("public, max-age=10");
    expect(await head.text()).toBe("");
    expect((await fetchWorker(`/${alias}`, { method: "POST" })).status).toBe(405);
    for (const other of ["7KQ2X", "OKQ2X9", "rooms", "a", "j"]) {
      expect((await fetchWorker(`/${other}`)).status).toBe(404);
    }
  });
});

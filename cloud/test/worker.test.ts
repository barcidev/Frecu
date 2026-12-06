import { env, exports } from "cloudflare:workers";
import { runDurableObjectAlarm, runInDurableObject } from "cloudflare:test";
import { afterEach, describe, expect, it, vi } from "vitest";
import { CLOUDFLARE_STUN, TURN_API } from "../src/turn";
import { BEAT, BEAT_ACK, MAX_GUESTS, MAX_PENDING_GUESTS, sha256Hex } from "../src/room";

const BASE = "https://frecu.test";

let counter = 0;
/** Un id de sala nuevo por prueba (32 hex). */
function newRoomId(): string {
  counter += 1;
  return `${Date.now().toString(16)}${counter.toString(16)}`
    .padStart(32, "0")
    .slice(-32);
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

  /** Espera el siguiente mensaje (texto). */
  async next(): Promise<string> {
    await this.until(() => this.messages.length > 0, "un mensaje");
    return this.messages.shift()!;
  }

  async nextJson(): Promise<Record<string, unknown>> {
    return JSON.parse(await this.next());
  }

  async waitClosed(): Promise<{ code: number; reason: string }> {
    await this.until(() => this.closed !== undefined, "el cierre");
    return this.closed!;
  }

  private wake(): void {
    const ws = this.waiters;
    this.waiters = [];
    for (const w of ws) w();
  }

  private async until(cond: () => boolean, what: string): Promise<void> {
    const deadline = Date.now() + 2000;
    while (!cond()) {
      if (Date.now() > deadline) throw new Error(`Se esperaba ${what}`);
      await new Promise<void>((resolve) => {
        this.waiters.push(resolve);
        setTimeout(resolve, 50);
      });
    }
  }
}

async function upgrade(
  path: string,
  headers: Record<string, string> = {},
): Promise<Response> {
  return worker().fetch(`${BASE}${path}`, {
    headers: {
      Upgrade: "websocket",
      "CF-Connecting-IP": newIp(),
      ...headers,
    },
  });
}

async function connectHost(
  id: string,
  secret = "secreto",
  headers: Record<string, string> = {},
  query = "",
): Promise<TestSocket> {
  const qs = query ? `?${query.replace(/^[?&]/, "")}` : "";
  const res = await upgrade(`/rooms/${id}/host${qs}`, {
    Authorization: `Bearer ${secret}`,
    ...headers,
  });
  expect(res.status).toBe(101);
  const host = new TestSocket(res.webSocket!);
  // Lo primero que recibe es el alias de su frecu (test/alias.test.ts).
  expect((await host.nextJson()).t).toBe("alias");
  return host;
}

async function connectGuest(
  id: string,
  ip = newIp(),
): Promise<TestSocket> {
  const res = await upgrade(`/rooms/${id}/guest`, { "CF-Connecting-IP": ip });
  expect(res.status).toBe(101);
  return new TestSocket(res.webSocket!);
}

/** El `join` con que todo invitado empieza (el Durable Object solo mira `type`). */
const JOIN = JSON.stringify({ type: "join", displayName: "Ana", accessCode: "1234", protocolVersion: 2 });

/**
 * Conecta un invitado, envía su `join` y devuelve también su id `c` según el
 * anfitrión (que recibe `open` y el `msg` con el `join`).
 */
async function joinGuest(
  id: string,
  host: TestSocket,
  ip?: string,
): Promise<{ guest: TestSocket; c: string }> {
  const guest = await connectGuest(id, ip);
  guest.send(JOIN);
  const open = await host.nextJson();
  expect(open.t).toBe("open");
  expect(await host.nextJson()).toEqual({ t: "msg", c: open.c, d: JOIN });
  return { guest, c: open.c as string };
}

/** Admite a un invitado y espera a que el DO registre `admitted`. */
async function admitGuest(id: string, host: TestSocket, c: string, ip: string): Promise<void> {
  host.send({ t: "admit", c });
  const deadline = Date.now() + 2000;
  while ((await roomStub(id).turnAccess(ip)).kind !== "member") {
    if (Date.now() > deadline) throw new Error("Se esperaba admit en Room");
    await new Promise((r) => setTimeout(r, 10));
  }
}

function roomStub(id: string) {
  return env.ROOMS.get(env.ROOMS.idFromName(id));
}

/** Da por vencido el plazo del `join` de los sockets pendientes de la sala. */
async function expirePending(id: string): Promise<void> {
  await runInDurableObject(roomStub(id), (_room, state) => {
    for (const ws of state.getWebSockets("guest")) {
      const att = ws.deserializeAttachment() as Record<string, unknown>;
      if (att.pending) ws.serializeAttachment({ ...att, at: 0 });
    }
  });
}

/** `POST /rooms/<id>/turn` desde [ip]. */
function postTurn(id: string, ip: string): Promise<Response> {
  return worker().fetch(`${BASE}/rooms/${id}/turn`, {
    method: "POST",
    headers: { "CF-Connecting-IP": ip },
  });
}

/** Cuántas veces se llamó a la API de TURN de Cloudflare. */
function turnApiCalls(spy: ReturnType<typeof mockTurnApi>): number {
  return spy.mock.calls.filter(([input]) =>
    String(input instanceof Request ? input.url : input).startsWith(TURN_API),
  ).length;
}

let ipCounter = 0;
/** Una IP de documentación distinta por llamada (el límite va por IP). */
function newIp(): string {
  ipCounter += 1;
  return `198.51.${Math.floor(ipCounter / 250)}.${(ipCounter % 250) + 1}`;
}

/** Intercepta solo las llamadas a la API de TURN de Cloudflare. */
function mockTurnApi(reply: () => Response) {
  const realFetch = globalThis.fetch;
  return vi
    .spyOn(globalThis, "fetch")
    .mockImplementation(async (input, init) => {
      const url = input instanceof Request ? input.url : String(input);
      return url.startsWith(TURN_API) ? reply() : realFetch(input, init);
    });
}

afterEach(() => {
  vi.restoreAllMocks();
});

describe("ids de sala", () => {
  it("rechaza un id que no son 32 hex con 400", async () => {
    for (const bad of ["abc", "g".repeat(32), "A".repeat(32), "0".repeat(33)]) {
      expect((await upgrade(`/rooms/${bad}/host`, { Authorization: "Bearer s" })).status).toBe(400);
      expect((await upgrade(`/rooms/${bad}/guest`)).status).toBe(400);
      const turn = await worker().fetch(`${BASE}/rooms/${bad}/turn`, {
        method: "POST",
      });
      expect(turn.status).toBe(400);
      expect((await worker().fetch(`${BASE}/j/${bad}`)).status).toBe(400);
    }
  });

  it("pide upgrade de WebSocket (426) en host y guest", async () => {
    const id = newRoomId();
    const res = await worker().fetch(`${BASE}/rooms/${id}/host`, {
      headers: { Authorization: "Bearer s", "CF-Connecting-IP": newIp() },
    });
    expect(res.status).toBe(426);
  });
});

describe("anfitrión", () => {
  it("el primero reclama la sala", async () => {
    const id = newRoomId();
    const host = await connectHost(id, "mio");
    expect(host.closed).toBeUndefined();
  });

  it("otro anfitrión con secreto ajeno recibe 403", async () => {
    const id = newRoomId();
    await connectHost(id, "mio");
    const res = await upgrade(`/rooms/${id}/host`, { Authorization: "Bearer ajeno" });
    expect(res.status).toBe(403);
  });

  it("el reclamo sobrevive a la desconexión del anfitrión", async () => {
    const id = newRoomId();
    const host = await connectHost(id, "mio");
    host.ws.close(1000, "adiós");
    await host.waitClosed();
    const res = await upgrade(`/rooms/${id}/host`, { Authorization: "Bearer ajeno" });
    expect(res.status).toBe(403);
  });

  it("AC6: sin secreto Bearer o con ?secret= en query responde 401", async () => {
    const id = newRoomId();
    expect((await upgrade(`/rooms/${id}/host`)).status).toBe(401);
    expect((await upgrade(`/rooms/${id}/host?secret=mio`)).status).toBe(401);
  });

  it("reconectar con el mismo secreto reemplaza la conexión anterior", async () => {
    const id = newRoomId();
    const first = await connectHost(id, "mio");
    const { guest: oldGuest } = await joinGuest(id, first);

    const second = await connectHost(id, "mio");
    expect((await first.waitClosed()).code).toBe(4000);
    await oldGuest.waitClosed();

    // El anfitrión nuevo sigue recibiendo invitados.
    const { guest, c } = await joinGuest(id, second);
    guest.send("hola");
    expect(await second.nextJson()).toEqual({ t: "msg", c, d: "hola" });
  });
});

describe("invitados", () => {
  it("sin anfitrión conectado reciben 404", async () => {
    const id = newRoomId();
    expect((await upgrade(`/rooms/${id}/guest`)).status).toBe(404);
  });

  it("AC3: el anfitrión recibe open con c y k (hash de red n)", async () => {
    const id = newRoomId();
    const host = await connectHost(id);
    const guest = await connectGuest(id, "198.51.100.4");
    guest.send(JOIN);
    const open = await host.nextJson();
    const k = (await sha256Hex("4:198.51.100.4")).slice(0, 16);
    expect(open).toEqual({ t: "open", c: expect.any(String), k });
    expect((open.c as string).length).toBeGreaterThan(0);
  });

  it("cada invitado tiene su propio c", async () => {
    const id = newRoomId();
    const host = await connectHost(id);
    const a = await joinGuest(id, host);
    const b = await joinGuest(id, host);
    expect(a.c).not.toBe(b.c);
  });

  it("los mensajes del invitado llegan al anfitrión en un sobre msg", async () => {
    const id = newRoomId();
    const host = await connectHost(id);
    const { guest, c } = await joinGuest(id, host);
    const text = JSON.stringify({ type: "hello", name: "Ana" });
    guest.send(text);
    expect(await host.nextJson()).toEqual({ t: "msg", c, d: text });
  });

  it("el anfitrión le habla a un invitado concreto con d tal cual", async () => {
    const id = newRoomId();
    const host = await connectHost(id);
    const a = await joinGuest(id, host);
    const b = await joinGuest(id, host);
    host.send({ t: "msg", c: b.c, d: '{"type":"welcome"}' });
    expect(await b.guest.next()).toBe('{"type":"welcome"}');
    // a no recibe nada: los invitados no se oyen entre sí.
    a.guest.send("ping");
    expect(await host.nextJson()).toEqual({ t: "msg", c: a.c, d: "ping" });
    expect(a.guest.messages).toEqual([]);
  });

  it("el anfitrión cierra a un invitado con close", async () => {
    const id = newRoomId();
    const host = await connectHost(id);
    const { guest, c } = await joinGuest(id, host);
    host.send({ t: "close", c });
    await guest.waitClosed();
  });

  it("al irse un invitado el anfitrión recibe close", async () => {
    const id = newRoomId();
    const host = await connectHost(id);
    const { guest, c } = await joinGuest(id, host);
    guest.ws.close(1000, "me voy");
    expect(await host.nextJson()).toEqual({ t: "close", c });
  });

  it("si cae el anfitrión se cierran todos los invitados", async () => {
    const id = newRoomId();
    const host = await connectHost(id);
    const a = await joinGuest(id, host);
    const b = await joinGuest(id, host);
    host.ws.close(1000, "fin");
    expect((await a.guest.waitClosed()).code).toBe(1001);
    expect((await b.guest.waitClosed()).code).toBe(1001);
    expect((await upgrade(`/rooms/${id}/guest`)).status).toBe(404);
  });

  it("cierra al invitado que manda más de 64 KB", async () => {
    const id = newRoomId();
    const host = await connectHost(id);
    const { guest, c } = await joinGuest(id, host);
    guest.send("x".repeat(64 * 1024 + 1));
    expect((await guest.waitClosed()).code).toBe(1009);
    expect(await host.nextJson()).toEqual({ t: "close", c });
  });

  it(`admite como máximo ${MAX_GUESTS} invitados a la vez`, async () => {
    const id = newRoomId();
    const host = await connectHost(id);
    for (let i = 0; i < MAX_GUESTS; i++) await joinGuest(id, host);
    expect((await upgrade(`/rooms/${id}/guest`)).status).toBe(503);
  });
});

describe("plazas y latido", () => {
  it("AC1: el anfitrión no recibe open hasta el join, y luego open y el msg", async () => {
    const id = newRoomId();
    const host = await connectHost(id);
    const guest = await connectGuest(id);
    // Sin join, nada llega al anfitrión: un mensaje propio del anfitrión
    // (ida y vuelta por el Durable Object) se procesa antes.
    host.send({ t: "room_info", name: "Ruta" });
    await new Promise((r) => setTimeout(r, 100));
    expect(host.messages).toEqual([]);
    guest.send(JOIN);
    const open = await host.nextJson();
    expect(open).toMatchObject({ t: "open", c: expect.any(String) });
    expect(await host.nextJson()).toEqual({ t: "msg", c: open.c, d: JOIN });
  });

  it("AC1: si el primer mensaje no es un join, cierra con 1008 sin avisar al anfitrión", async () => {
    const id = newRoomId();
    const host = await connectHost(id);
    const guest = await connectGuest(id);
    guest.send({ type: "ping", timestamp: 1 });
    expect((await guest.waitClosed()).code).toBe(1008);
    // El siguiente invitado es lo primero que oye el anfitrión.
    const { c } = await joinGuest(id, host);
    expect(c).toEqual(expect.any(String));
    expect(host.messages).toEqual([]);
  });

  it("AC2: un socket sin join a los 10 s se cierra con 1008 y el anfitrión no recibe nada", async () => {
    const id = newRoomId();
    const host = await connectHost(id);
    const guest = await connectGuest(id);
    await expirePending(id);
    expect(await runDurableObjectAlarm(roomStub(id))).toBe(true);
    expect((await guest.waitClosed()).code).toBe(1008);
    await joinGuest(id, host);
    expect(host.messages).toEqual([]);
  });

  it("AC2: la alarma no cierra a quien ya envió su join ni a un pendiente en plazo", async () => {
    const id = newRoomId();
    const host = await connectHost(id);
    const { guest: joined } = await joinGuest(id, host);
    const pending = await connectGuest(id);
    expect(await runDurableObjectAlarm(roomStub(id))).toBe(true);
    pending.send(JOIN);
    expect((await host.nextJson()).t).toBe("open");
    expect(joined.closed).toBeUndefined();
    expect(pending.closed).toBeUndefined();
  });

  it(`AC3: los pendientes no ocupan plaza y hay un tope de ${MAX_PENDING_GUESTS}`, async () => {
    const id = newRoomId();
    const host = await connectHost(id);
    for (let i = 0; i < MAX_PENDING_GUESTS; i++) await connectGuest(id);
    expect((await upgrade(`/rooms/${id}/guest`)).status).toBe(503);
    // Con los pendientes vencidos y cerrados, vuelve a haber sitio.
    await expirePending(id);
    await runDurableObjectAlarm(roomStub(id));
    for (let i = 0; i < MAX_GUESTS; i++) await joinGuest(id, host);
    expect((await upgrade(`/rooms/${id}/guest`)).status).toBe(503);
  });

  it("AC3: si la sala se llena mientras estaba pendiente, su join cierra con 1013", async () => {
    const id = newRoomId();
    const host = await connectHost(id);
    const late = await connectGuest(id);
    for (let i = 0; i < MAX_GUESTS; i++) await joinGuest(id, host);
    late.send(JOIN);
    expect((await late.waitClosed()).code).toBe(1013);
  });

  it("AC1: un pendiente o no admitido no recibe credenciales TURN hasta admit", async () => {
    const id = newRoomId();
    const host = await connectHost(id, "secreto", { "CF-Connecting-IP": newIp() });
    const ip = newIp();
    const guest = await connectGuest(id, ip);
    const spy = mockTurnApi(() => Response.json({ iceServers: [] }));
    expect((await postTurn(id, ip)).status).toBe(403);
    guest.send(JOIN);
    const open = await host.nextJson();
    expect(open.t).toBe("open");
    // Tras join pero antes de admit sigue rechazado (403).
    expect((await postTurn(id, ip)).status).toBe(403);
    await admitGuest(id, host, open.c as string, ip);
    expect((await postTurn(id, ip)).status).toBe(200);
    expect(turnApiCalls(spy)).toBe(1);
  });

  it("AC4: el beat lo responde el Durable Object sin llegar al anfitrión", async () => {
    expect(BEAT).toBe('{"type":"beat"}');
    expect(BEAT_ACK).toBe('{"type":"beat_ack"}');
    const id = newRoomId();
    const host = await connectHost(id);
    const { guest, c } = await joinGuest(id, host);
    guest.send(BEAT);
    expect(await guest.next()).toBe(BEAT_ACK);
    guest.send("hola");
    expect(await host.nextJson()).toEqual({ t: "msg", c, d: "hola" });
  });

  it("AC4: el beat de un pendiente también se responde y no cuenta como join", async () => {
    const id = newRoomId();
    await connectHost(id);
    const guest = await connectGuest(id);
    guest.send(BEAT);
    expect(await guest.next()).toBe(BEAT_ACK);
    await expirePending(id);
    await runDurableObjectAlarm(roomStub(id));
    expect((await guest.waitClosed()).code).toBe(1008);
  });
});

describe("TURN", () => {
  it("responde 404 si la sala no tiene anfitrión", async () => {
    const id = newRoomId();
    const res = await postTurn(id, newIp());
    expect(res.status).toBe(404);
  });

  it("AC1: pide credenciales a Cloudflare con TTL de 1 h y añade el STUN", async () => {
    const id = newRoomId();
    const hostIp = newIp();
    await connectHost(id, "secreto", { "CF-Connecting-IP": hostIp });
    const turn = {
      urls: ["turn:turn.cloudflare.com:3478?transport=udp"],
      username: "u",
      credential: "p",
    };
    const spy = mockTurnApi(() => Response.json({ iceServers: [turn] }));

    const res = await postTurn(id, hostIp);
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({
      iceServers: [turn, { urls: [CLOUDFLARE_STUN] }],
    });

    const call = spy.mock.calls.find(([input]) =>
      String(input instanceof Request ? input.url : input).startsWith(TURN_API),
    )!;
    expect(String(call[0])).toBe(
      `${TURN_API}/clave-de-prueba/credentials/generate`,
    );
    const init = call[1]!;
    expect(new Headers(init.headers).get("Authorization")).toBe(
      "Bearer secreto-de-prueba",
    );
    expect(JSON.parse(init.body as string)).toEqual({ ttl: 900 });
  });

  it("no duplica el STUN si Cloudflare ya lo trae", async () => {
    const id = newRoomId();
    const hostIp = newIp();
    await connectHost(id, "secreto", { "CF-Connecting-IP": hostIp });
    const servers = [
      { urls: [CLOUDFLARE_STUN, "turn:turn.cloudflare.com:3478"], username: "u", credential: "p" },
    ];
    mockTurnApi(() => Response.json({ iceServers: servers }));
    const res = await postTurn(id, hostIp);
    expect(await res.json()).toEqual({ iceServers: servers });
  });

  it("AC1: una IP sin socket en la sala recibe 403 sin pedir a Cloudflare", async () => {
    const id = newRoomId();
    const host = await connectHost(id, "secreto", { "CF-Connecting-IP": newIp() });
    const guestIp = newIp();
    const { c } = await joinGuest(id, host, guestIp);
    await admitGuest(id, host, c, guestIp);
    const spy = mockTurnApi(() => Response.json({ iceServers: [] }));
    const res = await postTurn(id, newIp());
    expect(res.status).toBe(403);
    expect(turnApiCalls(spy)).toBe(0);
  });

  it("AC1: el anfitrión y un invitado admitido reciben 200 con ttl de 15 min", async () => {
    const id = newRoomId();
    const hostIp = newIp();
    const guestIp = newIp();
    const host = await connectHost(id, "secreto", { "CF-Connecting-IP": hostIp });
    const { c } = await joinGuest(id, host, guestIp);
    await admitGuest(id, host, c, guestIp);
    const spy = mockTurnApi(() => Response.json({ iceServers: [] }));
    expect((await postTurn(id, hostIp)).status).toBe(200);
    expect((await postTurn(id, guestIp)).status).toBe(200);
    expect(turnApiCalls(spy)).toBe(2);
    for (const [input, init] of spy.mock.calls) {
      if (!String(input).startsWith(TURN_API)) continue;
      expect(JSON.parse(init!.body as string)).toEqual({ ttl: 900 });
    }
  });

  it("AC1: un invitado admitido que ya se fue recibe 403", async () => {
    const id = newRoomId();
    const host = await connectHost(id, "secreto", { "CF-Connecting-IP": newIp() });
    const guestIp = newIp();
    const { guest, c } = await joinGuest(id, host, guestIp);
    await admitGuest(id, host, c, guestIp);
    guest.ws.close(1000, "adiós");
    expect((await host.nextJson()).t).toBe("close");
    mockTurnApi(() => Response.json({ iceServers: [] }));
    expect((await postTurn(id, guestIp)).status).toBe(403);
  });

  it("AC2: en un traspaso autorizado, el que toma la frecu recibe 200 y el retirado 403", async () => {
    const id = newRoomId();
    const oldIp = newIp();
    const newHostIp = newIp();
    const oldHost = await connectHost(id, "secreto", { "CF-Connecting-IP": oldIp }, "term=1");
    oldHost.send({ t: "handover", nextTerm: 2, nextHash: await sha256Hex("secreto-2") });
    await new Promise((r) => setTimeout(r, 30));
    await connectHost(id, "secreto-2", { "CF-Connecting-IP": newHostIp }, "term=2");
    mockTurnApi(() => Response.json({ iceServers: [] }));
    expect((await postTurn(id, newHostIp)).status).toBe(200);
    expect((await postTurn(id, oldIp)).status).toBe(403);
  });

  it("AC9: pasado el límite por minuto, la misma IP recibe 429 sin pedir a Cloudflare", async () => {
    const id = newRoomId();
    const ip = newIp();
    await connectHost(id, "secreto", { "CF-Connecting-IP": ip });
    const spy = mockTurnApi(() => Response.json({ iceServers: [] }));
    const statuses: number[] = [];
    for (let i = 0; i < 11; i++) statuses.push((await postTurn(id, ip)).status);
    expect(statuses.slice(0, 10).every((s) => s === 200)).toBe(true);
    expect(statuses[10]).toBe(429);
    expect(turnApiCalls(spy)).toBe(10);
  });

  it("responde 502 si Cloudflare falla", async () => {
    const id = newRoomId();
    const hostIp = newIp();
    await connectHost(id, "secreto", { "CF-Connecting-IP": hostIp });
    mockTurnApi(() => new Response("no", { status: 500 }));
    const res = await postTurn(id, hostIp);
    expect(res.status).toBe(502);
  });
});

describe("página /j", () => {
  /** Directiva de la CSP, sin su nombre. */
  function directive(csp: string, name: string): string {
    const d = csp
      .split(";")
      .map((p) => p.trim())
      .find((p) => p.startsWith(`${name} `));
    return d ? d.slice(name.length + 1) : "";
  }

  it("AC1: sirve la página del invitado con su CSP, sin scripts en línea", async () => {
    const id = newRoomId();
    const res = await worker().fetch(`${BASE}/j/${id}`);
    expect(res.status).toBe(200);
    expect(res.headers.get("Content-Type")).toContain("text/html");
    expect(res.headers.get("Referrer-Policy")).toBe("no-referrer");
    expect(res.headers.get("X-Content-Type-Options")).toBe("nosniff");
    expect(res.headers.get("Permissions-Policy")).toContain("microphone=(self)");

    const csp = res.headers.get("Content-Security-Policy") ?? "";
    expect(directive(csp, "default-src")).toBe("'none'");
    expect(directive(csp, "script-src")).toBe("'self'");
    expect(directive(csp, "font-src")).toBe("'self'");
    expect(directive(csp, "connect-src")).toBe("'self' wss://frecu.test");
    expect(directive(csp, "frame-ancestors")).toBe("'none'");
    expect(csp).not.toMatch(/script-src[^;]*unsafe-inline/);

    const html = await res.text();
    expect(html).toContain('<main class="gw" id="app">');
    expect(html).toContain('src="/invitado.js"');
    // Nada en línea: todo <script> carga un archivo y no hay manejadores on…=.
    for (const tag of html.match(/<script\b[^>]*>/g) ?? []) {
      expect(tag).toMatch(/\ssrc="\//);
    }
    expect(html).not.toMatch(/\son[a-z]+=/);
    // Nada de terceros: ninguna URL absoluta.
    expect(html).not.toMatch(/(src|href)="(https?:)?\/\//);
    // El servidor no toca la página: el id y el código se leen en el navegador.
    expect(html).not.toContain(id);
  });

  it("AC1: HEAD también responde la página; otros métodos, 405", async () => {
    const id = newRoomId();
    const head = await worker().fetch(`${BASE}/j/${id}`, { method: "HEAD" });
    expect(head.status).toBe(200);
    expect(head.headers.get("Content-Security-Policy")).toContain("script-src 'self'");
    const post = await worker().fetch(`${BASE}/j/${id}`, { method: "POST" });
    expect(post.status).toBe(405);
  });

  it("AC1: los scripts, estilos y fuentes que pide la página salen del mismo Worker", async () => {
    const html = await (await worker().fetch(`${BASE}/j/${newRoomId()}`)).text();
    const paths = [...html.matchAll(/(?:src|href)="(\/[^"]*)"/g)].map((m) => m[1]);
    expect(paths).toEqual(
      expect.arrayContaining([
        "/invitado.js",
        "/invitado.css",
        "/fuentes.css",
        "/vendor/engine.js",
        "/vendor/components.js",
        "/vendor/base.css",
        "/vendor/ui.css",
        "/vendor/screens.css",
      ]),
    );
    const css = await (await env.ASSETS.fetch(`${BASE}/fuentes.css`)).text();
    const fonts = [...css.matchAll(/url\('([^']+)'\)/g)].map((m) => `/${m[1]}`);
    expect(fonts).toHaveLength(3);
    for (const path of [...paths, ...fonts]) {
      const res = await env.ASSETS.fetch(`${BASE}${path}`);
      expect(res.status, path).toBe(200);
      await res.body?.cancel();
    }
    for (const lic of ["archivo", "martianmono", "doto"]) {
      const res = await env.ASSETS.fetch(`${BASE}/fonts/${lic}/OFL.txt`);
      expect(res.status, lic).toBe(200);
      await res.body?.cancel();
    }
  });
});

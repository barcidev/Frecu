// AC2: CUANDO el Worker recibe el cierre `4001` del anfitrión vigente ENTONCES cierra a todos los invitados sin `host_lost` ni gracia, libera el alias, responde `404` a invitados nuevos y `410` a cualquier anfitrión que llegue después, aunque traiga el mismo secreto y un turno mayor.
// AC3: CUANDO el socket del anfitrión con turno se cierra con otro código ENTONCES el Worker sigue como hoy: `host_lost` a los invitados y gracia para el sucesor.
import { env, exports } from "cloudflare:workers";
import { describe, expect, it } from "vitest";
import { HOST_CLOSED_CODE } from "../src/room";

const BASE = "https://frecu.test";

let counter = 0;
/** Un id de sala nuevo por prueba (32 hex). */
function newRoomId(): string {
  counter += 1;
  return `${Date.now().toString(16)}cd${counter.toString(16)}`
    .padStart(32, "0")
    .slice(-32);
}

function worker(): Fetcher {
  return exports.default as unknown as Fetcher;
}

/** Espera a que [cond] se cumpla, como mucho 2 s. */
async function until(
  cond: () => boolean | Promise<boolean>,
  what: string,
  register: (wake: () => void) => void = () => {},
): Promise<void> {
  const deadline = Date.now() + 2000;
  while (!(await cond())) {
    if (Date.now() > deadline) throw new Error(`Se esperaba ${what}`);
    await new Promise<void>((resolve) => {
      register(resolve);
      setTimeout(resolve, 50);
    });
  }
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

  send(data: string): void {
    this.ws.send(data);
  }

  async nextJson(): Promise<Record<string, unknown>> {
    await until(() => this.messages.length > 0, "un mensaje", (w) => this.waiters.push(w));
    return JSON.parse(this.messages.shift()!);
  }

  async waitClosed(): Promise<{ code: number; reason: string }> {
    await until(() => this.closed !== undefined, "el cierre", (w) => this.waiters.push(w));
    return this.closed!;
  }

  private wake(): void {
    const ws = this.waiters;
    this.waiters = [];
    for (const w of ws) w();
  }
}

let ipCounter = 0;
function newIp(): string {
  ipCounter += 1;
  return `198.51.${Math.floor(ipCounter / 250) + 20}.${(ipCounter % 250) + 1}`;
}

async function upgrade(path: string, secret?: string): Promise<Response> {
  return worker().fetch(`${BASE}${path}`, {
    headers: {
      Upgrade: "websocket",
      "CF-Connecting-IP": newIp(),
      ...(secret === undefined ? {} : { Authorization: `Bearer ${secret}` }),
    },
  });
}

function hostPath(id: string, term: number): string {
  return `/rooms/${id}/host?term=${term}`;
}

/** Conecta al anfitrión y devuelve también el alias que le manda el Worker. */
async function connectHost(id: string, term: number): Promise<{ host: TestSocket; alias: string }> {
  const res = await upgrade(hostPath(id, term), "mio");
  expect(res.status).toBe(101);
  const host = new TestSocket(res.webSocket!);
  const msg = await host.nextJson();
  expect(msg.t).toBe("alias");
  return { host, alias: msg.alias as string };
}

/** Conecta un invitado y devuelve el id con que lo ve el anfitrión. */
async function joinGuest(id: string, host: TestSocket): Promise<{ guest: TestSocket; c: string }> {
  const res = await upgrade(`/rooms/${id}/guest`);
  expect(res.status).toBe(101);
  const guest = new TestSocket(res.webSocket!);
  // El Durable Object solo avisa al anfitrión tras el `join` (`open` y su `msg`).
  guest.send(JSON.stringify({ type: "join" }));
  const open = await host.nextJson();
  expect(open.t).toBe("open");
  expect((await host.nextJson()).t).toBe("msg");
  return { guest, c: open.c as string };
}

function aliasStub(alias: string) {
  return env.ALIAS.get(env.ALIAS.idFromName(alias));
}

describe("cierre a propósito del anfitrión", () => {
  it("AC2: el código de cierre a propósito es 4001", () => {
    expect(HOST_CLOSED_CODE).toBe(4001);
  });

  it("AC2: con 4001 la sala se cierra para todos, sin host_lost, y libera el alias", async () => {
    const id = newRoomId();
    const { host, alias } = await connectHost(id, 1);
    const a = await joinGuest(id, host);
    const b = await joinGuest(id, host);

    // El servidor del anfitrión difunde `room_closed` y cierra a cada uno.
    const closed = JSON.stringify({ type: "room_closed", reason: "host_closed" });
    for (const { c } of [a, b]) {
      host.send(JSON.stringify({ t: "msg", c, d: closed }));
      host.send(JSON.stringify({ t: "close", c }));
    }
    host.ws.close(HOST_CLOSED_CODE, "Frecu cerrada");

    for (const { guest } of [a, b]) {
      await guest.waitClosed();
      expect(guest.messages).toEqual([closed]);
    }
    await until(async () => (await aliasStub(alias).roomId()) === null, "el alias libre");
    expect((await upgrade(`/rooms/${id}/guest`)).status).toBe(404);
  });

  it("AC2: con 4001 cierra también a los invitados que el anfitrión no cerró", async () => {
    const id = newRoomId();
    const { host } = await connectHost(id, 1);
    const { guest } = await joinGuest(id, host);

    host.ws.close(HOST_CLOSED_CODE, "Frecu cerrada");

    expect((await guest.waitClosed()).code).toBe(1000);
    expect(guest.messages).toEqual([]);
  });

  it("AC2: tras 4001 nadie retoma la sala, ni con el mismo secreto y un turno mayor", async () => {
    const id = newRoomId();
    const { host } = await connectHost(id, 1);
    const { guest } = await joinGuest(id, host);
    host.ws.close(HOST_CLOSED_CODE, "Frecu cerrada");
    await guest.waitClosed();

    expect((await upgrade(hostPath(id, 2), "mio")).status).toBe(410);
    expect((await upgrade(hostPath(id, 1), "mio")).status).toBe(410);
  });

  it("AC3: con otro código sigue la gracia y llega host_lost", async () => {
    const id = newRoomId();
    const { host } = await connectHost(id, 1);
    const { guest } = await joinGuest(id, host);

    host.ws.close(1000, "se fue");

    expect(await guest.nextJson()).toEqual({ t: "host_lost" });
    expect(guest.closed).toBeUndefined();
    // El sucesor con un turno mayor la toma.
    const next = await upgrade(hostPath(id, 2), "mio");
    expect(next.status).toBe(101);
    new TestSocket(next.webSocket!).ws.close(HOST_CLOSED_CODE, "fin");
  });
});

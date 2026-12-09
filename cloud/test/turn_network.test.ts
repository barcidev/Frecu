import { env, exports } from "cloudflare:workers";
import { runInDurableObject } from "cloudflare:test";
import { afterEach, describe, expect, it, vi } from "vitest";
import { MAX_GUESTS, TURN_GRANTS_PER_MEMBER, TURN_GRANT_WINDOW_MS } from "../src/room";
import { TURN_API } from "../src/turn";

// `POST /rooms/<id>/turn`: el miembro se reconoce por su red (la IPv4 exacta
// o el /64 de su IPv6). El resto de `/turn` está en worker.test.ts.

const BASE = "https://frecu.test";

/**
 * Plazo de las esperas por un mensaje o por la sala. Solo cuenta si algo
 * falla: es holgado para que la prueba no se agote con la máquina cargada.
 */
const WAIT_MS = 10_000;

let counter = 0;
/** Un id de sala nuevo por prueba (32 hex). */
function newRoomId(): string {
  counter += 1;
  return `ee${Date.now().toString(16)}${counter.toString(16)}`.padStart(32, "0").slice(-32);
}

function worker(): Fetcher {
  return exports.default as unknown as Fetcher;
}

function roomStub(id: string) {
  return env.ROOMS.get(env.ROOMS.idFromName(id));
}

/** Socket de prueba que guarda lo que recibe. */
class TestSocket {
  readonly messages: Record<string, unknown>[] = [];

  constructor(readonly ws: WebSocket) {
    ws.accept();
    ws.addEventListener("message", (e) => this.messages.push(JSON.parse(e.data as string)));
  }

  /** Espera el siguiente mensaje JSON. */
  async nextJson(): Promise<Record<string, unknown>> {
    const deadline = Date.now() + WAIT_MS;
    while (this.messages.length === 0) {
      if (Date.now() > deadline) throw new Error("Se esperaba un mensaje");
      await new Promise((resolve) => setTimeout(resolve, 10));
    }
    return this.messages.shift()!;
  }
}

async function upgrade(
  path: string,
  ip: string,
  headers: Record<string, string> = {},
): Promise<TestSocket> {
  const res = await worker().fetch(`${BASE}${path}`, {
    headers: { Upgrade: "websocket", "CF-Connecting-IP": ip, ...headers },
  });
  expect(res.status).toBe(101);
  return new TestSocket(res.webSocket!);
}

const JOIN = JSON.stringify({ type: "join", displayName: "Ana", accessCode: "1234", protocolVersion: 2 });

/** `POST /rooms/<id>/turn` desde [ip]. */
function postTurn(id: string, ip: string): Promise<Response> {
  return worker().fetch(`${BASE}/rooms/${id}/turn`, {
    method: "POST",
    headers: { "CF-Connecting-IP": ip },
  });
}

let ipCounter = 0;
/** Una IPv4 de documentación distinta por llamada (el límite va por IP). */
function newIp(): string {
  ipCounter += 1;
  return `192.0.${Math.floor(ipCounter / 250)}.${(ipCounter % 250) + 1}`;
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

describe("TURN por red", () => {
  /** Un /64 de documentación distinto por llamada (`2001:db8:<n>:<n>::/64`). */
  let netCounter = 0;
  function newNet64(): string {
    netCounter += 1;
    return `2001:db8:${(netCounter >> 16).toString(16)}:${(netCounter & 0xffff).toString(16)}`;
  }

  /** Sala con anfitrión desde [hostIp] y un invitado admitido desde [guestIp]. */
  async function roomWith(hostIp: string, guestIp: string): Promise<string> {
    const id = newRoomId();
    const host = await upgrade(`/rooms/${id}/host`, hostIp, { Authorization: "Bearer secreto" });
    expect((await host.nextJson()).t).toBe("alias");
    const guest = await upgrade(`/rooms/${id}/guest`, guestIp);
    guest.ws.send(JOIN);
    const open = await host.nextJson();
    expect(open.t).toBe("open");
    host.ws.send(JSON.stringify({ t: "admit", c: open.c }));
    const deadline = Date.now() + WAIT_MS;
    while ((await roomStub(id).turnAccess(guestIp)).kind !== "member") {
      if (Date.now() > deadline) throw new Error("Se esperaba admit en Room");
      await new Promise((r) => setTimeout(r, 10));
    }
    mockTurnApi(() => Response.json({ iceServers: [] }));
    return id;
  }

  it("AC1: la misma IPv6 exacta recibe 200, aunque venga escrita en otra forma", async () => {
    const net = newNet64();
    const id = await roomWith(newIp(), `${net}:0:0:0:5`);
    expect((await postTurn(id, `${net}::5`)).status).toBe(200);
    expect((await postTurn(id, `${net}:0:0:0:5`.toUpperCase())).status).toBe(200);
  });

  it("AC2: otra IPv6 del mismo /64 recibe 200; otro /64, 403", async () => {
    const net = newNet64();
    const id = await roomWith(newIp(), `${net}:1111:2222:3333:4444`);
    expect((await postTurn(id, `${net}:abcd::9`)).status).toBe(200);
    expect((await postTurn(id, `${newNet64()}:1111:2222:3333:4444`)).status).toBe(403);
  });

  it("AC2: el anfitrión también se reconoce por su /64", async () => {
    const net = newNet64();
    const id = await roomWith(`${net}::1`, newIp());
    expect((await postTurn(id, `${net}::2`)).status).toBe(200);
  });

  it("AC3: la misma IPv4 recibe 200; otra IPv4 de la misma /24, 403", async () => {
    const guestIp = newIp();
    const id = await roomWith(newIp(), guestIp);
    expect((await postTurn(id, guestIp)).status).toBe(200);
    const [a, b, c, d] = guestIp.split(".");
    const neighbour = `${a}.${b}.${c}.${d === "1" ? 2 : Number(d) - 1}`;
    expect((await postTurn(id, neighbour)).status).toBe(403);
  });

  it("AC4: una IPv4 mapeada en IPv6 cuenta como esa IPv4", async () => {
    const guestIp = newIp();
    const id = await roomWith(newIp(), guestIp);
    expect((await postTurn(id, `::ffff:${guestIp}`)).status).toBe(200);
    const mappedIp = newIp();
    const id2 = await roomWith(newIp(), `::ffff:${mappedIp}`);
    expect((await postTurn(id2, mappedIp)).status).toBe(200);
    expect((await postTurn(id2, `::ffff:${newIp()}`)).status).toBe(403);
  });

  it("AC5: el 403 registra la familia y si hay sockets de la otra familia, sin la IP", async () => {
    const warn = vi.spyOn(console, "warn").mockImplementation(() => {});
    const net = newNet64();
    const id = await roomWith(newIp(), `${net}::1`);
    const v4 = newIp();
    expect((await postTurn(id, v4)).status).toBe(403);
    const v6 = `${newNet64()}::1`;
    expect((await postTurn(id, v6)).status).toBe(403);
    const id4 = await roomWith(newIp(), newIp());
    const v4b = newIp();
    expect((await postTurn(id4, v4b)).status).toBe(403);

    const lines = warn.mock.calls.map((args) => args.join(" "));
    expect(lines).toEqual([
      "TURN negado: la IP no tiene socket en la sala (petición IPv4; la sala tiene sockets IPv6: sí)",
      "TURN negado: la IP no tiene socket en la sala (petición IPv6; la sala tiene sockets IPv4: sí)",
      "TURN negado: la IP no tiene socket en la sala (petición IPv4; la sala tiene sockets IPv6: no)",
    ]);
    for (const line of lines) {
      for (const ip of [v4, v6, v4b, net]) expect(line).not.toContain(ip);
    }
  });

  it("AC5: la sala guarda solo hashes de la IP y de su red", async () => {
    const guestIp = `${newNet64()}::7`;
    const id = await roomWith(newIp(), guestIp);
    await runInDurableObject(roomStub(id), (_room, state) => {
      for (const ws of state.getWebSockets()) {
        const att = JSON.stringify(ws.deserializeAttachment());
        expect(att).not.toContain(guestIp);
        expect(att).not.toContain("2001:db8");
      }
    });
  });

});

describe("A1: límite por red y cuota de TURN por sala", () => {
  /** Admite en la sala [id] un invitado desde [ip] y espera a que la sala lo sepa. */
  async function admitGuest(host: TestSocket, id: string, ip: string): Promise<TestSocket> {
    const guest = await upgrade(`/rooms/${id}/guest`, ip);
    guest.ws.send(JOIN);
    const open = await host.nextJson();
    expect(open.t).toBe("open");
    await host.nextJson();
    host.ws.send(JSON.stringify({ t: "admit", c: open.c }));
    await waitAdmitted(id, ip);
    return guest;
  }

  /**
   * Espera a que la sala [id] tenga admitidos a todos sus invitados (el
   * último es el de [ip]). Lee los sockets en lugar de llamar a
   * `turnAccess`, que gastaría su cuota.
   */
  async function waitAdmitted(id: string, ip: string): Promise<void> {
    const deadline = Date.now() + WAIT_MS;
    for (;;) {
      const admitted = await runInDurableObject(roomStub(id), (_room, state) =>
        state.getWebSockets().every((ws) => {
          const att = ws.deserializeAttachment() as { role?: string; admitted?: boolean } | null;
          return att?.role !== "guest" || att.admitted === true;
        }),
      );
      if (admitted) return;
      if (Date.now() > deadline) throw new Error(`Se esperaba admit de ${ip} en Room`);
      await new Promise((r) => setTimeout(r, 10));
    }
  }

  async function openHost(id: string, ip: string): Promise<TestSocket> {
    const host = await upgrade(`/rooms/${id}/host`, ip, { Authorization: "Bearer secreto" });
    expect((await host.nextJson()).t).toBe("alias");
    return host;
  }

  it("A1: TURN_LIMITER cuenta el /64 entero: rotar la IPv6 no da más de 10 por minuto", async () => {
    const id = newRoomId();
    const net = "2001:db8:7e57:1";
    await openHost(id, `${net}::1`);
    mockTurnApi(() => Response.json({ iceServers: [] }));
    const statuses: number[] = [];
    for (let i = 0; i < 11; i++) statuses.push((await postTurn(id, `${net}::${(i + 2).toString(16)}`)).status);
    expect(statuses.slice(0, 10)).toEqual(Array(10).fill(200));
    expect(statuses[10]).toBe(429);
  });

  it("A1: el anfitrión solo recibe (1 + 1) × 12 credenciales por hora; luego 429 con Retry-After", async () => {
    const id = newRoomId();
    const hostIp = newIp();
    await openHost(id, hostIp);
    const room = roomStub(id);
    const limit = 2 * TURN_GRANTS_PER_MEMBER;
    for (let i = 0; i < limit; i++) expect((await room.turnAccess(hostIp)).kind).toBe("member");
    const denied = await room.turnAccess(hostIp);
    expect(denied.kind).toBe("quota");
    if (denied.kind === "quota") {
      expect(denied.retryAfter).toBeGreaterThan(3500);
      expect(denied.retryAfter).toBeLessThanOrEqual(3600);
    }

    const warn = vi.spyOn(console, "warn").mockImplementation(() => {});
    const res = await postTurn(id, hostIp);
    expect(res.status).toBe(429);
    expect(Number(res.headers.get("Retry-After"))).toBeGreaterThan(3500);
    expect(warn.mock.calls.flat().join(" ")).not.toContain(hostIp);

    // Pasada la hora, la cuota vuelve.
    await runInDurableObject(room, async (_room, state) => {
      const grants = (await state.storage.get<number[]>("turnGrants"))!;
      await state.storage.put("turnGrants", grants.map((ts) => ts - TURN_GRANT_WINDOW_MS));
    });
    expect((await room.turnAccess(hostIp)).kind).toBe("member");
  });

  it("A1: una frecu de 16 invitados que reconectan 4 veces por hora no se queda sin TURN", async () => {
    const id = newRoomId();
    const hostIp = newIp();
    const host = await openHost(id, hostIp);
    const ips = [hostIp];
    for (let i = 0; i < MAX_GUESTS; i++) {
      const ip = newIp();
      await admitGuest(host, id, ip);
      ips.push(ip);
    }
    const room = roomStub(id);
    // Cada persona en una hora: al entrar, 5 reconexiones (welcome) y las 6
    // renovaciones de cada 10 min.
    for (let round = 0; round < 12; round++) {
      for (const ip of ips) expect((await room.turnAccess(ip)).kind).toBe("member");
    }
    // 16 admisiones y 204 llamadas a la sala: con la máquina cargada pasa de
    // los 5 s por defecto.
  }, 30_000);
});

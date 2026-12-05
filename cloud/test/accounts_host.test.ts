import { env, exports } from "cloudflare:workers";
import { runInDurableObject } from "cloudflare:test";
import { describe, expect, it } from "vitest";
import { upsertAccount } from "../src/accounts/db";
import { createSession } from "../src/accounts/session";
import { BASE, newIp } from "./accounts_helpers";

// Abrir una frecu nueva por internet exige cuenta con REQUIRE_HOST_ACCOUNT = "1"
// (docs/cuentas.md). El resto de las pruebas corre con "0" (vitest.config.ts):
// aquí se activa solo en el Durable Object de cada sala.

let seq = 0;
function newRoomId(): string {
  seq += 1;
  return `acc${Date.now().toString(16)}${seq.toString(16)}`.padStart(32, "0").slice(-32);
}

/** La sala [id] con `REQUIRE_HOST_ACCOUNT = "1"` en su Durable Object. */
async function strictRoom(id: string, overrides: Record<string, unknown> = {}): Promise<void> {
  const stub = env.ROOMS.get(env.ROOMS.idFromName(id));
  await runInDurableObject(stub, (instance) => {
    const room = instance as unknown as { env: Env };
    room.env = { ...room.env, REQUIRE_HOST_ACCOUNT: "1", ...overrides } as Env;
  });
}

function host(id: string, headers: Record<string, string> = {}): Promise<Response> {
  return (exports.default as unknown as Fetcher).fetch(`${BASE}/rooms/${id}/host`, {
    headers: {
      Upgrade: "websocket",
      "CF-Connecting-IP": newIp(),
      Authorization: "Bearer secreto-de-sala",
      ...headers,
    },
  });
}

async function newSession(): Promise<{ session: string; accountId: string }> {
  const account = await upsertAccount(
    env.DB,
    { provider: "google", sub: `anfitrion-${Date.now()}-${seq}`, email: null, name: null },
    Date.now(),
  );
  return { session: await createSession(env.SESSION_SECRET!, account.id), accountId: account.id };
}

function close(res: Response): void {
  const ws = res.webSocket!;
  ws.accept();
  ws.close(1000, "fin");
}

describe("abrir una frecu por internet exige cuenta", () => {
  it("frecu nueva sin sesión o con sesión inválida → 401 no_session antes del upgrade", async () => {
    const id = newRoomId();
    await strictRoom(id);
    const res = await host(id);
    expect(res.status).toBe(401);
    expect(res.headers.get("Cache-Control")).toBe("no-store");
    expect(await res.json()).toEqual({ error: "no_session" });
    expect((await host(id, { "X-Frecu-Session": "v1.abc.def" })).status).toBe(401);
  });

  it("con sesión válida abre (101); la reconexión sin sesión sigue funcionando", async () => {
    const id = newRoomId();
    await strictRoom(id);
    const { session } = await newSession();
    const first = await host(id, { "X-Frecu-Session": session });
    expect(first.status).toBe(101);
    close(first);

    // Sala con secreto guardado: reconexión del mismo anfitrión sin cuenta.
    const again = await host(id);
    expect(again.status).toBe(101);
    close(again);
  });

  it("la sesión de una cuenta borrada ya no abre frecus", async () => {
    const id = newRoomId();
    await strictRoom(id);
    const { session, accountId } = await newSession();
    await env.DB.prepare("DELETE FROM accounts WHERE id = ?").bind(accountId).run();
    expect((await host(id, { "X-Frecu-Session": session })).status).toBe(401);
  });

  it("sin SESSION_SECRET responde 503 not_configured", async () => {
    const id = newRoomId();
    await strictRoom(id, { SESSION_SECRET: undefined });
    const res = await host(id);
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: "not_configured" });
  });

  it("con REQUIRE_HOST_ACCOUNT = \"0\" no se pide cuenta", async () => {
    const res = await host(newRoomId());
    expect(res.status).toBe(101);
    close(res);
  });
});

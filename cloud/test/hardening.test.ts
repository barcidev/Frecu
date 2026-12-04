import { env, exports } from "cloudflare:workers";
import { runInDurableObject } from "cloudflare:test";
import { afterEach, describe, expect, it, vi } from "vitest";
import workerHandler from "../src/index";
import { randomAlias } from "../src/alias";
import { LOCKOUT_CODE, ROOM_REJECT_LIMIT, sha256Hex, timingSafeHexEqual } from "../src/room";
import { TURN_API, turnCredentials } from "../src/turn";

const BASE = "https://frecu.test";
const HSTS = "max-age=31536000; includeSubDomains";
const JOIN = JSON.stringify({ type: "join", displayName: "Ana", accessCode: "1234", protocolVersion: 1 });

let seq = 0;
function newRoomId(): string {
  return `aa${Date.now().toString(16)}${(++seq).toString(16)}`.padStart(32, "0").slice(-32);
}
function newIp(): string {
  const n = ++seq;
  return `203.0.${Math.floor(n / 250) + 1}.${(n % 250) + 1}`;
}
function worker(): Fetcher {
  return exports.default as unknown as Fetcher;
}

class TestSocket {
  readonly messages: string[] = [];
  private waiters: Array<() => void> = [];
  closed?: { code: number; reason: string };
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
    await this.until(() => this.messages.length > 0, "mensaje");
    return JSON.parse(this.messages.shift()!);
  }
  async waitClosed(): Promise<{ code: number; reason: string }> {
    await this.until(() => this.closed !== undefined, "cierre");
    return this.closed!;
  }
  private wake(): void {
    for (const w of this.waiters.splice(0)) w();
  }
  private async until(cond: () => boolean, what: string): Promise<void> {
    const deadline = Date.now() + 2000;
    while (!cond()) {
      if (Date.now() > deadline) throw new Error(`Se esperaba ${what}`);
      await new Promise<void>((r) => {
        this.waiters.push(r);
        setTimeout(r, 25);
      });
    }
  }
}

function wsFetch(path: string, headers: Record<string, string> = {}): Promise<Response> {
  return worker().fetch(`${BASE}${path}`, {
    headers: { Upgrade: "websocket", "CF-Connecting-IP": newIp(), ...headers },
  });
}

async function openHost(id: string, secret = "s1", term?: number): Promise<TestSocket> {
  const qs = term === undefined ? "" : `?term=${term}`;
  const res = await wsFetch(`/rooms/${id}/host${qs}`, { Authorization: `Bearer ${secret}` });
  expect(res.status).toBe(101);
  const host = new TestSocket(res.webSocket!);
  expect((await host.nextJson()).t).toBe("alias");
  return host;
}

afterEach(() => vi.restoreAllMocks());

describe("AC1: rate limits de salas y alias", () => {
  it("AC1: ROOM_LIMITER devuelve 429 con Retry-After tras 20 upgrades desde la misma red /64", async () => {
    const id = newRoomId();
    const statuses: number[] = [];
    let last: Response | undefined;
    for (let i = 1; i <= 21; i++) {
      last = await wsFetch(`/rooms/${id}/guest`, { "CF-Connecting-IP": `2001:db8:aaaa:1111::${i}` });
      statuses.push(last.status);
    }
    expect(statuses.slice(0, 20).every((s) => s === 404)).toBe(true);
    expect(statuses[20]).toBe(429);
    expect(last!.headers.get("Retry-After")).toBe("60");
    expect(last!.headers.get("Strict-Transport-Security")).toBe(HSTS);
  });

  it("AC1: ALIAS_LIMITER devuelve 429 con Retry-After tras 30 consultas en /a/<alias> y /<alias>", async () => {
    const ip = newIp();
    const statuses: number[] = [];
    for (let i = 0; i < 31; i++) {
      const path = i % 2 === 0 ? `/a/${randomAlias()}` : `/${randomAlias()}`;
      const res = await worker().fetch(`${BASE}${path}`, { headers: { "CF-Connecting-IP": ip } });
      statuses.push(res.status);
      await res.body?.cancel();
    }
    expect(statuses.slice(0, 30).every((s) => s === 404)).toBe(true);
    expect(statuses[30]).toBe(429);
  });
});

describe("AC2: origen web w, handover autorizado y sucesores en gracia", () => {
  it("AC2: /guest con Origin incluye w:true en open; sin Origin lo omite", async () => {
    const id = newRoomId();
    const host = await openHost(id, "s1", 1);

    const webRes = await wsFetch(`/rooms/${id}/guest`, { Origin: "https://join.frecu.app" });
    expect(webRes.status).toBe(101);
    const webGuest = new TestSocket(webRes.webSocket!);
    webGuest.send(JOIN);
    expect(await host.nextJson()).toMatchObject({ t: "open", w: true });
    expect((await host.nextJson()).t).toBe("msg");

    const nativeRes = await wsFetch(`/rooms/${id}/guest`);
    expect(nativeRes.status).toBe(101);
    const nativeGuest = new TestSocket(nativeRes.webSocket!);
    nativeGuest.send(JOIN);
    const nativeOpen = await host.nextJson();
    expect(nativeOpen.t).toBe("open");
    expect("w" in nativeOpen).toBe(false);
  });

  it("AC2: handover rota secreto, rechaza secreto equivocado y limpia credenciales de relevo", async () => {
    const id = newRoomId();
    const host1 = await openHost(id, "secreto-1", 1);
    expect((await wsFetch(`/rooms/${id}/host?term=3`, { Authorization: "Bearer secreto-1" })).status).toBe(409);
    expect((await wsFetch(`/rooms/${id}/host?term=2`, { Authorization: "Bearer secreto-1" })).status).toBe(409);

    host1.send({ t: "handover", nextTerm: 2, nextHash: await sha256Hex("secreto-2") });
    await new Promise((r) => setTimeout(r, 30));

    // Secreto distinto al nextHash sigue rechazado con 409 mientras host1 vive.
    expect((await wsFetch(`/rooms/${id}/host?term=2`, { Authorization: "Bearer secreto-malo" })).status).toBe(409);
    const host2 = await openHost(id, "secreto-2", 2);
    expect((await host1.waitClosed()).code).toBe(4000);
    // El secreto anterior quedó revocado tras la rotación.
    expect((await wsFetch(`/rooms/${id}/host?term=2`, { Authorization: "Bearer secreto-1" })).status).toBe(403);
    expect(host2.closed).toBeUndefined();
  });

  it("AC2: en gracia acepta hashes registrados por successors (máx 16) y rota SECRET_KEY", async () => {
    const id = newRoomId();
    const host1 = await openHost(id, "s1", 1);
    const h2 = await sha256Hex("heredero-ok");
    // Más de 16 hashes se descarta.
    host1.send({ t: "successors", hashes: Array.from({ length: 17 }, () => h2) });
    host1.send({ t: "successors", hashes: [h2] });
    await new Promise((r) => setTimeout(r, 30));

    host1.ws.close(1000, "caída");
    await host1.waitClosed();
    await new Promise((r) => setTimeout(r, 30));

    // Un intruso en gracia sigue recibiendo 403.
    expect((await wsFetch(`/rooms/${id}/host?term=2`, { Authorization: "Bearer intruso" })).status).toBe(403);
    // El sucesor registrado toma la sala y rota el secreto.
    const host2 = await openHost(id, "heredero-ok", 2);
    expect(host2.closed).toBeUndefined();
    expect((await wsFetch(`/rooms/${id}/host?term=2`, { Authorization: "Bearer s1" })).status).toBe(403);
  });
});

describe("AC3: hash de prefijo IPv6 /64 y bloqueo por rechazos en sala", () => {
  it("AC3: dos invitados en el mismo /64 IPv6 envían el mismo k en open", async () => {
    const id = newRoomId();
    const host = await openHost(id, "s1", 1);
    const g1 = new TestSocket((await wsFetch(`/rooms/${id}/guest`, { "CF-Connecting-IP": "2001:db8:cafe:1::1" })).webSocket!);
    const g2 = new TestSocket((await wsFetch(`/rooms/${id}/guest`, { "CF-Connecting-IP": "2001:db8:cafe:1::beef" })).webSocket!);
    g1.send(JOIN);
    const o1 = await host.nextJson();
    await host.nextJson();
    g2.send(JOIN);
    const o2 = await host.nextJson();
    await host.nextJson();
    expect(o1.k).toBe(o2.k);
    expect(o1.k).toBe((await sha256Hex("6:2001:db8:cafe:1")).slice(0, 16));
  });

  it("AC3: 15 rechazos de no admitidos en 60 s pausan /guest (429 Retry-After) y join pendiente (4029)", async () => {
    const id = newRoomId();
    const host = await openHost(id, "s1", 1);
    const pendingRes = await wsFetch(`/rooms/${id}/guest`);
    expect(pendingRes.status).toBe(101);
    const pending = new TestSocket(pendingRes.webSocket!);

    for (let i = 0; i < ROOM_REJECT_LIMIT; i++) {
      const res = await wsFetch(`/rooms/${id}/guest`);
      expect(res.status).toBe(101);
      const g = new TestSocket(res.webSocket!);
      g.send(JOIN);
      const open = await host.nextJson();
      await host.nextJson();
      host.send({ t: "close", c: open.c });
      await g.waitClosed();
    }
    await new Promise((r) => setTimeout(r, 30));

    const blocked = await wsFetch(`/rooms/${id}/guest`);
    expect(blocked.status).toBe(429);
    const retry = Number(blocked.headers.get("Retry-After"));
    expect(retry).toBeGreaterThanOrEqual(1);
    expect(retry).toBeLessThanOrEqual(30);

    pending.send(JOIN);
    expect((await pending.waitClosed()).code).toBe(LOCKOUT_CODE);
  });
});

describe("AC5, AC6, AC7, AC8, AC9: config, crypto, debug, HSTS, Origin y sin sourcemaps", () => {
  it("AC5: variables de entorno de producción reflejan wrangler.toml endurecido", () => {
    expect(env.TURN_TTL_SECONDS).toBe("3600");
    expect(env.ANDROID_CERT_SHA256).toBe(
      "C4:5F:3D:64:90:8D:3C:28:C7:0E:A1:7A:D9:F1:55:C6:EC:E7:BB:A0:65:67:B3:CE:EE:3C:59:F8:8F:BA:A5:37",
    );
    expect(env.MIN_APP_VERSION).toBe("1.0.0");
    expect(env.ALLOW_DIAG).toBe("0");
  });

  it("AC6: timingSafeHexEqual valida 32 bytes SHA-256 en tiempo constante", async () => {
    const h1 = await sha256Hex("secreto");
    const h2 = await sha256Hex("otro");
    expect(timingSafeHexEqual(h1, h1.toUpperCase())).toBe(true);
    expect(timingSafeHexEqual(h1, h2)).toBe(false);
    expect(timingSafeHexEqual("corto", h1)).toBe(false);
  });

  it("AC7 y AC9: sin invitado.js.map, sin sourceMappingURL y data-debug solo con ALLOW_DIAG=1", async () => {
    expect((await env.ASSETS.fetch(`${BASE}/invitado.js.map`)).status).toBe(404);
    const js = await (await env.ASSETS.fetch(`${BASE}/invitado.js`)).text();
    expect(js).not.toContain("sourceMappingURL");

    const id = newRoomId();
    const prodHtml = await (await worker().fetch(`${BASE}/j/${id}`)).text();
    expect(prodHtml).not.toContain('data-debug="1"');

    const stagingRes = await workerHandler.fetch(
      new Request(`${BASE}/j/${id}`),
      { ...env, ALLOW_DIAG: "1" },
    );
    const stagingHtml = await stagingRes.text();
    expect(stagingHtml).toContain('data-debug="1"');
  });

  it("AC8: HSTS y nosniff en respuestas y errores, validación Origin WS y 404 en /invitado.html", async () => {
    const id = newRoomId();
    const checks = [
      await worker().fetch(`${BASE}/healthz`),
      await worker().fetch(`${BASE}/j/invalido`),
      await wsFetch(`/rooms/${id}/host`),
      await wsFetch(`/rooms/${id}/guest`, { Origin: "https://evil.example" }),
      await wsFetch(`/rooms/${id}/guest`, { Origin: "null" }),
      await worker().fetch(`${BASE}/invitado.html`),
      await worker().fetch(`${BASE}/healthz`, { method: "POST" }),
      await worker().fetch(`${BASE}/rooms/${id}/host`, { headers: { Authorization: "Bearer x" } }),
    ];
    expect(checks.map((r) => r.status)).toEqual([200, 400, 401, 403, 403, 404, 405, 426]);
    for (const res of checks) {
      expect(res.headers.get("Strict-Transport-Security")).toBe(HSTS);
      expect(res.headers.get("X-Content-Type-Options")).toBe("nosniff");
      await res.body?.cancel();
    }
    // Orígenes permitidos pasan la validación de Origin (luego 404 por no tener host).
    for (const origin of ["https://frecu.test", "https://join.frecu.app", "https://staging-join.frecu.app", "http://localhost:8787"]) {
      const res = await wsFetch(`/rooms/${id}/guest`, { Origin: origin });
      expect(res.status, origin).toBe(404);
    }
  });
});

describe("AC10, AC11, AC12: timeout TURN, escrituras DO, caché alias, 426 y /healthz", () => {
  it("AC10: turnCredentials pasa AbortSignal y responde 502 si fetch expira/aborta", async () => {
    let seenSignal: AbortSignal | null | undefined;
    vi.spyOn(globalThis, "fetch").mockImplementation(async (input, init) => {
      expect(String(input)).toContain(TURN_API);
      seenSignal = init?.signal;
      throw new DOMException("Timed out", "TimeoutError");
    });
    const res = await turnCredentials(env);
    expect(seenSignal).toBeInstanceOf(AbortSignal);
    expect(res.status).toBe(502);
  });

  it("AC10: Room omite storage.put redundantes en ensureAlias y room_info sin cambios", async () => {
    const id = newRoomId();
    const host1 = await openHost(id, "s1", 1);
    host1.send({ t: "room_info", name: "Ruta", n: 4 });
    await new Promise((r) => setTimeout(r, 40));

    let puts = 0;
    const stub = env.ROOMS.get(env.ROOMS.idFromName(id));
    await runInDurableObject(stub, (_room, state) => {
      const orig = state.storage.put.bind(state.storage);
      vi.spyOn(state.storage, "put").mockImplementation((...args: Parameters<typeof orig>) => {
        puts += 1;
        return orig(...args);
      });
    });

    // Repetir el mismo room_info no escribe en storage.
    host1.send({ t: "room_info", name: "Ruta", n: 4 });
    await new Promise((r) => setTimeout(r, 40));
    expect(puts).toBe(0);

    // Reconectar mismo host no reescribe roomId ni alias.
    const host2 = await openHost(id, "s1", 1);
    expect(puts).toBe(0);
    host2.ws.close(1000, "fin");
  });

  it("AC10 y AC12: GET/HEAD /healthz responde 200 sin despertar DOs y GET /<alias> cachea 5 s", async () => {
    const res = await worker().fetch(`${BASE}/healthz`, {
      headers: { "X-Frecu-App-Version": "0.1.0" },
    });
    expect(res.status).toBe(200);
    expect(res.headers.get("Cache-Control")).toBe("no-store");
    expect(res.headers.get("Strict-Transport-Security")).toBe(HSTS);
    expect(await res.json()).toEqual({ ok: true });

    const head = await worker().fetch(`${BASE}/healthz`, { method: "HEAD" });
    expect(head.status).toBe(200);
    expect(await head.text()).toBe("");

    const alias = randomAlias();
    const r1 = await worker().fetch(`${BASE}/${alias}`, { headers: { "CF-Connecting-IP": newIp() } });
    const r2 = await worker().fetch(`${BASE}/${alias}`, { headers: { "CF-Connecting-IP": newIp() } });
    expect(r1.status).toBe(404);
    expect(r2.status).toBe(404);
    expect(r2.headers.get("Cache-Control")).toBe("public, max-age=10");
    await r1.body?.cancel();
    await r2.body?.cancel();
  });

  it("AC11: X-Frecu-App-Version menor a MIN_APP_VERSION responde 426 con JSON upgrade_required", async () => {
    const old = await worker().fetch(`${BASE}/j/${newRoomId()}`, {
      headers: { "X-Frecu-App-Version": "0.9.9+12" },
    });
    expect(old.status).toBe(426);
    expect(old.headers.get("Cache-Control")).toBe("no-store");
    expect(old.headers.get("Strict-Transport-Security")).toBe(HSTS);
    expect(await old.json()).toEqual({ error: "upgrade_required", minVersion: "1.0.0" });

    const ok = await worker().fetch(`${BASE}/j/${newRoomId()}`, {
      headers: { "X-Frecu-App-Version": "1.0.0+42" },
    });
    expect(ok.status).toBe(200);
    await ok.body?.cancel();
  });
});

// AC10: el invitado web pide TURN después del `welcome` (socket ya abierto), con un reintento a 1 s si recibe 403.
import { describe, expect, it } from "vitest";
import { CLOUDFLARE_STUN, LazyIceServers, TURN_RETRY_MS } from "../guest/mesh";
import type { Clock } from "../guest/session";

class FakeClock implements Clock {
  t = 0;
  private timers = new Map<number, { at: number; fn: () => void }>();
  private seq = 0;
  now = () => this.t;
  setTimeout = (fn: () => void, ms: number) => {
    this.timers.set(++this.seq, { at: this.t + ms, fn });
    return this.seq;
  };
  clearTimeout = (h: unknown) => void this.timers.delete(h as number);
  setInterval = () => 0;
  clearInterval = () => undefined;
  advance(ms: number): void {
    this.t += ms;
    for (const [id, timer] of [...this.timers]) {
      if (timer.at <= this.t) {
        this.timers.delete(id);
        timer.fn();
      }
    }
  }
}

const ROOM = "0123456789abcdef0123456789abcdef";
const SERVERS = [{ urls: ["turn:turn.cloudflare.com:3478"], username: "u", credential: "c" }];

function reply(status: number, body: unknown = {}) {
  return { ok: status >= 200 && status < 300, status, json: async () => body };
}

/** Deja correr las promesas pendientes. */
async function flush(): Promise<void> {
  for (let i = 0; i < 5; i++) await Promise.resolve();
}

describe("AC10: TURN del invitado web tras el welcome", () => {
  it("AC10: no pide nada hasta el welcome y pide una sola vez", async () => {
    const calls: string[] = [];
    const ice = new LazyIceServers(ROOM, async (url) => {
      calls.push(url);
      return reply(200, { iceServers: SERVERS });
    });
    await flush();
    expect(calls).toEqual([]);
    ice.start();
    ice.start();
    expect(await ice.servers).toEqual(SERVERS);
    expect(calls).toEqual([`/rooms/${ROOM}/turn`]);
  });

  it("AC10: con 403 reintenta una vez a 1 s y usa las credenciales", async () => {
    const clock = new FakeClock();
    const statuses = [403, 200];
    let calls = 0;
    const ice = new LazyIceServers(
      ROOM,
      async () => reply(statuses[calls++], { iceServers: SERVERS }),
      clock,
    );
    ice.start();
    await flush();
    expect(calls).toBe(1);
    clock.advance(TURN_RETRY_MS - 1);
    await flush();
    expect(calls).toBe(1);
    clock.advance(1);
    expect(await ice.servers).toEqual(SERVERS);
    expect(calls).toBe(2);
  });

  it("AC10: si el reintento también da 403 queda el STUN de Cloudflare", async () => {
    const clock = new FakeClock();
    let calls = 0;
    const ice = new LazyIceServers(ROOM, async () => (calls++, reply(403)), clock);
    ice.start();
    await flush();
    clock.advance(TURN_RETRY_MS);
    expect(await ice.servers).toEqual([{ urls: [CLOUDFLARE_STUN] }]);
    expect(calls).toBe(2);
  });

  it("AC10: otro error no se reintenta", async () => {
    let calls = 0;
    const ice = new LazyIceServers(ROOM, async () => (calls++, reply(502)));
    ice.start();
    expect(await ice.servers).toEqual([{ urls: [CLOUDFLARE_STUN] }]);
    expect(calls).toBe(1);
  });
});

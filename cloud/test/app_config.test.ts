import { env, exports } from "cloudflare:workers";
import { afterEach, describe, expect, it } from "vitest";
import { APP_CONFIG_DEFAULTS, readAppConfig } from "../src/app_config";

const BASE = "https://frecu.test";

function worker(): Fetcher {
  return exports.default as unknown as Fetcher;
}

async function setValue(key: string, value: string): Promise<void> {
  await env.DB.prepare(
    "INSERT INTO app_config (key, value, updated_at) VALUES (?, ?, 1) " +
      "ON CONFLICT (key) DO UPDATE SET value = excluded.value",
  )
    .bind(key, value)
    .run();
}

afterEach(async () => {
  await setValue("update_prompt_enabled", "true");
  await setValue("update_forced", "false");
  await env.DB.prepare("DELETE FROM app_config WHERE key = 'secreto'").run();
});

describe("GET /config", () => {
  it("la migración deja los valores por defecto", async () => {
    const res = await worker().fetch(`${BASE}/config`, {
      headers: { "X-Frecu-App-Version": "1.0.1" },
    });
    expect(res.status).toBe(200);
    expect(res.headers.get("Cache-Control")).toBe("public, max-age=60");
    expect(await res.json()).toEqual({ update_prompt_enabled: true, update_forced: false });
  });

  it("publica los cambios de la tabla y solo las claves conocidas", async () => {
    await setValue("update_forced", "TRUE");
    await setValue("update_prompt_enabled", "0");
    await setValue("secreto", "true");
    const res = await worker().fetch(`${BASE}/config`);
    expect(await res.json()).toEqual({ update_prompt_enabled: false, update_forced: true });
  });

  it("un valor ilegible conserva el de por defecto", async () => {
    await setValue("update_forced", "quizá");
    expect(await readAppConfig(env.DB)).toEqual(APP_CONFIG_DEFAULTS);
  });

  it("si D1 falla responde los valores por defecto", async () => {
    const broken = {
      prepare: () => {
        throw new Error("D1 caída");
      },
    } as unknown as D1Database;
    expect(await readAppConfig(broken)).toEqual(APP_CONFIG_DEFAULTS);
  });

  it("solo acepta GET y HEAD", async () => {
    const post = await worker().fetch(`${BASE}/config`, { method: "POST" });
    expect(post.status).toBe(405);
    await post.body?.cancel();
    const head = await worker().fetch(`${BASE}/config`, { method: "HEAD" });
    expect(head.status).toBe(200);
  });
});

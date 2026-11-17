// AC1–AC2 de la tarjeta Open Graph: `/j/<id>` también la sirve (título «Frecu», caché pública) y la imagen declara su tipo y su tamaño en las dos rutas.
import { exports } from "cloudflare:workers";
import { describe, expect, it } from "vitest";
import { randomAlias } from "../src/alias";

const BASE = "https://frecu.test";
const DESCRIPTION = "Te invitaron a una frecu. Entra desde el navegador o con la app Frecu.";

let counter = 0;
/** Un id de sala nuevo por prueba (32 hex). */
function newRoomId(): string {
  counter += 1;
  return `${Date.now().toString(16)}ef${counter.toString(16)}`
    .padStart(32, "0")
    .slice(-32);
}

function worker(): Fetcher {
  return exports.default as unknown as Fetcher;
}

/** El `content` de `<meta property="[property]">`. */
function meta(html: string, property: string): string | undefined {
  return html.match(new RegExp(`<meta property="${property}" content="([^"]*)"`))?.[1];
}

/** Las propiedades `og:image…` en el orden en que aparecen. */
function imageProperties(html: string): string[] {
  return [...html.matchAll(/<meta property="(og:image[^"]*)"/g)].map((m) => m[1]);
}

describe("AC1: GET /j/<id> con la tarjeta Open Graph", () => {
  it("AC1: trae el título «Frecu», las metas de la vista previa y twitter:card, sin el id", async () => {
    const id = newRoomId();
    const res = await worker().fetch(`${BASE}/j/${id}`);
    expect(res.status).toBe(200);
    expect(res.headers.get("Content-Type")).toContain("text/html");
    const html = await res.text();
    expect(html).toContain('<main class="gw" id="app">');
    expect(html).toContain("<title>Frecu</title>");
    expect(meta(html, "og:title")).toBe("Frecu");
    expect(meta(html, "og:description")).toBe(DESCRIPTION);
    expect(meta(html, "og:image")).toBe("https://frecu.app/og.png");
    expect(html).toContain('<meta name="twitter:card" content="summary_large_image">');
    expect(html).not.toContain(id);
  });

  it("AC1: conserva su CSP y la caché pública de cinco minutos", async () => {
    const res = await worker().fetch(`${BASE}/j/${newRoomId()}`);
    expect(res.headers.get("Cache-Control")).toBe("public, max-age=300");
    const csp = res.headers.get("Content-Security-Policy") ?? "";
    expect(csp).toContain("default-src 'none'");
    expect(csp).toContain("script-src 'self'");
    expect(csp).toContain("frame-ancestors 'none'");
    await res.body?.cancel();
  });

  it("AC1: HEAD responde sin cuerpo y con la misma caché", async () => {
    const head = await worker().fetch(`${BASE}/j/${newRoomId()}`, { method: "HEAD" });
    expect(head.status).toBe(200);
    expect(head.headers.get("Cache-Control")).toBe("public, max-age=300");
    expect(await head.text()).toBe("");
  });
});

describe("AC2: la imagen de la tarjeta declara su tipo y su tamaño", () => {
  for (const [route, path] of [
    ["GET /j/<id>", () => `/j/${newRoomId()}`],
    ["GET /<alias>", () => `/${randomAlias()}`],
  ] as const) {
    it(`AC2: ${route} pone og:image:type, og:image:width y og:image:height tras og:image`, async () => {
      const html = await (await worker().fetch(`${BASE}${path()}`)).text();
      expect(imageProperties(html)).toEqual([
        "og:image",
        "og:image:type",
        "og:image:width",
        "og:image:height",
      ]);
      expect(meta(html, "og:image:type")).toBe("image/png");
      expect(meta(html, "og:image:width")).toBe("1200");
      expect(meta(html, "og:image:height")).toBe("630");
    });
  }
});

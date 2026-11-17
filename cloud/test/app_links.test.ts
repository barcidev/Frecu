// AC1 de abrir la app desde el enlace: el Worker publica en `/.well-known/` los archivos que asocian `join.frecu.app` a la app (App Links de Android y Universal Links de iOS).
import { exports } from "cloudflare:workers";
import { describe, expect, it } from "vitest";

const BASE = "https://frecu.test";

const ANDROID_PACKAGE = "com.frecu.frecu";
const IOS_APP_ID = "6C8T355C66.com.frecu.frecu";
/** Huella SHA-256 de la clave de depuración (supuesto A1). */
const DEBUG_SHA256 =
  "C4:B3:CB:95:FC:53:08:90:8E:B6:B6:26:A7:78:AE:EA:76:68:CB:9A:C2:4F:28:A6:DB:7B:77:46:0B:E5:87:64";
/** 32 bytes en hexadecimal en mayúscula, separados por `:`. */
const FINGERPRINT = /^([0-9A-F]{2}:){31}[0-9A-F]{2}$/;

const ASSET_LINKS = "/.well-known/assetlinks.json";
const AASA = "/.well-known/apple-app-site-association";

interface AssetLinkStatement {
  relation: string[];
  target: { namespace: string; package_name: string; sha256_cert_fingerprints: string[] };
}

interface AppSiteAssociation {
  applinks: { details: Array<{ appIDs: string[]; components: Array<Record<string, string>> }> };
}

function worker(): Fetcher {
  return exports.default as unknown as Fetcher;
}

/** Pide [path] al Worker sin seguir redirecciones. */
function fetchPath(path: string, method = "GET"): Promise<Response> {
  return worker().fetch(`${BASE}${path}`, { method, redirect: "manual" });
}

/** El tipo de contenido sin parámetros (`; charset=…`). */
function mediaType(res: Response): string {
  return (res.headers.get("Content-Type") ?? "").split(";")[0].trim();
}

describe("/.well-known/assetlinks.json", () => {
  it("AC1: responde 200 en JSON con la relación de App Links para el paquete y sus huellas", async () => {
    const res = await fetchPath(ASSET_LINKS);
    expect(res.status).toBe(200);
    expect(res.headers.get("Location")).toBeNull();
    expect(mediaType(res)).toBe("application/json");
    expect(res.headers.get("X-Content-Type-Options")).toBe("nosniff");

    const statements = (await res.json()) as AssetLinkStatement[];
    const app = statements.find(
      (s) => s.target.namespace === "android_app" && s.target.package_name === ANDROID_PACKAGE,
    );
    expect(app).toBeDefined();
    expect(app!.relation).toContain("delegate_permission/common.handle_all_urls");
    const fingerprints = app!.target.sha256_cert_fingerprints;
    expect(fingerprints.length).toBeGreaterThan(0);
    for (const f of fingerprints) expect(f).toMatch(FINGERPRINT);
    expect(fingerprints).toContain(DEBUG_SHA256);
  });
});

describe("/.well-known/apple-app-site-association", () => {
  it("AC1: responde 200 en JSON con applinks para el App ID y las rutas /j/* y /??????", async () => {
    const res = await fetchPath(AASA);
    expect(res.status).toBe(200);
    expect(res.headers.get("Location")).toBeNull();
    expect(mediaType(res)).toBe("application/json");
    expect(res.headers.get("X-Content-Type-Options")).toBe("nosniff");

    const aasa = (await res.json()) as AppSiteAssociation;
    const detail = aasa.applinks.details.find((d) => d.appIDs.includes(IOS_APP_ID));
    expect(detail).toBeDefined();
    expect(detail!.components.map((c) => c["/"])).toEqual(["/j/*", "/??????"]);
  });
});

describe("otras peticiones a /.well-known/", () => {
  it("AC1: HEAD responde 200 en JSON sin cuerpo", async () => {
    for (const path of [ASSET_LINKS, AASA]) {
      const res = await fetchPath(path, "HEAD");
      expect(res.status, path).toBe(200);
      expect(mediaType(res)).toBe("application/json");
      expect(await res.text()).toBe("");
    }
  });

  it("AC1: otro archivo de /.well-known/ da 404", async () => {
    for (const path of [
      "/.well-known/security.txt",
      "/.well-known/apple-app-site-association.json",
      "/.well-known/assetlinks.json/otro",
      "/.well-known",
    ]) {
      expect((await fetchPath(path)).status, path).toBe(404);
    }
  });

  it("AC1: un método que no es GET ni HEAD da 405", async () => {
    for (const path of [ASSET_LINKS, AASA]) {
      for (const method of ["POST", "PUT", "DELETE"]) {
        const res = await fetchPath(path, method);
        expect(res.status, `${method} ${path}`).toBe(405);
        expect(res.headers.get("Allow")).toContain("GET");
      }
    }
  });
});

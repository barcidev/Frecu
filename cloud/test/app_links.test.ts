// AC4: `/.well-known/assetlinks.json` lee y valida huellas desde `env.ANDROID_CERT_SHA256` (en producción solo la huella de Play App Signing; la de depuración solo en staging).
import { exports } from "cloudflare:workers";
import { describe, expect, it } from "vitest";
import { assetLinksFor, parseAndroidCerts } from "../src/app_links";

const BASE = "https://frecu.test";

const ANDROID_PACKAGE = "app.frecu.movil";
const IOS_APP_ID = "6C8T355C66.app.frecu.movil";
const RELEASE_SHA256 =
  "11:22:33:44:55:66:77:88:99:AA:BB:CC:DD:EE:FF:00:11:22:33:44:55:66:77:88:99:AA:BB:CC:DD:EE:FF:00";
const PLAY_SHA256 =
  "C4:5F:3D:64:90:8D:3C:28:C7:0E:A1:7A:D9:F1:55:C6:EC:E7:BB:A0:65:67:B3:CE:EE:3C:59:F8:8F:BA:A5:37";
const DEBUG_SHA256 =
  "C4:B3:CB:95:FC:53:08:90:8E:B6:B6:26:A7:78:AE:EA:76:68:CB:9A:C2:4F:28:A6:DB:7B:77:46:0B:E5:87:64";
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

function fetchPath(path: string, method = "GET"): Promise<Response> {
  return worker().fetch(`${BASE}${path}`, { method, redirect: "manual" });
}

function mediaType(res: Response): string {
  return (res.headers.get("Content-Type") ?? "").split(";")[0].trim();
}

describe("/.well-known/assetlinks.json", () => {
  it("AC4: en producción responde 200 JSON con la huella de Play App Signing y sin la de depuración", async () => {
    const res = await fetchPath(ASSET_LINKS);
    expect(res.status).toBe(200);
    expect(res.headers.get("Location")).toBeNull();
    expect(mediaType(res)).toBe("application/json");
    expect(res.headers.get("X-Content-Type-Options")).toBe("nosniff");
    expect(res.headers.get("Strict-Transport-Security")).toBe(
      "max-age=31536000; includeSubDomains",
    );

    const statements = (await res.json()) as AssetLinkStatement[];
    expect(statements).toHaveLength(1);
    expect(JSON.stringify(statements)).toContain(ANDROID_PACKAGE);
    expect(JSON.stringify(statements)).toContain(PLAY_SHA256);
    expect(JSON.stringify(statements)).not.toContain(DEBUG_SHA256);
  });

  it("AC4: parseAndroidCerts y assetLinksFor validan, sanean y deduplican huellas desde env", () => {
    expect(parseAndroidCerts("")).toEqual([]);
    expect(parseAndroidCerts(undefined)).toEqual([]);
    expect(parseAndroidCerts("invalida, 12:34")).toEqual([]);
    expect(
      parseAndroidCerts(` ${RELEASE_SHA256.toLowerCase()} , mala , ${DEBUG_SHA256} , ${RELEASE_SHA256} `),
    ).toEqual([RELEASE_SHA256, DEBUG_SHA256]);

    const statements = assetLinksFor({
      ANDROID_CERT_SHA256: `${RELEASE_SHA256}, invalida`,
    }) as AssetLinkStatement[];
    expect(statements).toHaveLength(1);
    const app = statements[0];
    expect(app.relation).toContain("delegate_permission/common.handle_all_urls");
    expect(app.target.namespace).toBe("android_app");
    expect(app.target.package_name).toBe(ANDROID_PACKAGE);
    expect(app.target.sha256_cert_fingerprints).toEqual([RELEASE_SHA256]);
    for (const f of app.target.sha256_cert_fingerprints) expect(f).toMatch(FINGERPRINT);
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

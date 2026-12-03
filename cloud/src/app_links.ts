/**
 * Archivos que asocian `join.frecu.app` a la app: con ellos, tocar el enlace
 * de una frecu abre Frecu (si está instalada) y no el navegador.
 *
 * - `assetlinks.json`: App Links verificados de Android (huellas desde `env.ANDROID_CERT_SHA256`).
 * - `apple-app-site-association`: Universal Links de iOS.
 */

/** `applicationId` de Android (`android/app/build.gradle.kts`). */
export const ANDROID_PACKAGE = "com.frecu.frecu";

/** Team ID y bundle de iOS (`ios/Runner.xcodeproj/project.pbxproj`). */
export const IOS_APP_ID = "6C8T355C66.com.frecu.frecu";

/** Rutas que abren la app en iOS: el enlace largo y el corto (alias de 6). */
export const IOS_PATHS: readonly string[] = ["/j/*", "/??????"];

/** Huella SHA-256 en hexadecimal separada por dos puntos (32 bytes). */
const SHA256_FINGERPRINT = /^([0-9A-F]{2}:){31}[0-9A-F]{2}$/;

/** Extrae, normaliza, valida y deduplica las huellas SHA-256 de `ANDROID_CERT_SHA256`. */
export function parseAndroidCerts(raw: string | undefined): string[] {
  if (!raw) return [];
  const seen = new Set<string>();
  const valid: string[] = [];
  for (const part of raw.split(",")) {
    const fingerprint = part.trim().toUpperCase();
    if (!SHA256_FINGERPRINT.test(fingerprint) || seen.has(fingerprint)) continue;
    seen.add(fingerprint);
    valid.push(fingerprint);
  }
  return valid;
}

/** Construye `assetlinks.json` a partir de `env.ANDROID_CERT_SHA256` (vacío sin huellas). */
export function assetLinksFor(env: { ANDROID_CERT_SHA256?: string }): unknown[] {
  const fingerprints = parseAndroidCerts(env.ANDROID_CERT_SHA256);
  if (fingerprints.length === 0) return [];
  return [
    {
      relation: ["delegate_permission/common.handle_all_urls"],
      target: {
        namespace: "android_app",
        package_name: ANDROID_PACKAGE,
        sha256_cert_fingerprints: fingerprints,
      },
    },
  ];
}

const APP_SITE_ASSOCIATION = {
  applinks: {
    details: [{ appIDs: [IOS_APP_ID], components: IOS_PATHS.map((path) => ({ "/": path })) }],
  },
};

/**
 * `GET /.well-known/<archivo>`: el JSON del archivo, sin redirección.
 * `undefined` (404) si el archivo no es uno de los dos.
 */
export async function wellKnownRoute(
  request: Request,
  env: Env,
  parts: string[],
): Promise<Response | undefined> {
  const payload = wellKnownPayload(parts[1], env);
  if (payload === undefined) return undefined;
  if (request.method !== "GET" && request.method !== "HEAD") {
    return new Response("Método no permitido", { status: 405, headers: { Allow: "GET, HEAD" } });
  }
  const body = request.method === "HEAD" ? null : JSON.stringify(payload);
  return new Response(body, {
    headers: {
      "Content-Type": "application/json",
      "Cache-Control": "public, max-age=3600",
      "X-Content-Type-Options": "nosniff",
    },
  });
}

function wellKnownPayload(name: string, env: Env): unknown | undefined {
  if (name === "assetlinks.json") return assetLinksFor(env);
  if (name === "apple-app-site-association") return APP_SITE_ASSOCIATION;
  return undefined;
}

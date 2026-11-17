/**
 * Archivos que asocian `join.frecu.app` a la app: con ellos, tocar el enlace
 * de una frecu abre Frecu (si está instalada) y no el navegador.
 *
 * - `assetlinks.json`: App Links verificados de Android.
 * - `apple-app-site-association`: Universal Links de iOS.
 */

/** `applicationId` de Android (`android/app/build.gradle.kts`). */
export const ANDROID_PACKAGE = "com.frecu.frecu";

/**
 * Huellas SHA-256 de los certificados que firman la app de Android.
 *
 * Por ahora solo la de la clave de depuración del Mac de desarrollo, que hoy
 * firma todas las compilaciones. Antes de publicar en Play hay que agregar la
 * de Play App Signing (y la de subida, si se reparten compilaciones fuera de
 * Play) y quitar esta.
 */
export const ANDROID_CERT_SHA256: readonly string[] = [
  "C4:B3:CB:95:FC:53:08:90:8E:B6:B6:26:A7:78:AE:EA:76:68:CB:9A:C2:4F:28:A6:DB:7B:77:46:0B:E5:87:64",
];

/** Team ID y bundle de iOS (`ios/Runner.xcodeproj/project.pbxproj`). */
export const IOS_APP_ID = "6C8T355C66.com.frecu.frecu";

/** Rutas que abren la app en iOS: el enlace largo y el corto (alias de 6). */
export const IOS_PATHS: readonly string[] = ["/j/*", "/??????"];

const ASSET_LINKS = [
  {
    relation: ["delegate_permission/common.handle_all_urls"],
    target: {
      namespace: "android_app",
      package_name: ANDROID_PACKAGE,
      sha256_cert_fingerprints: ANDROID_CERT_SHA256,
    },
  },
];

const APP_SITE_ASSOCIATION = {
  applinks: {
    details: [{ appIDs: [IOS_APP_ID], components: IOS_PATHS.map((path) => ({ "/": path })) }],
  },
};

/** Archivos de `/.well-known/` por nombre. */
const WELL_KNOWN: Record<string, unknown> = {
  "assetlinks.json": ASSET_LINKS,
  "apple-app-site-association": APP_SITE_ASSOCIATION,
};

/**
 * `GET /.well-known/<archivo>`: el JSON del archivo, sin redirección.
 * `undefined` (404) si el archivo no es uno de los dos.
 */
export async function wellKnownRoute(
  request: Request,
  _env: Env,
  parts: string[],
): Promise<Response | undefined> {
  if (!Object.hasOwn(WELL_KNOWN, parts[1])) return undefined;
  if (request.method !== "GET" && request.method !== "HEAD") {
    return new Response("Método no permitido", { status: 405, headers: { Allow: "GET, HEAD" } });
  }
  const body = request.method === "HEAD" ? null : JSON.stringify(WELL_KNOWN[parts[1]]);
  return new Response(body, {
    headers: {
      "Content-Type": "application/json",
      "Cache-Control": "public, max-age=3600",
      "X-Content-Type-Options": "nosniff",
    },
  });
}

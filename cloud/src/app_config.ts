/**
 * `GET /config`: la configuración remota de la app, leída de la tabla
 * `app_config` de D1 (migrations/0004_app_config.sql). Solo se publican las
 * claves de [APP_CONFIG_DEFAULTS]; si falta una o D1 falla, va su valor por
 * defecto, para que la app nunca quede sin respuesta.
 */

/** Claves publicadas y su valor si no están en la tabla. */
export const APP_CONFIG_DEFAULTS = {
  update_prompt_enabled: true,
  update_forced: false,
} as const satisfies Record<string, boolean>;

export type AppConfig = { -readonly [K in keyof typeof APP_CONFIG_DEFAULTS]: boolean };

/** Segundos que la app y la red pueden reutilizar la respuesta. */
export const APP_CONFIG_MAX_AGE = 60;

/** Lee la configuración de [db], con los valores por defecto de respaldo. */
export async function readAppConfig(db: D1Database): Promise<AppConfig> {
  const config: AppConfig = { ...APP_CONFIG_DEFAULTS };
  try {
    const { results } = await db
      .prepare("SELECT key, value FROM app_config")
      .all<{ key: string; value: string }>();
    for (const { key, value } of results) {
      if (!Object.hasOwn(APP_CONFIG_DEFAULTS, key)) continue;
      const parsed = parseBool(value);
      if (parsed !== undefined) config[key as keyof AppConfig] = parsed;
    }
  } catch (e) {
    console.warn(`app_config: ${String(e)}`);
  }
  return config;
}

/** `true`/`false` (o `1`/`0`), sin importar mayúsculas ni espacios. */
function parseBool(value: string): boolean | undefined {
  switch (value.trim().toLowerCase()) {
    case "true":
    case "1":
      return true;
    case "false":
    case "0":
      return false;
    default:
      return undefined;
  }
}

/** Respuesta de `GET|HEAD /config`. */
export async function appConfigRoute(request: Request, env: Env): Promise<Response> {
  if (request.method !== "GET" && request.method !== "HEAD") {
    return new Response("Método no permitido", { status: 405, headers: { Allow: "GET" } });
  }
  const config = await readAppConfig(env.DB);
  return new Response(request.method === "HEAD" ? null : JSON.stringify(config), {
    status: 200,
    headers: {
      "Content-Type": "application/json",
      "Cache-Control": `public, max-age=${APP_CONFIG_MAX_AGE}`,
    },
  });
}

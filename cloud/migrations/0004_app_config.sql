-- Configuración remota de la app (src/app_config.ts, `GET /config`).
-- Un valor por clave, en texto ('true' / 'false'). Se edita con
-- `wrangler d1 execute frecu-accounts --remote --command "UPDATE …"`.

CREATE TABLE app_config (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL,
  updated_at INTEGER NOT NULL          -- milisegundos desde 1970 (UTC)
);

-- Ofrecer las versiones nuevas de Google Play dentro de la app.
INSERT INTO app_config (key, value, updated_at)
VALUES ('update_prompt_enabled', 'true', 0)
ON CONFLICT (key) DO NOTHING;

-- true: actualización inmediata (pantalla completa de Play que bloquea la
-- app); false: flexible (hoja inferior que se puede cerrar).
INSERT INTO app_config (key, value, updated_at)
VALUES ('update_forced', 'false', 0)
ON CONFLICT (key) DO NOTHING;

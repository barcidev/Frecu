import { env } from "cloudflare:workers";
import { applyD1Migrations } from "cloudflare:test";

// Esquema de cuentas (migrations/) en la D1 local de las pruebas.
await applyD1Migrations(env.DB, env.TEST_MIGRATIONS);

import { cloudflareTest, readD1Migrations } from "@cloudflare/vitest-plugin";
import { defineConfig } from "vitest/config";

// Secretos de prueba (wrangler los toma de process.env).
process.env.TURN_KEY_ID = "clave-de-prueba";
process.env.TURN_KEY = "secreto-de-prueba";

export default defineConfig({
  plugins: [
    cloudflareTest(async () => ({
      wrangler: { configPath: "./wrangler.toml" },
      miniflare: {
        bindings: {
          // Las pruebas de salas abren frecus sin cuenta; test/accounts_host.test.ts
          // prueba el requisito con "1".
          REQUIRE_HOST_ACCOUNT: "0",
          SESSION_SECRET: "secreto-de-sesion-de-prueba",
          // test/apply-migrations.ts las aplica a la D1 local de cada archivo.
          TEST_MIGRATIONS: await readD1Migrations("./migrations"),
        },
      },
    })),
  ],
  test: {
    setupFiles: ["./test/apply-migrations.ts"],
  },
});

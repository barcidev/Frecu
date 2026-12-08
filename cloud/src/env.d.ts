// Secretos de cuentas (docs/cuentas.md). Son opcionales a propósito y no van
// en `[secrets] required` de wrangler.toml: sin ellos cada ruta responde 503
// `not_configured`. `wrangler types` no los conoce, por eso se declaran aquí.

interface AccountSecrets {
  SESSION_SECRET?: string;
  APPLE_SIGNIN_KEY_ID?: string;
  APPLE_SIGNIN_PRIVATE_KEY?: string;
  APPLE_IAP_KEY_ID?: string;
  APPLE_IAP_ISSUER_ID?: string;
  APPLE_IAP_PRIVATE_KEY?: string;
  GOOGLE_PLAY_SERVICE_ACCOUNT?: string;
  /**
   * Cuenta de servicio con que Pub/Sub firma los envíos push de las
   * notificaciones en tiempo real de Google Play (`/store/google/notifications`).
   * Variable (no secreto); sin ella la ruta responde 503.
   */
  PLAY_RTDN_SERVICE_ACCOUNT?: string;
  /**
   * `"1"`: `/auth/google` y `/auth/apple` rechazan tokens sin `nonce`
   * (docs/cuentas.md). Variable opcional, sin él se aceptan (app anterior).
   */
  REQUIRE_SIGNIN_NONCE?: string;
}

interface Env extends AccountSecrets {}

declare namespace Cloudflare {
  interface Env extends AccountSecrets {}
}

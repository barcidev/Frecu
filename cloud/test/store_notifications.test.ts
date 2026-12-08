import { env } from "cloudflare:workers";
import { beforeAll, beforeEach, describe, expect, it } from "vitest";
import { GOOGLE_JWKS_URL } from "../src/accounts/google";
import { clearJwksCache } from "../src/accounts/jwt";
import { APP_STORE_API } from "../src/accounts/store_apple";
import {
  ANDROID_PUBLISHER_API,
  GOOGLE_OAUTH_TOKEN_URL,
  clearGoogleTokenCache,
} from "../src/accounts/store_google";
import { NOTIFY_MIN_GAP_MS } from "../src/accounts/store_notifications";
import {
  BASE,
  call,
  ecKey,
  FakeNet,
  idToken,
  jsonResponse,
  nowS,
  rsaKey,
  signedInfo,
  type TestKey,
  testEnv,
} from "./accounts_helpers";

// Avisos de las tiendas (src/accounts/store_notifications.ts): el aviso solo
// dice qué compra mirar; el estado sale siempre de la API de la tienda.

const DAY = 24 * 60 * 60 * 1000;
const PUSHER = "frecu-worker-play@frecu-516818.iam.gserviceaccount.com";
const RTDN_PATH = "/store/google/notifications";

let storeKey: TestKey;
let googleKey: TestKey;
let fullEnv: Env;

beforeAll(async () => {
  const [iapKey, playKey] = await Promise.all([ecKey("IAP1"), rsaKey("play1")]);
  storeKey = await ecKey("STORE1");
  googleKey = await rsaKey("g1");
  fullEnv = testEnv({
    APPLE_IAP_KEY_ID: "IAP1",
    APPLE_IAP_ISSUER_ID: "emisor-de-prueba",
    APPLE_IAP_PRIVATE_KEY: iapKey.pem,
    GOOGLE_PLAY_SERVICE_ACCOUNT: JSON.stringify({
      client_email: "frecu@proyecto.iam.gserviceaccount.com",
      private_key: playKey.pem,
      token_uri: GOOGLE_OAUTH_TOKEN_URL,
    }),
    PLAY_RTDN_SERVICE_ACCOUNT: PUSHER,
  });
});

beforeEach(() => {
  clearGoogleTokenCache();
  clearJwksCache();
});

let seq = 0;
function newId(prefix: string): string {
  seq += 1;
  return `${prefix}${Date.now()}${seq}`;
}

async function seedAccount(): Promise<string> {
  const id = `acc_${crypto.randomUUID().replaceAll("-", "")}`;
  const now = Date.now();
  await env.DB.prepare(
    `INSERT INTO accounts (id, provider, sub, email, name, created_at, updated_at)
     VALUES (?, 'google', ?, NULL, NULL, ?, ?)`,
  )
    .bind(id, newId("sub"), now, now)
    .run();
  return id;
}

async function seedPurchase(
  accountId: string,
  store: "app_store" | "play",
  key: string,
  expiresAt: number,
  updatedAt = Date.now() - DAY,
): Promise<void> {
  await env.DB.prepare(
    `INSERT INTO purchases (purchase_key, account_id, store, product_id, expires_at, lookup_id, updated_at)
     VALUES (?, ?, ?, 'frecu_pro_monthly', ?, ?, ?)`,
  )
    .bind(key, accountId, store, expiresAt, key, updatedAt)
    .run();
}

async function purchase(key: string): Promise<{ account_id: string; expires_at: number; lookup_id: string } | null> {
  return env.DB.prepare("SELECT account_id, expires_at, lookup_id FROM purchases WHERE purchase_key = ?")
    .bind(key)
    .first();
}

// ── App Store ────────────────────────────────────────────────────────────

async function appleNotice(originalTransactionId: string, type = "REFUND", bundleId = "app.frecu.movil"): Promise<unknown> {
  const transaction = await signedInfo(storeKey, { bundleId, originalTransactionId, productId: "frecu_pro_monthly" });
  return {
    signedPayload: await signedInfo(storeKey, {
      notificationType: type,
      data: { bundleId, environment: "Production", signedTransactionInfo: transaction },
    }),
  };
}

async function appleStatuses(originalTransactionId: string, tx: Record<string, unknown>): Promise<unknown> {
  return {
    bundleId: "app.frecu.movil",
    data: [
      {
        lastTransactions: [
          {
            signedTransactionInfo: await signedInfo(storeKey, {
              bundleId: "app.frecu.movil",
              productId: "frecu_pro_monthly",
              originalTransactionId,
              ...tx,
            }),
          },
        ],
      },
    ],
  };
}

describe("App Store Server Notifications v2", () => {
  it("un REFUND vuelve a consultar la API y quita el Pro en la fecha de revocación", async () => {
    const accountId = await seedAccount();
    const tx = newId("3000");
    await seedPurchase(accountId, "app_store", tx, Date.now() + 20 * DAY);
    const revoked = Date.now() - 60_000;
    const store = new FakeNet().on(APP_STORE_API, async () =>
      jsonResponse(await appleStatuses(tx, { expiresDate: Date.now() + 20 * DAY, revocationDate: revoked })),
    );
    const res = await call("POST", "/store/apple/notifications", {
      env: fullEnv,
      deps: store.deps(),
      body: await appleNotice(tx),
    });
    expect(res.status).toBe(200);
    expect(store.callsTo(APP_STORE_API)).toHaveLength(1);
    expect((await purchase(tx))!.expires_at).toBe(revoked);
  });

  it("el contenido del aviso no cuenta: si la API dice vigente, sigue vigente", async () => {
    const accountId = await seedAccount();
    const tx = newId("3000");
    const expires = Date.now() + 25 * DAY;
    await seedPurchase(accountId, "app_store", tx, Date.now() + 20 * DAY);
    const store = new FakeNet().on(APP_STORE_API, async () => jsonResponse(await appleStatuses(tx, { expiresDate: expires })));
    await call("POST", "/store/apple/notifications", { env: fullEnv, deps: store.deps(), body: await appleNotice(tx) });
    expect((await purchase(tx))!.expires_at).toBe(expires);
  });

  it("una compra desconocida, otra app o un TEST no consultan la tienda", async () => {
    const quiet = new FakeNet();
    const unknown = await call("POST", "/store/apple/notifications", {
      env: fullEnv,
      deps: quiet.deps(),
      body: await appleNotice(newId("3000")),
    });
    expect(unknown.status).toBe(200);
    const other = await call("POST", "/store/apple/notifications", {
      env: fullEnv,
      deps: quiet.deps(),
      body: await appleNotice(newId("3000"), "REFUND", "com.otra.app"),
    });
    expect(other.status).toBe(200);
    const test = await call("POST", "/store/apple/notifications", {
      env: fullEnv,
      deps: quiet.deps(),
      body: { signedPayload: await signedInfo(storeKey, { notificationType: "TEST", data: { bundleId: "app.frecu.movil" } }) },
    });
    expect(test.status).toBe(200);
    expect(quiet.calls).toHaveLength(0);
  });

  it(`no vuelve a consultar la misma compra antes de ${NOTIFY_MIN_GAP_MS / 1000} s`, async () => {
    const accountId = await seedAccount();
    const tx = newId("3000");
    await seedPurchase(accountId, "app_store", tx, Date.now() + 20 * DAY, Date.now() - 1000);
    const quiet = new FakeNet();
    await call("POST", "/store/apple/notifications", { env: fullEnv, deps: quiet.deps(), body: await appleNotice(tx) });
    expect(quiet.calls).toHaveLength(0);
  });

  it("si la tienda no contesta responde 502 (Apple reintenta) y no toca la compra", async () => {
    const accountId = await seedAccount();
    const tx = newId("3000");
    const expires = Date.now() + 20 * DAY;
    await seedPurchase(accountId, "app_store", tx, expires);
    const down = new FakeNet().on(APP_STORE_API, () => new Response("caído", { status: 500 }));
    const res = await call("POST", "/store/apple/notifications", { env: fullEnv, deps: down.deps(), body: await appleNotice(tx) });
    expect(res.status).toBe(502);
    expect((await purchase(tx))!.expires_at).toBe(expires);
  });

  it("un cuerpo que no es un JWS responde 400", async () => {
    const res = await call("POST", "/store/apple/notifications", {
      env: fullEnv,
      body: { signedPayload: "no-es-un-jws" },
    });
    expect(res.status).toBe(400);
  });
});

// ── Google Play (RTDN por Pub/Sub) ───────────────────────────────────────

function play(): FakeNet {
  return new FakeNet()
    .on(GOOGLE_OAUTH_TOKEN_URL, () => jsonResponse({ access_token: "ya29.prueba", expires_in: 3600 }))
    .on(GOOGLE_JWKS_URL, () => jsonResponse({ keys: [googleKey.jwk] }));
}

/** El token OIDC con que Pub/Sub firma un envío push. */
async function pushToken(claims: Record<string, unknown> = {}): Promise<Record<string, string>> {
  const token = await idToken(googleKey, {
    iss: "https://accounts.google.com",
    aud: `${BASE}${RTDN_PATH}`,
    sub: "1234567890",
    email: PUSHER,
    email_verified: true,
    iat: nowS(),
    exp: nowS() + 3600,
    ...claims,
  });
  return { Authorization: `Bearer ${token}` };
}

async function rtdn(body: unknown, deps: FakeNet, claims: Record<string, unknown> = {}): Promise<Response> {
  return call("POST", RTDN_PATH, { env: fullEnv, deps: deps.deps(), body, headers: await pushToken(claims) });
}

function playUrl(token: string): string {
  return `${ANDROID_PUBLISHER_API}/applications/app.frecu.movil/purchases/subscriptionsv2/tokens/${token}`;
}

function pubSub(notification: Record<string, unknown>): unknown {
  return {
    message: { data: btoa(JSON.stringify({ version: "1.0", packageName: "app.frecu.movil", ...notification })), messageId: "1" },
    subscription: "projects/frecu/subscriptions/rtdn",
  };
}

function subscriptionNotice(purchaseToken: string, notificationType = 12): unknown {
  return pubSub({ subscriptionNotification: { version: "1.0", notificationType, purchaseToken, subscriptionId: "frecu_pro_monthly" } });
}

function playSubscription(state: string, expires: number, linkedPurchaseToken?: string): Response {
  return jsonResponse({
    subscriptionState: state,
    linkedPurchaseToken,
    lineItems: [{ productId: "frecu_pro_monthly", expiryTime: new Date(expires).toISOString() }],
  });
}

describe("Notificaciones en tiempo real de Google Play", () => {
  it("sin token, con otra audiencia, otra cuenta o sin email verificado responde 401", async () => {
    const quiet = play();
    const none = await call("POST", RTDN_PATH, { env: fullEnv, deps: quiet.deps(), body: subscriptionNotice("tok") });
    expect(none.status).toBe(401);
    for (const claims of [
      { aud: "https://otra.app/store/google/notifications" },
      { email: "otra@proyecto.iam.gserviceaccount.com" },
      { email_verified: false },
      { iss: "https://evil.example" },
    ]) {
      expect((await rtdn(subscriptionNotice("tok"), quiet, claims)).status).toBe(401);
    }
    expect(quiet.callsTo(GOOGLE_OAUTH_TOKEN_URL)).toHaveLength(0);
  });

  it("sin PLAY_RTDN_SERVICE_ACCOUNT configurada responde 503", async () => {
    const res = await call("POST", RTDN_PATH, {
      env: { ...fullEnv, PLAY_RTDN_SERVICE_ACCOUNT: undefined } as Env,
      body: subscriptionNotice("tok"),
      headers: await pushToken(),
    });
    expect(res.status).toBe(503);
  });

  it("una revocación (SUBSCRIPTION_REVOKED) deja de dar Pro al momento", async () => {
    const accountId = await seedAccount();
    const token = newId("tok");
    await seedPurchase(accountId, "play", token, Date.now() + 20 * DAY);
    const store = play().on(playUrl(token), () => playSubscription("SUBSCRIPTION_STATE_EXPIRED", Date.now() + 20 * DAY));
    const res = await rtdn(subscriptionNotice(token, 12), store);
    expect(res.status).toBe(200);
    expect((await purchase(token))!.expires_at).toBeLessThanOrEqual(Date.now());
  });

  it("una compra anulada (voidedPurchaseNotification) que la tienda ya no reconoce deja de dar Pro", async () => {
    const accountId = await seedAccount();
    const token = newId("tok");
    await seedPurchase(accountId, "play", token, Date.now() + 20 * DAY);
    const store = play().on(playUrl(token), () => new Response("gone", { status: 410 }));
    await rtdn(pubSub({ voidedPurchaseNotification: { purchaseToken: token, orderId: "GPA.1", productType: 1 } }), store);
    expect((await purchase(token))!.expires_at).toBeLessThanOrEqual(Date.now());
  });

  it("una renovación con token nuevo enlazado a la compra guardada se liga a la misma cuenta", async () => {
    const accountId = await seedAccount();
    const oldToken = newId("tok");
    const newToken = newId("tok");
    await seedPurchase(accountId, "play", oldToken, Date.now() - DAY);
    const expires = Date.now() + 30 * DAY;
    const store = play().on(playUrl(newToken), () => playSubscription("SUBSCRIPTION_STATE_ACTIVE", expires, oldToken));
    await rtdn(subscriptionNotice(newToken, 4), store);
    expect(await purchase(newToken)).toMatchObject({ account_id: accountId, expires_at: expires, lookup_id: newToken });
    expect(await purchase(oldToken)).toMatchObject({ account_id: accountId, lookup_id: newToken });
  });

  it("un token que no enlaza con ninguna cuenta no se guarda", async () => {
    const token = newId("tok");
    const store = play().on(playUrl(token), () => playSubscription("SUBSCRIPTION_STATE_ACTIVE", Date.now() + DAY));
    const res = await rtdn(subscriptionNotice(token, 4), store);
    expect(res.status).toBe(200);
    expect(await purchase(token)).toBeNull();
  });

  it("de otro paquete o sin suscripción (prueba) responde 200 sin consultar", async () => {
    const quiet = play();
    const other = pubSub({ packageName: "com.otra.app", subscriptionNotification: { purchaseToken: "x" } });
    const test = pubSub({ testNotification: { version: "1.0" } });
    for (const body of [other, test]) {
      const res = await rtdn(body, quiet);
      expect(res.status).toBe(200);
    }
    expect(quiet.callsTo(GOOGLE_OAUTH_TOKEN_URL)).toHaveLength(0);
  });
});

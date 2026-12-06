import { env } from "cloudflare:workers";
import { beforeAll, beforeEach, describe, expect, it } from "vitest";
import { APPLE_EVENT_MAX_AGE_MS, APPLE_JWKS_URL } from "../src/accounts/apple";
import { GOOGLE_JWKS_URL } from "../src/accounts/google";
import { base64UrlEncode, base64UrlEncodeText, clearJwksCache } from "../src/accounts/jwt";
import { MAX_RECHECKS, PRO_VERIFY_MS, recheckWait } from "../src/accounts/routes";
import { createSession, verifySession } from "../src/accounts/session";
import { storeAccountToken } from "../src/accounts/store";
import { APP_STORE_API, APP_STORE_SANDBOX_API } from "../src/accounts/store_apple";
import {
  ANDROID_PUBLISHER_API,
  GOOGLE_OAUTH_TOKEN_URL,
  clearGoogleTokenCache,
} from "../src/accounts/store_google";
import {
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

// Bloque C de la auditoría antes de publicar (docs/auditoria-publicacion-2026-12-05.md).

const GOOGLE_WEB = "web-client.apps.googleusercontent.com";
const SECRET = "secreto-de-sesion-de-prueba";
const DAY = 24 * 60 * 60 * 1000;

let googleKey: TestKey;
let appleKey: TestKey;
let iapKey: TestKey;
let storeKey: TestKey;
let playKey: TestKey;
let fullEnv: Env;

beforeAll(async () => {
  [googleKey, appleKey, iapKey, storeKey, playKey] = await Promise.all([
    rsaKey("g1"),
    rsaKey("a1"),
    ecKey("IAP1"),
    ecKey("STORE1"),
    rsaKey("play1"),
  ]);
  fullEnv = testEnv({
    GOOGLE_CLIENT_IDS: GOOGLE_WEB,
    APPLE_CLIENT_IDS: "app.frecu.movil",
    APPLE_IAP_KEY_ID: "IAP1",
    APPLE_IAP_ISSUER_ID: "emisor-de-prueba",
    APPLE_IAP_PRIVATE_KEY: iapKey.pem,
    GOOGLE_PLAY_SERVICE_ACCOUNT: JSON.stringify({
      client_email: "frecu@proyecto.iam.gserviceaccount.com",
      private_key: playKey.pem,
      token_uri: GOOGLE_OAUTH_TOKEN_URL,
    }),
  });
});

beforeEach(() => {
  clearJwksCache();
  clearGoogleTokenCache();
});

function net(): FakeNet {
  return new FakeNet()
    .on(GOOGLE_JWKS_URL, () => jsonResponse({ keys: [googleKey.jwk] }))
    .on(APPLE_JWKS_URL, () => jsonResponse({ keys: [appleKey.jwk] }));
}

let subSeq = 0;
function newSub(): string {
  subSeq += 1;
  return `auditoria${Date.now()}${subSeq}`;
}

function googleClaims(sub: string, extra: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    iss: "https://accounts.google.com",
    aud: GOOGLE_WEB,
    sub,
    email: `${sub}@gmail.com`,
    email_verified: true,
    iat: nowS(),
    exp: nowS() + 3600,
    ...extra,
  };
}

function appleClaims(sub: string, extra: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    iss: "https://appleid.apple.com",
    aud: "app.frecu.movil",
    sub,
    email: `${sub}@privaterelay.appleid.com`,
    iat: nowS(),
    exp: nowS() + 600,
    ...extra,
  };
}

interface SignedIn {
  session: string;
  account: { id: string; storeAccountToken: string; pro: unknown };
}

async function sha256Hex(text: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
}

async function googleSignIn(sub: string, extra: Record<string, unknown> = {}): Promise<SignedIn> {
  const res = await call("POST", "/auth/google", {
    env: fullEnv,
    deps: net().deps(),
    body: { idToken: await idToken(googleKey, googleClaims(sub, extra)) },
  });
  expect(res.status).toBe(200);
  return res.json();
}

async function appleSignIn(sub: string): Promise<SignedIn> {
  const res = await call("POST", "/auth/apple", {
    env: fullEnv,
    deps: net().deps(),
    body: { identityToken: await idToken(appleKey, appleClaims(sub)) },
  });
  expect(res.status).toBe(200);
  return res.json();
}

async function row<T>(sql: string, ...params: unknown[]): Promise<T | null> {
  return env.DB.prepare(sql).bind(...params).first<T>();
}

let txSeq = 0;
function newTransactionId(): string {
  txSeq += 1;
  return `3000000${Date.now()}${txSeq}`;
}

async function appleStatuses(tx: Record<string, unknown> & { originalTransactionId: string }): Promise<unknown> {
  return {
    bundleId: "app.frecu.movil",
    data: [
      {
        lastTransactions: [
          {
            signedTransactionInfo: await signedInfo(storeKey, {
              bundleId: "app.frecu.movil",
              productId: "frecu_pro_monthly",
              transactionId: tx.originalTransactionId,
              ...tx,
            }),
          },
        ],
      },
    ],
  };
}

function play(): FakeNet {
  return new FakeNet().on(GOOGLE_OAUTH_TOKEN_URL, () =>
    jsonResponse({ access_token: "ya29.prueba", expires_in: 3600 }),
  );
}

function playUrl(token: string): string {
  return `${ANDROID_PUBLISHER_API}/applications/app.frecu.movil/purchases/subscriptionsv2/tokens/${token}`;
}

async function seedPurchase(
  accountId: string,
  store: "app_store" | "play",
  expiresAt: number,
  updatedAt: number,
): Promise<string> {
  const key = store === "play" ? `tok-${newTransactionId()}` : newTransactionId();
  await env.DB.prepare(
    `INSERT INTO purchases (purchase_key, account_id, store, product_id, expires_at, lookup_id, updated_at)
     VALUES (?, ?, ?, 'frecu_pro_monthly', ?, ?, ?)`,
  )
    .bind(key, accountId, store, expiresAt, key, updatedAt)
    .run();
  return key;
}

async function getAccount(session: string, deps = new FakeNet().deps()): Promise<Response> {
  return call("GET", "/account", { env: fullEnv, session, deps });
}

describe("C3: época de sesiones", () => {
  it("una sesión vieja sin época vale como época 0", async () => {
    const { account } = await googleSignIn(newSub());
    const payload = base64UrlEncodeText(JSON.stringify({ sub: account.id, iat: nowS() }));
    const key = await crypto.subtle.importKey(
      "raw",
      new TextEncoder().encode(SECRET),
      { name: "HMAC", hash: "SHA-256" },
      false,
      ["sign"],
    );
    const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(`v1.${payload}`));
    const legacy = `v1.${payload}.${base64UrlEncode(new Uint8Array(sig))}`;
    expect(await verifySession(SECRET, legacy)).toEqual({ accountId: account.id, epoch: 0 });
    const res = await getAccount(legacy);
    expect(res.status).toBe(200);
    const renewed = ((await res.json()) as SignedIn).session;
    expect((await verifySession(SECRET, renewed))?.epoch).toBe(0);
  });

  it("subir la época invalida las sesiones emitidas antes; las nuevas llevan la época", async () => {
    const sub = newSub();
    const { session, account } = await googleSignIn(sub);
    await env.DB.prepare("UPDATE accounts SET session_epoch = 3 WHERE id = ?").bind(account.id).run();
    const res = await getAccount(session);
    expect(res.status).toBe(401);
    expect(await res.json()).toEqual({ error: "no_session" });
    // También en las rutas que usan accountFromRequest (DELETE, /pro/link, Room).
    expect((await call("DELETE", "/account", { env: fullEnv, session })).status).toBe(401);
    expect((await getAccount(await createSession(SECRET, account.id, Date.now(), 2))).status).toBe(401);

    const again = await googleSignIn(sub);
    expect((await verifySession(SECRET, again.session))?.epoch).toBe(3);
    expect((await getAccount(again.session)).status).toBe(200);
  });
});

describe("C4: nonce en Google y Apple", () => {
  it("Google: acepta el nonce correcto y rechaza uno distinto o ausente", async () => {
    const raw = "nonce-aleatorio-de-la-app";
    const token = await idToken(googleKey, googleClaims(newSub(), { nonce: await sha256Hex(raw) }));
    const ok = await call("POST", "/auth/google", { env: fullEnv, deps: net().deps(), body: { idToken: token, nonce: raw } });
    expect(ok.status).toBe(200);

    const wrong = await call("POST", "/auth/google", { env: fullEnv, deps: net().deps(), body: { idToken: token, nonce: "otro" } });
    expect(wrong.status).toBe(401);
    expect(await wrong.json()).toEqual({ error: "invalid_token" });
    const missing = await call("POST", "/auth/google", { env: fullEnv, deps: net().deps(), body: { idToken: token } });
    expect(missing.status).toBe(401);
  });

  it("un token sin nonce vale hasta que REQUIRE_SIGNIN_NONCE = 1", async () => {
    const body = { identityToken: await idToken(appleKey, appleClaims(newSub())) };
    expect((await call("POST", "/auth/apple", { env: fullEnv, deps: net().deps(), body })).status).toBe(200);
    const strict = testEnv({ ...fullEnv, REQUIRE_SIGNIN_NONCE: "1" });
    const res = await call("POST", "/auth/apple", { env: strict, deps: net().deps(), body: { ...body, nonce: "x" } });
    expect(res.status).toBe(401);
  });

  it("Apple: compara el SHA-256 del nonce en hex", async () => {
    const raw = "otro-nonce";
    const identityToken = await idToken(appleKey, appleClaims(newSub(), { nonce: await sha256Hex(raw) }));
    const strict = testEnv({ ...fullEnv, REQUIRE_SIGNIN_NONCE: "1" });
    expect((await call("POST", "/auth/apple", { env: strict, deps: net().deps(), body: { identityToken, nonce: raw } })).status).toBe(200);
    expect((await call("POST", "/auth/apple", { env: strict, deps: net().deps(), body: { identityToken, nonce: `${raw}!` } })).status).toBe(401);
  });
});

describe("C1/C7: reconsulta de compras ligadas", () => {
  it("un Pro vigente se vuelve a confirmar a las 24 h y un reembolso de Apple lo quita", async () => {
    const { session, account } = await googleSignIn(newSub());
    const tx = await seedPurchase(account.id, "app_store", Date.now() + 20 * DAY, Date.now() - PRO_VERIFY_MS - 1000);
    const store = new FakeNet().on(APP_STORE_API, async () =>
      jsonResponse(
        await appleStatuses({ originalTransactionId: tx, expiresDate: Date.now() + 20 * DAY, revocationDate: Date.now() - DAY }),
      ),
    );
    const res = await getAccount(session, store.deps());
    expect(((await res.json()) as SignedIn).account.pro).toMatchObject({ active: false });
    expect(store.calls).toHaveLength(1);

    // Confirmada hace menos de 24 h: no se consulta.
    const fresh = await googleSignIn(newSub());
    await seedPurchase(fresh.account.id, "app_store", Date.now() + 20 * DAY, Date.now() - PRO_VERIFY_MS + 60_000);
    const quiet = new FakeNet();
    const ok = await getAccount(fresh.session, quiet.deps());
    expect(((await ok.json()) as SignedIn).account.pro).toMatchObject({ active: true });
    expect(quiet.calls).toHaveLength(0);
  });

  it("Play: una suscripción revocada (EXPIRED) o suspendida deja de dar Pro aunque expiryTime siga en el futuro", async () => {
    for (const state of ["SUBSCRIPTION_STATE_EXPIRED", "SUBSCRIPTION_STATE_ON_HOLD"]) {
      const { session, account } = await googleSignIn(newSub());
      const token = await seedPurchase(account.id, "play", Date.now() + 20 * DAY, Date.now() - 2 * DAY);
      const store = play().on(playUrl(token), () =>
        jsonResponse({
          subscriptionState: state,
          lineItems: [{ productId: "frecu_pro_monthly", expiryTime: new Date(Date.now() + 20 * DAY).toISOString() }],
        }),
      );
      const res = await getAccount(session, store.deps());
      expect(((await res.json()) as SignedIn).account.pro).toMatchObject({ active: false });
    }
  });

  it("si la tienda ya no reconoce una compra vigente, deja de dar Pro", async () => {
    const { session, account } = await googleSignIn(newSub());
    const token = await seedPurchase(account.id, "play", Date.now() + 20 * DAY, Date.now() - 2 * DAY);
    const store = play().on(playUrl(token), () => new Response("gone", { status: 410 }));
    const res = await getAccount(session, store.deps());
    expect(((await res.json()) as SignedIn).account.pro).toMatchObject({ active: false });
  });

  it("si la tienda falla, responde con lo guardado y reintenta en la próxima", async () => {
    const { session, account } = await googleSignIn(newSub());
    const tx = await seedPurchase(account.id, "app_store", Date.now() + 20 * DAY, Date.now() - 2 * DAY);
    const down = new FakeNet().on(APP_STORE_API, () => new Response("caído", { status: 500 }));
    const res = await getAccount(session, down.deps());
    expect(((await res.json()) as SignedIn).account.pro).toMatchObject({ active: true });
    const saved = await row<{ updated_at: number }>("SELECT updated_at FROM purchases WHERE purchase_key = ?", tx);
    expect(saved!.updated_at).toBeLessThan(Date.now() - DAY);
  });

  it("un Pro vencido se consulta con esperas crecientes y nunca después de un año", () => {
    const now = Date.now();
    const p = (expiredAgo: number) => ({
      purchase_key: "k",
      account_id: "a",
      store: "app_store" as const,
      product_id: "frecu_pro_monthly",
      expires_at: now - expiredAgo,
      lookup_id: "k",
      updated_at: 0,
      environment: null,
    });
    expect(recheckWait(p(-DAY), now)).toBe(DAY);
    expect(recheckWait(p(DAY), now)).toBe(60 * 60 * 1000);
    expect(recheckWait(p(10 * DAY), now)).toBe(DAY);
    expect(recheckWait(p(100 * DAY), now)).toBe(7 * DAY);
    expect(recheckWait(p(400 * DAY), now)).toBe(Number.POSITIVE_INFINITY);
  });

  it("vencido hace 10 días: no se consulta antes de un día; hace dos años: nunca", async () => {
    const { session, account } = await googleSignIn(newSub());
    await seedPurchase(account.id, "app_store", Date.now() - 10 * DAY, Date.now() - 2 * 60 * 60 * 1000);
    const other = await googleSignIn(newSub());
    await seedPurchase(other.account.id, "app_store", Date.now() - 730 * DAY, 0);
    const quiet = new FakeNet();
    await getAccount(session, quiet.deps());
    await getAccount(other.session, quiet.deps());
    expect(quiet.calls).toHaveLength(0);
  });

  it(`consulta como mucho ${MAX_RECHECKS} compras por GET /account`, async () => {
    const { session, account } = await googleSignIn(newSub());
    for (let i = 0; i < 4; i++) {
      await seedPurchase(account.id, "app_store", Date.now() + (10 + i) * DAY, Date.now() - 2 * DAY);
    }
    const store = new FakeNet().on(APP_STORE_API, (c) =>
      appleStatuses({ originalTransactionId: c.url.split("/").pop()!, expiresDate: Date.now() + 40 * DAY }).then((b) =>
        jsonResponse(b),
      ),
    );
    await getAccount(session, store.deps());
    expect(store.calls).toHaveLength(MAX_RECHECKS);
  });
});

describe("C2: compras ligadas a la cuenta (appAccountToken / obfuscatedAccountId)", () => {
  it("el token sale de provider + sub y se repite al volver a crear la cuenta", async () => {
    expect(await storeAccountToken("google", "abc")).toBe(await storeAccountToken("google", "abc"));
    expect(await storeAccountToken("google", "abc")).not.toBe(await storeAccountToken("apple", "abc"));
    const sub = newSub();
    const first = await appleSignIn(sub);
    expect((await call("DELETE", "/account", { env: fullEnv, session: first.session })).status).toBe(204);
    const second = await appleSignIn(sub);
    expect(second.account.id).not.toBe(first.account.id);
    expect(second.account.storeAccountToken).toBe(first.account.storeAccountToken);
  });

  it("iOS: liga si el appAccountToken es de la cuenta y responde 409 si es de otra", async () => {
    const mine = await googleSignIn(newSub());
    const tx = newTransactionId();
    const statuses = (token: string) =>
      new FakeNet().on(APP_STORE_API, async () =>
        jsonResponse(
          await appleStatuses({ originalTransactionId: tx, expiresDate: Date.now() + 30 * DAY, appAccountToken: token.toUpperCase() }),
        ),
      );
    const body = { platform: "ios", productId: "frecu_pro_monthly", transactionId: tx };
    const ok = await call("POST", "/pro/link", {
      env: fullEnv,
      session: mine.session,
      deps: statuses(mine.account.storeAccountToken).deps(),
      body,
    });
    expect(ok.status).toBe(200);

    const other = await googleSignIn(newSub());
    const tx2 = newTransactionId();
    const foreign = new FakeNet().on(APP_STORE_API, async () =>
      jsonResponse(
        await appleStatuses({ originalTransactionId: tx2, expiresDate: Date.now() + 30 * DAY, appAccountToken: mine.account.storeAccountToken }),
      ),
    );
    const res = await call("POST", "/pro/link", {
      env: fullEnv,
      session: other.session,
      deps: foreign.deps(),
      body: { ...body, transactionId: tx2 },
    });
    expect(res.status).toBe(409);
    expect(await res.json()).toEqual({ error: "taken", hint: null });
    expect(await row("SELECT 1 FROM purchases WHERE purchase_key = ?", tx2)).toBeNull();
  });

  it("Android: compara obfuscatedExternalAccountId; sin él la compra vale igual", async () => {
    const mine = await googleSignIn(newSub());
    const other = await googleSignIn(newSub());
    const token = `tok-${newTransactionId()}`;
    const store = (obfuscated?: string) =>
      play().on(playUrl(token), () =>
        jsonResponse({
          subscriptionState: "SUBSCRIPTION_STATE_ACTIVE",
          ...(obfuscated ? { externalAccountIdentifiers: { obfuscatedExternalAccountId: obfuscated } } : {}),
          lineItems: [{ productId: "frecu_pro_monthly", expiryTime: new Date(Date.now() + 30 * DAY).toISOString() }],
        }),
      );
    const body = { platform: "android", productId: "frecu_pro_monthly", purchaseToken: token };
    const refused = await call("POST", "/pro/link", {
      env: fullEnv,
      session: other.session,
      deps: store(mine.account.storeAccountToken).deps(),
      body,
    });
    expect(refused.status).toBe(409);
    const ok = await call("POST", "/pro/link", {
      env: fullEnv,
      session: mine.session,
      deps: store(mine.account.storeAccountToken).deps(),
      body,
    });
    expect(ok.status).toBe(200);
    const legacy = await googleSignIn(newSub());
    const token2 = `tok-${newTransactionId()}`;
    const plain = play().on(playUrl(token2), () =>
      jsonResponse({
        subscriptionState: "SUBSCRIPTION_STATE_ACTIVE",
        lineItems: [{ productId: "frecu_pro_monthly", expiryTime: new Date(Date.now() + 30 * DAY).toISOString() }],
      }),
    );
    const res = await call("POST", "/pro/link", {
      env: fullEnv,
      session: legacy.session,
      deps: plain.deps(),
      body: { ...body, purchaseToken: token2 },
    });
    expect(res.status).toBe(200);
  });
});

describe("C5: entorno de la compra", () => {
  it("guarda Sandbox (App Store sandbox o tester de Play) y Production", async () => {
    const { session } = await googleSignIn(newSub());
    const tx = newTransactionId();
    const sandbox = new FakeNet()
      .on(APP_STORE_API, () => jsonResponse({ errorCode: 4040010 }, 404))
      .on(APP_STORE_SANDBOX_API, async () =>
        jsonResponse(await appleStatuses({ originalTransactionId: tx, expiresDate: Date.now() + DAY })),
      );
    const body = { platform: "ios", productId: "frecu_pro_monthly", transactionId: tx };
    expect((await call("POST", "/pro/link", { env: fullEnv, session, deps: sandbox.deps(), body })).status).toBe(200);
    expect(await row("SELECT environment FROM purchases WHERE purchase_key = ?", tx)).toEqual({ environment: "Sandbox" });

    const tx2 = newTransactionId();
    const prod = new FakeNet().on(APP_STORE_API, async () =>
      jsonResponse(await appleStatuses({ originalTransactionId: tx2, expiresDate: Date.now() + DAY })),
    );
    await call("POST", "/pro/link", { env: fullEnv, session, deps: prod.deps(), body: { ...body, transactionId: tx2 } });
    expect(await row("SELECT environment FROM purchases WHERE purchase_key = ?", tx2)).toEqual({ environment: "Production" });

    const token = `tok-${newTransactionId()}`;
    const tester = play().on(playUrl(token), () =>
      jsonResponse({
        subscriptionState: "SUBSCRIPTION_STATE_ACTIVE",
        testPurchase: {},
        lineItems: [{ productId: "frecu_pro_monthly", expiryTime: new Date(Date.now() + DAY).toISOString() }],
      }),
    );
    await call("POST", "/pro/link", {
      env: fullEnv,
      session,
      deps: tester.deps(),
      body: { platform: "android", productId: "frecu_pro_monthly", purchaseToken: token },
    });
    expect(await row("SELECT environment FROM purchases WHERE purchase_key = ?", token)).toEqual({ environment: "Sandbox" });
  });
});

describe("C12: notificaciones servidor a servidor de Sign in with Apple", () => {
  async function notify(
    type: string,
    sub: string,
    extra: Record<string, unknown> = {},
    key: TestKey = appleKey,
  ): Promise<Response> {
    const payload = await idToken(key, {
      iss: "https://appleid.apple.com",
      aud: "app.frecu.movil",
      iat: nowS(),
      jti: `jti-${sub}-${type}`,
      events: JSON.stringify({ type, sub, event_time: Date.now(), ...extra }),
    });
    return call("POST", "/auth/apple/notifications", { env: fullEnv, deps: net().deps(), body: { payload } });
  }

  it("account-delete borra la cuenta y sus compras", async () => {
    const sub = newSub();
    const { account } = await appleSignIn(sub);
    await seedPurchase(account.id, "app_store", Date.now() + DAY, Date.now());
    const res = await notify("account-delete", sub);
    expect(res.status).toBe(200);
    expect(await row("SELECT id FROM accounts WHERE id = ?", account.id)).toBeNull();
    expect(await row("SELECT 1 FROM purchases WHERE account_id = ?", account.id)).toBeNull();
  });

  it("consent-revoked cierra todas las sesiones y olvida el token de Apple", async () => {
    const sub = newSub();
    const { session, account } = await appleSignIn(sub);
    await env.DB.prepare("UPDATE accounts SET apple_refresh_token = 'enc1.x.y' WHERE id = ?").bind(account.id).run();
    expect((await notify("consent-revoked", sub)).status).toBe(200);
    expect((await getAccount(session)).status).toBe(401);
    expect(await row("SELECT session_epoch, apple_refresh_token FROM accounts WHERE id = ?", account.id)).toEqual({
      session_epoch: 1,
      apple_refresh_token: null,
    });
    // Volver a entrar da una sesión con la época nueva.
    const again = await appleSignIn(sub);
    expect((await getAccount(again.session)).status).toBe(200);
  });

  it("email-disabled y email-enabled marcan el reenvío del correo de relevo", async () => {
    const sub = newSub();
    const { account } = await appleSignIn(sub);
    await notify("email-disabled", sub, { email: `${sub}@privaterelay.appleid.com`, is_private_email: "true" });
    expect(await row("SELECT email_disabled FROM accounts WHERE id = ?", account.id)).toEqual({ email_disabled: 1 });
    await notify("email-enabled", sub, { email: "nuevo@privaterelay.appleid.com" });
    expect(await row("SELECT email_disabled, email FROM accounts WHERE id = ?", account.id)).toEqual({
      email_disabled: 0,
      email: "nuevo@privaterelay.appleid.com",
    });
  });

  it("200 con una cuenta desconocida o un tipo nuevo; 401 con otra firma, otro aud o una notificación vieja", async () => {
    expect((await notify("account-delete", "no-existe")).status).toBe(200);
    expect((await notify("tipo-futuro", "no-existe")).status).toBe(200);
    const forged = await rsaKey("a1");
    expect((await notify("account-delete", "x", {}, forged)).status).toBe(401);

    const otherAud = await idToken(appleKey, {
      iss: "https://appleid.apple.com",
      aud: "otra.app",
      iat: nowS(),
      events: JSON.stringify({ type: "account-delete", sub: "x" }),
    });
    const res = await call("POST", "/auth/apple/notifications", { env: fullEnv, deps: net().deps(), body: { payload: otherAud } });
    expect(res.status).toBe(401);

    const old = await idToken(appleKey, {
      iss: "https://appleid.apple.com",
      aud: "app.frecu.movil",
      iat: nowS() - APPLE_EVENT_MAX_AGE_MS / 1000 - 60,
      events: JSON.stringify({ type: "account-delete", sub: "x" }),
    });
    const stale = await call("POST", "/auth/apple/notifications", { env: fullEnv, deps: net().deps(), body: { payload: old } });
    expect(stale.status).toBe(401);
    const bad = await call("POST", "/auth/apple/notifications", { env: fullEnv, body: { nada: 1 } });
    expect(bad.status).toBe(400);
  });
});

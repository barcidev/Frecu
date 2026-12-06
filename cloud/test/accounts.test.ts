import { env, exports } from "cloudflare:workers";
import { beforeAll, beforeEach, describe, expect, it } from "vitest";
import { APPLE_JWKS_URL, APPLE_REVOKE_URL, APPLE_TOKEN_URL } from "../src/accounts/apple";
import { GOOGLE_JWKS_URL } from "../src/accounts/google";
import { clearJwksCache, decodeJwt } from "../src/accounts/jwt";
import { accountsRoute, maskEmail, ownValue, PRO_RECHECK_MS } from "../src/accounts/routes";
import { openSecret, sealSecret } from "../src/accounts/secret_box";
import { createSession, SESSION_MAX_AGE_MS, verifySessionToken } from "../src/accounts/session";
import { APP_STORE_API, APP_STORE_SANDBOX_API } from "../src/accounts/store_apple";
import {
  ANDROID_PUBLISHER_API,
  GOOGLE_OAUTH_TOKEN_URL,
  clearGoogleTokenCache,
} from "../src/accounts/store_google";
import {
  BASE,
  call,
  ecKey,
  FakeNet,
  idToken,
  jsonResponse,
  newIp,
  nowS,
  rsaKey,
  signedInfo,
  type TestKey,
  testEnv,
  verifiesWith,
} from "./accounts_helpers";

const GOOGLE_WEB = "web-client.apps.googleusercontent.com";
const APPLE_SERVICE_ID = "app.frecu.movil.signin";
const SERVICE_EMAIL = "frecu@proyecto.iam.gserviceaccount.com";
const DAY = 24 * 60 * 60 * 1000;

let googleKey: TestKey;
let appleKey: TestKey;
let signinKey: TestKey;
let iapKey: TestKey;
let storeKey: TestKey;
let playKey: TestKey;
let fullEnv: Env;

beforeAll(async () => {
  [googleKey, appleKey, signinKey, iapKey, storeKey, playKey] = await Promise.all([
    rsaKey("g1"),
    rsaKey("a1"),
    ecKey("SIGNIN1"),
    ecKey("IAP1"),
    ecKey("STORE1"),
    rsaKey("play1"),
  ]);
  fullEnv = testEnv({
    GOOGLE_CLIENT_IDS: `${GOOGLE_WEB}, ios-client.apps.googleusercontent.com`,
    APPLE_CLIENT_IDS: `app.frecu.movil,${APPLE_SERVICE_ID}`,
    APPLE_SIGNIN_KEY_ID: "SIGNIN1",
    APPLE_SIGNIN_PRIVATE_KEY: signinKey.pem,
    APPLE_IAP_KEY_ID: "IAP1",
    APPLE_IAP_ISSUER_ID: "emisor-de-prueba",
    APPLE_IAP_PRIVATE_KEY: iapKey.pem,
    GOOGLE_PLAY_SERVICE_ACCOUNT: JSON.stringify({
      client_email: SERVICE_EMAIL,
      private_key: playKey.pem,
      token_uri: GOOGLE_OAUTH_TOKEN_URL,
    }),
  });
});

beforeEach(() => {
  clearJwksCache();
  clearGoogleTokenCache();
});

/** Red con los JWKS de Google y Apple. */
function net(): FakeNet {
  return new FakeNet()
    .on(GOOGLE_JWKS_URL, () => jsonResponse({ keys: [googleKey.jwk] }))
    .on(APPLE_JWKS_URL, () => jsonResponse({ keys: [appleKey.jwk] }));
}

function googleClaims(sub: string, extra: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    iss: "https://accounts.google.com",
    aud: GOOGLE_WEB,
    sub,
    email: `${sub}@gmail.com`,
    email_verified: true,
    name: "Jorge Palacio",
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
    email: "abc123@privaterelay.appleid.com",
    iat: nowS(),
    exp: nowS() + 600,
    ...extra,
  };
}

interface SignedIn {
  session: string;
  account: Record<string, unknown> & { id: string };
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

let subSeq = 0;
function newSub(): string {
  subSeq += 1;
  return `usuario${Date.now()}${subSeq}`;
}

async function count(sql: string, ...params: unknown[]): Promise<number> {
  const row = await env.DB.prepare(sql).bind(...params).first<{ n: number }>();
  return row?.n ?? 0;
}

describe("sesión firmada", () => {
  it("valida la firma y rechaza sesiones alteradas o de otro secreto", async () => {
    const id = "acc_0123456789abcdef0123456789abcdef";
    const session = await createSession("secreto", id);
    expect(session).toMatch(/^v1\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$/);
    expect(await verifySessionToken("secreto", session)).toBe(id);
    expect(await verifySessionToken("otro", session)).toBeUndefined();

    const [v, , sig] = session.split(".");
    const forged = btoa(JSON.stringify({ sub: "acc_ffffffffffffffffffffffffffffffff", iat: 1 }))
      .replace(/=+$/, "")
      .replace(/\+/g, "-")
      .replace(/\//g, "_");
    expect(await verifySessionToken("secreto", `${v}.${forged}.${sig}`)).toBeUndefined();
    expect(await verifySessionToken("secreto", "v2.a.b")).toBeUndefined();
    expect(await verifySessionToken("secreto", "basura")).toBeUndefined();
  });

  it("vence a los 90 días y rechaza un iat en el futuro", async () => {
    const id = "acc_0123456789abcdef0123456789abcdef";
    const t0 = Date.UTC(2026, 11, 1);
    const session = await createSession("secreto", id, t0);
    expect(await verifySessionToken("secreto", session, t0 + SESSION_MAX_AGE_MS - 1000)).toBe(id);
    expect(await verifySessionToken("secreto", session, t0 + SESSION_MAX_AGE_MS + 1000)).toBeUndefined();
    expect(await verifySessionToken("secreto", session, t0 - 60 * 60 * 1000)).toBeUndefined();
  });

  it("GET /account devuelve una sesión nueva; la vencida responde 401", async () => {
    const { session, account } = await googleSignIn(newSub());
    const later = Date.now() + 30 * DAY;
    const res = await call("GET", "/account", { env: fullEnv, session, deps: net().deps(() => later) });
    expect(res.status).toBe(200);
    const body = (await res.json()) as { session: string; account: { id: string } };
    expect(body.account.id).toBe(account.id);
    expect(body.session).not.toBe(session);
    const muchLater = Date.now() + SESSION_MAX_AGE_MS + DAY;
    expect(await verifySessionToken(fullEnv.SESSION_SECRET!, body.session, muchLater)).toBe(account.id);

    const expired = await call("GET", "/account", { env: fullEnv, session, deps: net().deps(() => muchLater) });
    expect(expired.status).toBe(401);
    expect(await expired.json()).toEqual({ error: "no_session" });
  });

  it("GET /account: 401 no_session sin sesión, con sesión inválida o de una cuenta borrada", async () => {
    expect(await (await call("GET", "/account", { env: fullEnv })).json()).toEqual({ error: "no_session" });
    const bad = await call("GET", "/account", { env: fullEnv, session: "v1.x.y" });
    expect(bad.status).toBe(401);

    const { session, account } = await googleSignIn(newSub());
    const ok = await call("GET", "/account", { env: fullEnv, session });
    expect(ok.status).toBe(200);
    expect(ok.headers.get("Cache-Control")).toBe("no-store");
    expect(((await ok.json()) as { account: { id: string } }).account.id).toBe(account.id);

    await env.DB.prepare("DELETE FROM accounts WHERE id = ?").bind(account.id).run();
    const gone = await call("GET", "/account", { env: fullEnv, session });
    expect(gone.status).toBe(401);
    expect(await gone.json()).toEqual({ error: "no_session" });
  });

  it("503 not_configured sin SESSION_SECRET", async () => {
    const res = await call("GET", "/account", { env: testEnv({ SESSION_SECRET: undefined }) });
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: "not_configured" });
  });
});

describe("POST /auth/google", () => {
  it("crea la cuenta y la actualiza en el siguiente inicio (upsert por provider + sub)", async () => {
    const sub = newSub();
    const first = await googleSignIn(sub);
    expect(first.account).toEqual({
      id: expect.stringMatching(/^acc_[0-9a-f]{32}$/),
      provider: "google",
      email: `${sub}@gmail.com`,
      name: "Jorge Palacio",
      storeAccountToken: expect.stringMatching(/^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/),
      pro: null,
    });
    expect(await verifySessionToken("secreto-de-sesion-de-prueba", first.session)).toBe(first.account.id);

    const second = await googleSignIn(sub, { name: "Jorge P." });
    expect(second.account.id).toBe(first.account.id);
    expect(second.account.storeAccountToken).toBe(first.account.storeAccountToken);
    expect(second.account.name).toBe("Jorge P.");
    expect(await count("SELECT COUNT(*) AS n FROM accounts WHERE sub = ?", sub)).toBe(1);
  });

  it("acepta el emisor sin https y no guarda un correo sin verificar", async () => {
    const { account } = await googleSignIn(newSub(), { iss: "accounts.google.com", email_verified: false });
    expect(account.email).toBeNull();
  });

  it.each([
    ["aud de otra app", { aud: "otra-app.apps.googleusercontent.com" }],
    ["iss ajeno", { iss: "https://evil.example" }],
    ["vencido", { exp: nowS() - 3600 }],
  ])("401 invalid_token con %s", async (_, extra) => {
    const res = await call("POST", "/auth/google", {
      env: fullEnv,
      deps: net().deps(),
      body: { idToken: await idToken(googleKey, googleClaims(newSub(), extra)) },
    });
    expect(res.status).toBe(401);
    expect(await res.json()).toEqual({ error: "invalid_token" });
  });

  it("401 invalid_token con firma de otra clave y el mismo kid", async () => {
    const impostor = { ...(await rsaKey("g1")) };
    const res = await call("POST", "/auth/google", {
      env: fullEnv,
      deps: net().deps(),
      body: { idToken: await idToken(impostor, googleClaims(newSub())) },
    });
    expect(res.status).toBe(401);
  });

  it("400 sin idToken, 503 sin GOOGLE_CLIENT_IDS y 502 si Google no entrega sus claves", async () => {
    expect((await call("POST", "/auth/google", { env: fullEnv, body: {} })).status).toBe(400);
    expect((await call("POST", "/auth/google", { env: fullEnv, body: "no es json" })).status).toBe(400);
    const notConfigured = await call("POST", "/auth/google", { body: { idToken: "x.y.z" } });
    expect(notConfigured.status).toBe(503);
    expect(await notConfigured.json()).toEqual({ error: "not_configured" });

    const down = new FakeNet().on(GOOGLE_JWKS_URL, () => new Response("caído", { status: 503 }));
    const res = await call("POST", "/auth/google", {
      env: fullEnv,
      deps: down.deps(),
      body: { idToken: await idToken(googleKey, googleClaims(newSub())) },
    });
    expect(res.status).toBe(502);
    expect(await res.json()).toEqual({ error: "store_unavailable" });
  });
});

describe("POST /auth/apple", () => {
  it("verifica el token, guarda el nombre y canjea el código con client_secret ES256", async () => {
    const sub = newSub();
    const network = net().on(APPLE_TOKEN_URL, () =>
      jsonResponse({ access_token: "a", refresh_token: "r-apple-1", id_token: "x" }),
    );
    const res = await call("POST", "/auth/apple", {
      env: fullEnv,
      deps: network.deps(),
      body: {
        identityToken: await idToken(appleKey, appleClaims(sub)),
        authorizationCode: "codigo-1",
        givenName: "Jorge",
        familyName: "Palacio",
      },
    });
    expect(res.status).toBe(200);
    const { account } = (await res.json()) as SignedIn;
    expect(account).toMatchObject({
      provider: "apple",
      email: "abc123@privaterelay.appleid.com",
      name: "Jorge Palacio",
      pro: null,
    });

    const [exchange] = network.callsTo(APPLE_TOKEN_URL);
    const form = new URLSearchParams(exchange.body);
    expect(form.get("client_id")).toBe("app.frecu.movil");
    expect(form.get("code")).toBe("codigo-1");
    expect(form.get("grant_type")).toBe("authorization_code");
    expect(form.has("redirect_uri")).toBe(false);
    const secret = form.get("client_secret")!;
    expect(await verifiesWith(secret, signinKey)).toBe(true);
    const { header, claims } = decodeJwt(secret);
    expect(header).toMatchObject({ alg: "ES256", kid: "SIGNIN1" });
    expect(claims).toMatchObject({ iss: "44YB79XJL7", aud: "https://appleid.apple.com", sub: "app.frecu.movil" });

    const row = await env.DB.prepare("SELECT apple_refresh_token, apple_client_id FROM accounts WHERE id = ?")
      .bind(account.id)
      .first();
    const saved = row as { apple_refresh_token: string; apple_client_id: string };
    expect(saved.apple_client_id).toBe("app.frecu.movil");
    expect(saved.apple_refresh_token).toMatch(/^enc1\./);
    expect(saved.apple_refresh_token).not.toContain("r-apple-1");
    expect(await openSecret(fullEnv.SESSION_SECRET!, saved.apple_refresh_token)).toBe("r-apple-1");

    // El nombre solo llega la primera vez: no se borra después.
    const again = await call("POST", "/auth/apple", {
      env: fullEnv,
      deps: net().deps(),
      body: { identityToken: await idToken(appleKey, appleClaims(sub)) },
    });
    expect(((await again.json()) as SignedIn).account).toMatchObject({ id: account.id, name: "Jorge Palacio" });
  });

  it("con el Services ID (Android) manda redirect_uri; si el canje falla, la sesión se crea igual", async () => {
    const network = net().on(APPLE_TOKEN_URL, () => jsonResponse({ error: "invalid_grant" }, 400));
    const res = await call("POST", "/auth/apple", {
      env: fullEnv,
      deps: network.deps(),
      body: {
        identityToken: await idToken(appleKey, appleClaims(newSub(), { aud: APPLE_SERVICE_ID })),
        authorizationCode: "codigo-2",
      },
    });
    expect(res.status).toBe(200);
    const { account, session } = (await res.json()) as SignedIn;
    expect(session).toMatch(/^v1\./);
    expect(account.name).toBeNull();
    const form = new URLSearchParams(network.callsTo(APPLE_TOKEN_URL)[0].body);
    expect(form.get("client_id")).toBe(APPLE_SERVICE_ID);
    expect(form.get("redirect_uri")).toBe(`${BASE}/auth/apple/callback`);
    expect(await count("SELECT COUNT(*) AS n FROM accounts WHERE id = ? AND apple_refresh_token IS NULL", account.id)).toBe(1);
  });

  it.each([
    ["iss ajeno", { iss: "https://accounts.google.com" }],
    ["aud de otra app", { aud: "com.otra.app" }],
    ["vencido", { exp: nowS() - 3600 }],
  ])("401 invalid_token con %s", async (_, extra) => {
    const res = await call("POST", "/auth/apple", {
      env: fullEnv,
      deps: net().deps(),
      body: { identityToken: await idToken(appleKey, appleClaims(newSub(), extra)) },
    });
    expect(res.status).toBe(401);
    expect(await res.json()).toEqual({ error: "invalid_token" });
  });
});

describe("DELETE /account", () => {
  it("revoca el token de Apple y borra la cuenta y sus compras", async () => {
    const network = net()
      .on(APPLE_TOKEN_URL, () => jsonResponse({ refresh_token: "r-borrar" }))
      .on(APPLE_REVOKE_URL, () => new Response(null, { status: 200 }));
    const signIn = await call("POST", "/auth/apple", {
      env: fullEnv,
      deps: network.deps(),
      body: { identityToken: await idToken(appleKey, appleClaims(newSub())), authorizationCode: "c" },
    });
    const { session, account } = (await signIn.json()) as SignedIn;
    await env.DB.prepare(
      `INSERT INTO purchases (purchase_key, account_id, store, product_id, expires_at, lookup_id, updated_at)
       VALUES (?, ?, 'app_store', 'frecu_pro_annual', ?, ?, ?)`,
    )
      .bind(`del-${account.id}`, account.id, Date.now() + DAY, `del-${account.id}`, Date.now())
      .run();

    const res = await call("DELETE", "/account", { env: fullEnv, session, deps: network.deps() });
    expect(res.status).toBe(204);
    const [revoke] = network.callsTo(APPLE_REVOKE_URL);
    const form = new URLSearchParams(revoke.body);
    expect(form.get("token")).toBe("r-borrar");
    expect(form.get("token_type_hint")).toBe("refresh_token");
    expect(form.get("client_id")).toBe("app.frecu.movil");
    expect(await verifiesWith(form.get("client_secret")!, signinKey)).toBe(true);

    expect(await count("SELECT COUNT(*) AS n FROM accounts WHERE id = ?", account.id)).toBe(0);
    expect(await count("SELECT COUNT(*) AS n FROM purchases WHERE account_id = ?", account.id)).toBe(0);
    expect((await call("GET", "/account", { env: fullEnv, session })).status).toBe(401);
  });

  it("revoca un token guardado en claro antes del cifrado; uno ilegible no impide borrar", async () => {
    const network = net().on(APPLE_REVOKE_URL, () => new Response(null, { status: 200 }));
    const { session, account } = await googleSignIn(newSub());
    await env.DB.prepare("UPDATE accounts SET apple_refresh_token = ?, apple_client_id = ? WHERE id = ?")
      .bind("r-en-claro", "app.frecu.movil", account.id)
      .run();
    expect((await call("DELETE", "/account", { env: fullEnv, session, deps: network.deps() })).status).toBe(204);
    expect(new URLSearchParams(network.callsTo(APPLE_REVOKE_URL)[0].body).get("token")).toBe("r-en-claro");

    const other = await googleSignIn(newSub());
    const foreign = await sealSecret("otro-secreto", "r-ajeno");
    await env.DB.prepare("UPDATE accounts SET apple_refresh_token = ? WHERE id = ?")
      .bind(foreign, other.account.id)
      .run();
    const quiet = new FakeNet();
    expect((await call("DELETE", "/account", { env: fullEnv, session: other.session, deps: quiet.deps() })).status).toBe(204);
    expect(quiet.calls).toHaveLength(0);
    expect(await count("SELECT COUNT(*) AS n FROM accounts WHERE id = ?", other.account.id)).toBe(0);
  });

  it("sin token de Apple no llama a Apple; sin sesión responde 401", async () => {
    const { session } = await googleSignIn(newSub());
    const network = new FakeNet();
    expect((await call("DELETE", "/account", { env: fullEnv, session, deps: network.deps() })).status).toBe(204);
    expect(network.calls).toHaveLength(0);
    expect((await call("DELETE", "/account", { env: fullEnv })).status).toBe(401);
  });
});

/** Respuesta de `GET /inApps/v1/subscriptions/{id}` con una transacción firmada. */
async function appleStatuses(tx: {
  productId: string;
  originalTransactionId: string;
  expiresDate: number;
  bundleId?: string;
}): Promise<unknown> {
  const bundleId = tx.bundleId ?? "app.frecu.movil";
  return {
    environment: "Production",
    bundleId,
    data: [
      {
        subscriptionGroupIdentifier: "21000000",
        lastTransactions: [
          {
            originalTransactionId: tx.originalTransactionId,
            status: 1,
            signedTransactionInfo: await signedInfo(storeKey, {
              transactionId: tx.originalTransactionId,
              originalTransactionId: tx.originalTransactionId,
              bundleId,
              productId: tx.productId,
              expiresDate: tx.expiresDate,
              type: "Auto-Renewable Subscription",
            }),
          },
        ],
      },
    ],
  };
}

let txSeq = 0;
function newTransactionId(): string {
  txSeq += 1;
  return `2000000${Date.now()}${txSeq}`;
}

function play(): FakeNet {
  return new FakeNet().on(GOOGLE_OAUTH_TOKEN_URL, () =>
    jsonResponse({ access_token: "ya29.prueba", expires_in: 3600, token_type: "Bearer" }),
  );
}

function playUrl(token: string): string {
  return `${ANDROID_PUBLISHER_API}/applications/app.frecu.movil/purchases/subscriptionsv2/tokens/${token}`;
}

describe("POST /pro/link", () => {
  it("iOS: consulta producción y luego sandbox, y liga el Pro a la cuenta", async () => {
    const { session } = await googleSignIn(newSub());
    const tx = newTransactionId();
    const expires = Date.now() + 365 * DAY;
    const store = new FakeNet()
      .on(APP_STORE_API, () => jsonResponse({ errorCode: 4040010 }, 404))
      .on(APP_STORE_SANDBOX_API, async () =>
        jsonResponse(await appleStatuses({ productId: "frecu_pro_annual", originalTransactionId: tx, expiresDate: expires })),
      );
    const res = await call("POST", "/pro/link", {
      env: fullEnv,
      session,
      deps: store.deps(),
      body: { platform: "ios", productId: "frecu_pro_annual", transactionId: tx },
    });
    expect(res.status).toBe(200);
    const { account } = (await res.json()) as { account: Record<string, unknown> };
    expect(account.pro).toEqual({
      plan: "annual",
      store: "app_store",
      expiresAt: new Date(expires).toISOString().replace(/\.\d{3}Z$/, "Z"),
      active: true,
    });

    expect(store.calls.map((c) => c.url)).toEqual([
      `${APP_STORE_API}/inApps/v1/subscriptions/${tx}`,
      `${APP_STORE_SANDBOX_API}/inApps/v1/subscriptions/${tx}`,
    ]);
    const bearer = store.calls[0].headers.get("Authorization")!.replace(/^Bearer /, "");
    expect(await verifiesWith(bearer, iapKey)).toBe(true);
    const { header, claims } = decodeJwt(bearer);
    expect(header).toMatchObject({ alg: "ES256", kid: "IAP1", typ: "JWT" });
    expect(claims).toMatchObject({ iss: "emisor-de-prueba", aud: "appstoreconnect-v1", bid: "app.frecu.movil" });
  });

  it("iOS: 422 si el producto no es de Frecu Pro o es de otra app; 400 sin transactionId", async () => {
    const { session } = await googleSignIn(newSub());
    const tx = newTransactionId();
    const body = { platform: "ios", productId: "frecu_pro_monthly", transactionId: tx };

    const foreign = new FakeNet().on(APP_STORE_API, async () =>
      jsonResponse(await appleStatuses({ productId: "otra_cosa", originalTransactionId: tx, expiresDate: Date.now() + DAY })),
    );
    const res = await call("POST", "/pro/link", { env: fullEnv, session, deps: foreign.deps(), body });
    expect(res.status).toBe(422);
    expect(await res.json()).toEqual({ error: "invalid_receipt" });

    const otherApp = new FakeNet().on(APP_STORE_API, async () =>
      jsonResponse(
        await appleStatuses({
          productId: "frecu_pro_monthly",
          originalTransactionId: tx,
          expiresDate: Date.now() + DAY,
          bundleId: "com.otra.app",
        }),
      ),
    );
    expect((await call("POST", "/pro/link", { env: fullEnv, session, deps: otherApp.deps(), body })).status).toBe(422);

    const badProduct = await call("POST", "/pro/link", {
      env: fullEnv,
      session,
      body: { ...body, productId: "monedas_100" },
    });
    expect(badProduct.status).toBe(422);
    const noTx = await call("POST", "/pro/link", {
      env: fullEnv,
      session,
      body: { platform: "ios", productId: "frecu_pro_monthly" },
    });
    expect(noTx.status).toBe(400);
  });

  it("iOS: 409 taken con el correo enmascarado si la compra es de otra cuenta", async () => {
    const owner = await googleSignIn(newSub(), { email: "jorge.p@gmail.com" });
    const other = await googleSignIn(newSub());
    const tx = newTransactionId();
    const store = () =>
      new FakeNet().on(APP_STORE_API, async () =>
        jsonResponse(await appleStatuses({ productId: "frecu_pro_monthly", originalTransactionId: tx, expiresDate: Date.now() + DAY })),
      );
    const body = { platform: "ios", productId: "frecu_pro_monthly", transactionId: tx };
    expect((await call("POST", "/pro/link", { env: fullEnv, session: owner.session, deps: store().deps(), body })).status).toBe(200);

    const res = await call("POST", "/pro/link", { env: fullEnv, session: other.session, deps: store().deps(), body });
    expect(res.status).toBe(409);
    expect(await res.json()).toEqual({ error: "taken", hint: "j•••@gmail.com" });

    // La misma cuenta puede volver a ligarla.
    expect((await call("POST", "/pro/link", { env: fullEnv, session: owner.session, deps: store().deps(), body })).status).toBe(200);
  });

  it("iOS: una compra vencida se guarda con active false; 502 si Apple falla; 503 sin clave", async () => {
    const { session } = await googleSignIn(newSub());
    const tx = newTransactionId();
    const body = { platform: "ios", productId: "frecu_pro_monthly", transactionId: tx };
    const expired = new FakeNet().on(APP_STORE_API, async () =>
      jsonResponse(await appleStatuses({ productId: "frecu_pro_monthly", originalTransactionId: tx, expiresDate: Date.now() - DAY })),
    );
    const res = await call("POST", "/pro/link", { env: fullEnv, session, deps: expired.deps(), body });
    expect(res.status).toBe(200);
    expect(((await res.json()) as { account: { pro: unknown } }).account.pro).toMatchObject({
      plan: "monthly",
      active: false,
    });

    const down = new FakeNet().on(APP_STORE_API, () => new Response("caído", { status: 500 }));
    const failed = await call("POST", "/pro/link", { env: fullEnv, session, deps: down.deps(), body });
    expect(failed.status).toBe(502);
    expect(await failed.json()).toEqual({ error: "store_unavailable" });

    const noKey = testEnv({ APPLE_IAP_PRIVATE_KEY: undefined });
    const signed = await googleSignIn(newSub());
    const res503 = await call("POST", "/pro/link", { env: noKey, session: signed.session, body });
    expect(res503.status).toBe(503);
  });

  it("Android: cuenta de servicio con JWT RS256, liga el Pro y guarda también el linkedPurchaseToken", async () => {
    const { session, account } = await googleSignIn(newSub());
    const token = `tok-${Date.now()}`;
    const expires = Date.now() + 30 * DAY;
    const store = play().on(playUrl(token), () =>
      jsonResponse({
        subscriptionState: "SUBSCRIPTION_STATE_ACTIVE",
        linkedPurchaseToken: `viejo-${token}`,
        lineItems: [{ productId: "frecu_pro_monthly", expiryTime: new Date(expires).toISOString() }],
      }),
    );
    const res = await call("POST", "/pro/link", {
      env: fullEnv,
      session,
      deps: store.deps(),
      body: { platform: "android", productId: "frecu_pro_monthly", purchaseToken: token },
    });
    expect(res.status).toBe(200);
    expect(((await res.json()) as { account: { pro: unknown } }).account.pro).toMatchObject({
      plan: "monthly",
      store: "play",
      active: true,
    });

    const [oauth] = store.callsTo(GOOGLE_OAUTH_TOKEN_URL);
    const form = new URLSearchParams(oauth.body);
    expect(form.get("grant_type")).toBe("urn:ietf:params:oauth:grant-type:jwt-bearer");
    const assertion = form.get("assertion")!;
    expect(await verifiesWith(assertion, playKey)).toBe(true);
    expect(decodeJwt(assertion).claims).toMatchObject({
      iss: SERVICE_EMAIL,
      scope: "https://www.googleapis.com/auth/androidpublisher",
      aud: GOOGLE_OAUTH_TOKEN_URL,
    });
    expect(store.callsTo(playUrl(token))[0].headers.get("Authorization")).toBe("Bearer ya29.prueba");

    const keys = await env.DB.prepare("SELECT purchase_key, lookup_id FROM purchases WHERE account_id = ? ORDER BY purchase_key")
      .bind(account.id)
      .all();
    expect(keys.results).toEqual([
      { purchase_key: token, lookup_id: token },
      { purchase_key: `viejo-${token}`, lookup_id: token },
    ]);
  });

  it("Android: 409 si el linkedPurchaseToken es de otra cuenta; 422 si Google no conoce el token", async () => {
    const owner = await googleSignIn(newSub(), { email: "ana@example.com" });
    const other = await googleSignIn(newSub());
    const old = `viejo-${Date.now()}`;
    const first = play().on(playUrl(old), () =>
      jsonResponse({
        subscriptionState: "SUBSCRIPTION_STATE_EXPIRED",
        lineItems: [{ productId: "frecu_pro_annual", expiryTime: new Date(Date.now() - DAY).toISOString() }],
      }),
    );
    const linked = await call("POST", "/pro/link", {
      env: fullEnv,
      session: owner.session,
      deps: first.deps(),
      body: { platform: "android", productId: "frecu_pro_annual", purchaseToken: old },
    });
    expect(((await linked.json()) as { account: { pro: unknown } }).account.pro).toMatchObject({ active: false });

    const renewed = `nuevo-${Date.now()}`;
    const second = play().on(playUrl(renewed), () =>
      jsonResponse({
        subscriptionState: "SUBSCRIPTION_STATE_ACTIVE",
        linkedPurchaseToken: old,
        lineItems: [{ productId: "frecu_pro_annual", expiryTime: new Date(Date.now() + DAY).toISOString() }],
      }),
    );
    const res = await call("POST", "/pro/link", {
      env: fullEnv,
      session: other.session,
      deps: second.deps(),
      body: { platform: "android", productId: "frecu_pro_annual", purchaseToken: renewed },
    });
    expect(res.status).toBe(409);
    expect(await res.json()).toEqual({ error: "taken", hint: "a•••@example.com" });

    const unknown = play().on(`${ANDROID_PUBLISHER_API}/`, () => jsonResponse({ error: {} }, 404));
    const missing = await call("POST", "/pro/link", {
      env: fullEnv,
      session: other.session,
      deps: unknown.deps(),
      body: { platform: "android", productId: "frecu_pro_annual", purchaseToken: "desconocido" },
    });
    expect(missing.status).toBe(422);
  });
});

describe("GET /account renueva el Pro vencido", () => {
  async function seedExpired(accountId: string, updatedAgo: number): Promise<string> {
    const tx = newTransactionId();
    await env.DB.prepare(
      `INSERT INTO purchases (purchase_key, account_id, store, product_id, expires_at, lookup_id, updated_at)
       VALUES (?, ?, 'app_store', 'frecu_pro_monthly', ?, ?, ?)`,
    )
      .bind(tx, accountId, Date.now() - DAY, tx, Date.now() - updatedAgo)
      .run();
    return tx;
  }

  it("consulta la tienda y responde con el vencimiento nuevo", async () => {
    const { session, account } = await googleSignIn(newSub());
    const tx = await seedExpired(account.id, 2 * PRO_RECHECK_MS);
    const expires = Date.now() + 30 * DAY;
    const store = new FakeNet().on(APP_STORE_API, async () =>
      jsonResponse(await appleStatuses({ productId: "frecu_pro_annual", originalTransactionId: tx, expiresDate: expires })),
    );
    const res = await call("GET", "/account", { env: fullEnv, session, deps: store.deps() });
    expect(res.status).toBe(200);
    expect(((await res.json()) as { account: { pro: unknown } }).account.pro).toMatchObject({
      plan: "annual",
      active: true,
    });
    expect(store.calls).toHaveLength(1);
    const row = await env.DB.prepare("SELECT expires_at, product_id FROM purchases WHERE purchase_key = ?").bind(tx).first();
    expect(row).toEqual({ expires_at: expires, product_id: "frecu_pro_annual" });

    // Ya vigente: no vuelve a consultar.
    await call("GET", "/account", { env: fullEnv, session, deps: store.deps() });
    expect(store.calls).toHaveLength(1);
  });

  it("no consulta de nuevo antes de una hora ni sin clave de la tienda", async () => {
    const { session, account } = await googleSignIn(newSub());
    await seedExpired(account.id, 10 * 60 * 1000);
    const store = new FakeNet();
    const res = await call("GET", "/account", { env: fullEnv, session, deps: store.deps() });
    expect(((await res.json()) as { account: { pro: unknown } }).account.pro).toMatchObject({ active: false });
    expect(store.calls).toHaveLength(0);

    const other = await googleSignIn(newSub());
    await seedExpired(other.account.id, 2 * PRO_RECHECK_MS);
    const noKey = testEnv({ APPLE_IAP_PRIVATE_KEY: undefined });
    const res2 = await call("GET", "/account", { env: noKey, session: other.session, deps: store.deps() });
    expect(res2.status).toBe(200);
    expect(store.calls).toHaveLength(0);
  });
});

describe("POST /auth/apple/callback", () => {
  it("responde 307 al intent de la app con los mismos parámetros", async () => {
    const res = await call("POST", "/auth/apple/callback", {
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: "code=c%2F1&id_token=a.b.c&state=xyz&user=%7B%22name%22%3A1%7D",
    });
    expect(res.status).toBe(307);
    expect(res.headers.get("Location")).toBe(
      "intent://callback?code=c%2F1&id_token=a.b.c&state=xyz&user=%7B%22name%22%3A1%7D#Intent;package=app.frecu.movil;scheme=signinwithapple;end",
    );
    expect(res.headers.get("Cache-Control")).toBe("no-store");
  });

  it("pasa por el Worker (cabeceras de seguridad); 405 con GET y 400 sin formulario", async () => {
    const worker = exports.default as unknown as Fetcher;
    const res = await worker.fetch(`${BASE}/auth/apple/callback`, {
      method: "POST",
      redirect: "manual",
      headers: { "Content-Type": "application/x-www-form-urlencoded", "CF-Connecting-IP": newIp() },
      body: "code=abc",
    });
    expect(res.status).toBe(307);
    expect(res.headers.get("Location")).toContain("intent://callback?code=abc#Intent;");
    expect(res.headers.get("Strict-Transport-Security")).toContain("max-age=");

    const get = await worker.fetch(`${BASE}/auth/apple/callback`, { headers: { "CF-Connecting-IP": newIp() } });
    expect(get.status).toBe(405);
    const json = await call("POST", "/auth/apple/callback", { body: { code: "x" } });
    expect(json.status).toBe(400);
  });
});

describe("rutas en el Worker", () => {
  it("sin GOOGLE_CLIENT_IDS: 503 not_configured con no-store; rutas desconocidas 404", async () => {
    const worker = exports.default as unknown as Fetcher;
    const res = await worker.fetch(`${BASE}/auth/google`, {
      method: "POST",
      headers: { "CF-Connecting-IP": newIp() },
      body: JSON.stringify({ idToken: "x.y.z" }),
    });
    expect(res.status).toBe(503);
    expect(res.headers.get("Cache-Control")).toBe("no-store");
    expect(await res.json()).toEqual({ error: "not_configured" });
    expect((await worker.fetch(`${BASE}/auth/facebook`, { method: "POST" })).status).toBe(404);
    expect((await worker.fetch(`${BASE}/pro/otra`, { method: "POST" })).status).toBe(404);
  });

  it("métodos y rutas con nombre del prototipo (constructor, __proto__): 405 y 404, sin heredar", async () => {
    // workerd no deja construir un Request con esos métodos: se simula uno.
    for (const method of ["constructor", "__proto__", "toString", "hasOwnProperty"]) {
      const fake = { method, url: `${BASE}/account`, headers: new Headers() } as unknown as Request;
      const res = await accountsRoute(fake, testEnv(), ["account"]);
      expect(res?.status).toBe(405);
      expect(res?.headers.get("Allow")).toBe("GET, DELETE");
    }
    const request = new Request(`${BASE}/constructor`, { method: "POST" });
    for (const parts of [["constructor"], ["__proto__"], ["toString"]]) {
      expect(await accountsRoute(request, testEnv(), parts)).toBeUndefined();
    }
    expect(ownValue({ a: 1 }, "constructor")).toBeUndefined();
    expect(ownValue({ a: 1 }, "a")).toBe(1);
    const worker = exports.default as unknown as Fetcher;
    for (const path of ["/constructor", "/__proto__/x", "/toString/1/2"]) {
      expect((await worker.fetch(`${BASE}${path}`, { headers: { "CF-Connecting-IP": newIp() } })).status).toBe(404);
    }
  });

  it("429 rate_limited tras 20 peticiones por minuto desde la misma IP", async () => {
    const ip = newIp();
    let last: Response | undefined;
    for (let i = 0; i < 21; i++) {
      last = await call("GET", "/account", { env: fullEnv, headers: { "CF-Connecting-IP": ip } });
    }
    expect(last!.status).toBe(429);
    expect(await last!.json()).toEqual({ error: "rate_limited" });
  });
});

describe("maskEmail", () => {
  it("enmascara la parte local", () => {
    expect(maskEmail("jorge.p@gmail.com")).toBe("j•••@gmail.com");
    expect(maskEmail("x@icloud.com")).toBe("x•••@icloud.com");
    expect(maskEmail(null)).toBeNull();
    expect(maskEmail("sin-arroba")).toBeNull();
  });
});

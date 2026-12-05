/** Ayudas de las pruebas de cuentas: claves generadas, JWKS y red simulada. */
import { env } from "cloudflare:workers";
import { base64UrlEncode, decodeJwt, signEs256, signRs256 } from "../src/accounts/jwt";
import { type AccountDeps, accountsRoute } from "../src/accounts/routes";

export const BASE = "https://frecu.test";

let ipSeq = 0;
/** Una IP nueva por petición (el límite de /auth es por red/IP). */
export function newIp(): string {
  ipSeq += 1;
  return `198.51.${Math.floor(ipSeq / 250) % 250}.${(ipSeq % 250) + 1}`;
}

export interface TestKey {
  kid: string;
  pem: string;
  publicKey: CryptoKey;
  jwk: JsonWebKey & { kid: string };
}

export async function rsaKey(kid: string): Promise<TestKey> {
  const pair = (await crypto.subtle.generateKey(
    { name: "RSASSA-PKCS1-v1_5", modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: "SHA-256" },
    true,
    ["sign", "verify"],
  )) as CryptoKeyPair;
  return exportPair(kid, pair);
}

export async function ecKey(kid: string): Promise<TestKey> {
  const pair = (await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, [
    "sign",
    "verify",
  ])) as CryptoKeyPair;
  return exportPair(kid, pair);
}

async function exportPair(kid: string, pair: CryptoKeyPair): Promise<TestKey> {
  const der = new Uint8Array((await crypto.subtle.exportKey("pkcs8", pair.privateKey)) as ArrayBuffer);
  const b64 = base64UrlEncode(der).replace(/-/g, "+").replace(/_/g, "/");
  const pem = `-----BEGIN PRIVATE KEY-----\n${b64.match(/.{1,64}/g)!.join("\n")}\n-----END PRIVATE KEY-----`;
  const jwk = (await crypto.subtle.exportKey("jwk", pair.publicKey)) as JsonWebKey;
  return { kid, pem, publicKey: pair.publicKey, jwk: { ...jwk, kid } };
}

/** Un JWT RS256 firmado con [key] (tokens de Google y Apple). */
export function idToken(key: TestKey, claims: Record<string, unknown>): Promise<string> {
  return signRs256({ kid: key.kid }, claims, key.pem);
}

/** Un JWS ES256 (respuestas firmadas de la App Store). */
export function signedInfo(key: TestKey, claims: Record<string, unknown>): Promise<string> {
  return signEs256({ kid: key.kid }, claims, key.pem);
}

/** `true` si [jwt] está firmado por [key] con el algoritmo de su cabecera. */
export async function verifiesWith(jwt: string, key: TestKey): Promise<boolean> {
  const { header, signingInput, signature } = decodeJwt(jwt);
  const algo = header.alg === "ES256" ? { name: "ECDSA", hash: "SHA-256" } : "RSASSA-PKCS1-v1_5";
  return crypto.subtle.verify(algo, key.publicKey, signature, new TextEncoder().encode(signingInput));
}

export function nowS(): number {
  return Math.floor(Date.now() / 1000);
}

export interface RecordedCall {
  url: string;
  method: string;
  headers: Headers;
  body: string;
}

type FakeHandler = (call: RecordedCall) => Response | Promise<Response>;

/** Red simulada: el primer prefijo de URL que coincide responde; lo demás falla. */
export class FakeNet {
  readonly calls: RecordedCall[] = [];
  private readonly routes: Array<[string, FakeHandler]> = [];

  on(prefix: string, handler: FakeHandler): this {
    this.routes.unshift([prefix, handler]);
    return this;
  }

  readonly fetch = async (input: string, init: RequestInit = {}): Promise<Response> => {
    const call: RecordedCall = {
      url: input,
      method: init.method ?? "GET",
      headers: new Headers(init.headers),
      body: typeof init.body === "string" ? init.body : "",
    };
    this.calls.push(call);
    const route = this.routes.find(([prefix]) => input.startsWith(prefix));
    if (route === undefined) throw new Error(`Red no simulada: ${input}`);
    return route[1](call);
  };

  callsTo(prefix: string): RecordedCall[] {
    return this.calls.filter((c) => c.url.startsWith(prefix));
  }

  deps(now = () => Date.now()): AccountDeps {
    return { fetch: this.fetch, now };
  }
}

export function jsonResponse(body: unknown, status = 200): Response {
  return Response.json(body, { status });
}

/** El entorno de pruebas con [overrides] (variables y secretos de cuentas). */
export function testEnv(overrides: Record<string, unknown> = {}): Env {
  return { ...env, ...overrides } as unknown as Env;
}

export interface CallOptions {
  body?: unknown;
  session?: string;
  headers?: Record<string, string>;
  env?: Env;
  deps?: AccountDeps;
}

/** Llama a una ruta de cuentas directamente (sin pasar por la red real). */
export async function call(method: string, path: string, opts: CallOptions = {}): Promise<Response> {
  const headers: Record<string, string> = { "CF-Connecting-IP": newIp(), ...opts.headers };
  if (opts.session !== undefined) headers["X-Frecu-Session"] = opts.session;
  let body: string | undefined;
  if (opts.body !== undefined) {
    body = typeof opts.body === "string" ? opts.body : JSON.stringify(opts.body);
    headers["Content-Type"] ??= "application/json";
  }
  const request = new Request(`${BASE}${path}`, { method, headers, body });
  const parts = new URL(request.url).pathname.split("/").filter((p) => p.length > 0);
  const res = await accountsRoute(request, opts.env ?? testEnv(), parts, opts.deps ?? new FakeNet().deps());
  if (res === undefined) throw new Error(`Ruta inexistente: ${path}`);
  return res;
}

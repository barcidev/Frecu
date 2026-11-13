/**
 * Lógica pura del invitado web (sin DOM): lee el enlace de la frecu, arma el
 * enlace a la app, deriva la nota, recuerda el nombre y comprueba el soporte.
 *
 * El enlace es `/j/<id>#c=…&n=…&name=…` o el corto `/<alias>#<código>`, cuyo
 * nombre y nota da el Worker en `/a/<alias>`. El código va en el fragmento,
 * que el navegador nunca manda al servidor.
 */

import type { Lang, Strings } from "./i18n";

/** Id de sala: 32 hex (128 bits), como en el Worker. */
const ROOM_ID = /^[0-9a-f]{32}$/;
const ROOM_PATH = /^\/j\/([0-9a-f]{32})\/?$/;

/** Enlace corto: alias de 6 símbolos sin 0, O, 1, I ni L, como `normalizeAlias` del Worker. */
const ALIAS_PATH = /^\/([23456789ABCDEFGHJKMNPQRSTUVWXYZ]{6})\/?$/;

/** Invitación leída del enlace. */
export interface Invite {
  id: string;
  code: string;
  /** Semitono desde Do4 (0–23), como `RoomNote.semitone`. */
  note?: number;
  /** Nombre de la frecu. */
  roomName?: string;
  /** Alias si entró por el enlace corto: «Compartir enlace» comparte ese. */
  alias?: string;
}

/** Enlace corto aún sin resolver: el alias y el código del fragmento. */
export interface ShortInvite {
  alias: string;
  code: string;
}

export type ParsedInvite = Invite | { error: "missingCode" };

/** Lee el enlace largo `/j/<id>#c=…&n=…&name=…`. Sin id o sin código, `missingCode`. */
export function parseInvite(pathname: string, hash: string): ParsedInvite {
  const frag = new URLSearchParams(hash.startsWith("#") ? hash.slice(1) : hash);
  const id = ROOM_PATH.exec(pathname)?.[1];
  const code = frag.get("c") ?? "";
  if (!id || code.length === 0) return { error: "missingCode" };

  const invite: Invite = { id, code };
  const n = frag.get("n");
  if (n !== null && /^\d{1,2}$/.test(n)) withNote(invite, Number(n));
  withName(invite, frag.get("name"));
  return invite;
}

/**
 * Lee el enlace corto `/<alias>#<código>` (también `#c=<código>`, y el alias
 * en minúsculas) o, si no lo es, el largo con [parseInvite].
 */
export function parseLink(pathname: string, hash: string): ParsedInvite | ShortInvite {
  const alias = ALIAS_PATH.exec(pathname.toUpperCase())?.[1];
  if (!alias) return parseInvite(pathname, hash);
  const body = hash.startsWith("#") ? hash.slice(1) : hash;
  // El fragmento del alias es el código; `&relay=1` (pruebas de consumo) puede seguirlo.
  const lead = body.split("&", 1)[0] ?? "";
  const code = /^\d+$/.test(lead) ? lead : (new URLSearchParams(body).get("c") ?? "");
  return code.length === 0 ? { error: "missingCode" } : { alias, code };
}

/** Pone la nota si es un semitono válido (0–23). */
function withNote(invite: Invite, n: unknown): void {
  if (Number.isInteger(n) && (n as number) >= 0 && (n as number) < SEMITONES) invite.note = n as number;
}

/** Pone el nombre de la frecu si no está vacío. */
function withName(invite: Invite, name: unknown): void {
  const roomName = typeof name === "string" ? name.trim() : "";
  if (roomName) invite.roomName = roomName;
}

export type ResolvedAlias = Invite | { error: "offAir" };

/** El `fetch` del navegador, o uno falso en las pruebas. */
export type FetchLike = (url: string, init?: RequestInit) => Promise<Response>;

/**
 * Pide `/a/<alias>` (nunca con el código) y devuelve la invitación con el id
 * real de la sala, el nombre y la nota que da el Worker. Un 404, otra
 * respuesta o un error de red: `offAir` («Esta frecu no está al aire»).
 */
export async function resolveAlias(short: ShortInvite, fetch: FetchLike): Promise<ResolvedAlias> {
  try {
    const res = await fetch(`/a/${short.alias}`, { cache: "no-store" });
    if (!res.ok) return { error: "offAir" };
    const data = (await res.json()) as { room?: unknown; name?: unknown; n?: unknown } | null;
    if (typeof data?.room !== "string" || !ROOM_ID.test(data.room)) return { error: "offAir" };
    const invite: Invite = { id: data.room, code: short.code, alias: short.alias };
    withName(invite, data.name);
    withNote(invite, data.n);
    return invite;
  } catch {
    return { error: "offAir" };
  }
}

/** `frecu://join?x=<id>&c=…[&n=…][&name=…]`, como la página anterior. */
export function appLink(invite: Invite): string {
  const q = new URLSearchParams();
  q.set("x", invite.id);
  q.set("c", invite.code);
  if (invite.note !== undefined) q.set("n", String(invite.note));
  if (invite.roomName) q.set("name", invite.roomName);
  return `frecu://join?${q.toString()}`;
}

/* ---------- Nota de la frecu ---------- */

const SEMITONES = 24;
const NOTE_NAMES: Record<Lang, readonly string[]> = {
  es: ["Do", "Re♭", "Re", "Mi♭", "Mi", "Fa", "Fa♯", "Sol", "La♭", "La", "Si♭", "Si"],
  en: ["C", "D♭", "D", "E♭", "E", "F", "F♯", "G", "A♭", "A", "B♭", "B"],
};

export interface NoteInfo {
  name: string;
  oct: number;
  hz: number;
  /** Hora del círculo de quintas (0–23; 12 o más en la octava 5). */
  hour: number;
}

/** Nota del semitono dado (0–23 desde Do4), como `RoomNote`. */
export function noteFromSemitone(semitone: number, lang: Lang): NoteInfo {
  const pc = semitone % 12;
  const oct = 4 + Math.floor(semitone / 12);
  const hz = 440 * 2 ** ((60 + semitone - 69) / 12);
  const hour = ((pc * 7) % 12) + (oct === 5 ? 12 : 0);
  return { name: NOTE_NAMES[lang][pc], oct, hz, hour };
}

/* ---------- Nombre recordado ---------- */

export const NAME_KEY = "frecu-nombre";
/** Como `Preferences.displayNameMaxLength` en la app. */
export const NAME_MAX = 20;

export interface StorageLike {
  getItem(key: string): string | null;
  setItem(key: string, value: string): void;
}

/** El nombre guardado en este navegador, o `""`. Nunca lanza. */
export function loadName(storage: StorageLike | null): string {
  try {
    return (storage?.getItem(NAME_KEY) ?? "").trim().slice(0, NAME_MAX);
  } catch {
    return "";
  }
}

/** Guarda el nombre recortado. Si el navegador no deja, no pasa nada. */
export function saveName(storage: StorageLike | null, name: string): void {
  try {
    storage?.setItem(NAME_KEY, name.trim().slice(0, NAME_MAX));
  } catch {
    // Navegación privada o almacenamiento bloqueado: se pedirá otra vez.
  }
}

/* ---------- Soporte del navegador ---------- */

export interface VoiceSupport {
  mediaDevices?: unknown;
  RTCPeerConnection?: unknown;
}

/** Si el navegador puede usar el micrófono y WebRTC. */
export function supportsVoice(env: VoiceSupport): boolean {
  const md = env.mediaDevices as { getUserMedia?: unknown } | undefined | null;
  return (
    typeof md?.getUserMedia === "function" &&
    typeof env.RTCPeerConnection === "function"
  );
}

/* ---------- Escape para las plantillas ---------- */

const ESC: Record<string, string> = {
  "&": "&amp;",
  "<": "&lt;",
  ">": "&gt;",
  '"': "&quot;",
  "'": "&#39;",
};

/** Escapa texto para ponerlo en HTML o en un atributo entre comillas. */
export function esc(text: string): string {
  return text.replace(/[&<>"']/g, (c) => ESC[c]);
}

/* ---------- «Compartir enlace» ---------- */

/** Lo que comparte «Compartir enlace»: el texto con el enlace corto, o un enlace. */
export type ShareContent = { text: string } | { url: string };

/** La página actual: `location`. */
export interface PageLocation {
  href: string;
  origin: string;
  host: string;
}

/**
 * Si entró por el enlace corto, «Únete a mi frecu «<nombre>» en Frecu:
 * <host>/<alias>#<código>» como la app (solo el enlace si aún no hay nombre).
 * Si entró por el largo, la URL de la página, como siempre.
 */
export function shareContent(
  invite: Invite,
  roomName: string | undefined,
  t: Pick<Strings, "shareText">,
  page: PageLocation,
): ShareContent {
  if (!invite.alias) return { url: page.href };
  const path = `/${invite.alias}#${invite.code}`;
  const name = roomName?.trim();
  return name ? { text: t.shareText(name, `${page.host}${path}`) } : { url: `${page.origin}${path}` };
}

/** La hoja para compartir del sistema (`navigator.share`) y la copia al portapapeles. */
export interface ShareLinkDeps {
  share?: (data: { url?: string; text?: string }) => Promise<void>;
  copy(text: string): Promise<boolean>;
}

export type ShareLinkResult = "shared" | "cancelled" | "copied" | "failed";

/**
 * Comparte [content] (una URL, como la de la página con su `#c=…`, o el texto
 * del enlace corto) con la hoja del sistema. Si no la hay, o falla por algo
 * que no sea cancelarla (`AbortError`), lo copia al portapapeles.
 */
export async function shareLink(content: string | ShareContent, deps: ShareLinkDeps): Promise<ShareLinkResult> {
  const data = typeof content === "string" ? { url: content } : content;
  if (deps.share) {
    try {
      await deps.share(data);
      return "shared";
    } catch (e) {
      if ((e as { name?: unknown } | null)?.name === "AbortError") return "cancelled";
    }
  }
  try {
    return (await deps.copy("text" in data ? data.text : data.url)) ? "copied" : "failed";
  } catch {
    return "failed";
  }
}

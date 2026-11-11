/**
 * Lógica pura del invitado web (sin DOM): lee el enlace de la frecu, arma el
 * enlace a la app, deriva la nota, recuerda el nombre y comprueba el soporte.
 *
 * El enlace es `/j/<id>#c=…&n=…&name=…`. El código va en el fragmento, que el
 * navegador nunca manda al servidor.
 */

import type { Lang } from "./i18n";

/** Id de sala: 32 hex (128 bits), como en el Worker. */
const ROOM_PATH = /^\/j\/([0-9a-f]{32})\/?$/;

/** Invitación leída del enlace. */
export interface Invite {
  id: string;
  code: string;
  /** Semitono desde Do4 (0–23), como `RoomNote.semitone`. */
  note?: number;
  /** Nombre de la frecu. */
  roomName?: string;
}

export type ParsedInvite = Invite | { error: "missingCode" };

/** Lee la invitación de la ruta y del fragmento. Sin id o sin código, `missingCode`. */
export function parseInvite(pathname: string, hash: string): ParsedInvite {
  const id = ROOM_PATH.exec(pathname)?.[1];
  const frag = new URLSearchParams(hash.startsWith("#") ? hash.slice(1) : hash);
  const code = frag.get("c") ?? "";
  if (!id || code.length === 0) return { error: "missingCode" };

  const invite: Invite = { id, code };
  const n = frag.get("n");
  if (n !== null && /^\d{1,2}$/.test(n) && Number(n) < SEMITONES) {
    invite.note = Number(n);
  }
  const roomName = frag.get("name")?.trim();
  if (roomName) invite.roomName = roomName;
  return invite;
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

/** La hoja para compartir del sistema (`navigator.share`) y la copia al portapapeles. */
export interface ShareLinkDeps {
  share?: (data: { url: string }) => Promise<void>;
  copy(text: string): Promise<boolean>;
}

export type ShareLinkResult = "shared" | "cancelled" | "copied" | "failed";

/**
 * Comparte [url] (la de la página, con su `#c=…`) con la hoja del sistema.
 * Si no la hay, o falla por algo que no sea cancelarla (`AbortError`), la
 * copia al portapapeles.
 */
export async function shareLink(url: string, deps: ShareLinkDeps): Promise<ShareLinkResult> {
  if (deps.share) {
    try {
      await deps.share({ url });
      return "shared";
    } catch (e) {
      if ((e as { name?: unknown } | null)?.name === "AbortError") return "cancelled";
    }
  }
  try {
    return (await deps.copy(url)) ? "copied" : "failed";
  } catch {
    return "failed";
  }
}

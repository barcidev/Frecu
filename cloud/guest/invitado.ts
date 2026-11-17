/**
 * Página del invitado web: `/j/<id>#c=…&n=…&name=…` o el enlace corto
 * `/<alias>#<código>`, cuyo id, nombre y nota se piden a `/a/<alias>`.
 *
 * Se carga en `<head>` sin `defer`: pone el tema del sistema antes del primer
 * pintado y arma la página en `DOMContentLoaded`, cuando ya cargaron
 * `vendor/engine.js` y `vendor/components.js` (el motor del prototipo
 * Portadora, que deja `UI`, `I`, `st`, `hydrate` y `Theme` como globales).
 * Sigue el prototipo aprobado `docs/diseno/prototipo/invitado-web.js`.
 */

import { STRINGS, pickLang, type Lang, type Strings } from "./i18n";
import { AudioOut, Call, requestMic } from "./call";
import { diag, enableDiag } from "./diag";
import type { Phase } from "./session";
import { endedView, offAirView } from "./ui/closed";
import {
  NAME_MAX,
  appLink,
  esc,
  loadName,
  noteFromSemitone,
  parseLink,
  resolveAlias,
  saveName,
  supportsVoice,
  type Invite,
  type ParsedInvite,
  type StorageLike,
} from "./invite";

/* ---------- Globales del motor del prototipo (vendor/) ---------- */

interface BtnOptions {
  v?: "primary" | "secondary" | "ghost";
  icon?: string;
  cls?: string;
  attrs?: string;
}
interface SigOptions {
  size?: number;
  mode?: "idle" | "speak";
  level?: string;
  r?: number;
}
interface FieldOptions {
  count?: string;
  ph?: string;
  cls?: string;
  attrs?: string;
}
declare const UI: {
  btn(label: string, o?: BtnOptions): string;
  sig(name: string, o?: SigOptions): string;
  field(label: string, value: string, o?: FieldOptions): string;
  tag(text: string, kind?: string): string;
  note(n: { name: string; oct: number }, cls?: string): string;
  banner(kind: string, icon: string, html: string, o?: { close?: boolean }): string;
};
declare const ICONS: Record<string, string>;
declare const I: (name: string, cls?: string) => string;
declare const st: (state: object) => string;
declare function hydrate(root: ParentNode): void;
declare function installSprings(): void;
declare const Theme: { refresh(): void };

/* ---------- Tema del sistema, antes del primer pintado ---------- */

const lightScheme = matchMedia("(prefers-color-scheme: light)");
function applyTheme(): void {
  document.documentElement.dataset.theme = lightScheme.matches ? "light" : "dark";
}
applyTheme();
lightScheme.addEventListener("change", () => {
  applyTheme();
  Theme.refresh();
});

/* ---------- Arranque ---------- */

function storage(): StorageLike | null {
  try {
    return window.localStorage;
  } catch {
    return null;
  }
}

/**
 * Diagnóstico para pruebas reales: solo con `?diag=1` (o la marca
 * `frecu.diag` guardada). Registra errores, red y visibilidad; se lee con
 * `frecuDiag.dump()`.
 */
function bootDiag(): void {
  if (!enableDiag(location.search, storage(), window)) return;
  addEventListener("error", (e) => diag.event("error", { message: e.message, at: `${e.lineno}:${e.colno}` }));
  addEventListener("unhandledrejection", (e) => diag.event("rejection", { reason: String(e.reason) }));
  addEventListener("online", () => diag.event("online"));
  addEventListener("offline", () => diag.event("offline"));
  document.addEventListener("visibilitychange", () => diag.event("visibility", { state: document.visibilityState }));
  addEventListener("pagehide", (e) => diag.event("pagehide", { persisted: e.persisted }));
  const conn = (navigator as { connection?: EventTarget & { type?: string; effectiveType?: string } }).connection;
  conn?.addEventListener?.("change", () => diag.event("net", { type: conn.type, eff: conn.effectiveType }));
}

function boot(): void {
  bootDiag();
  const lang = pickLang(navigator.languages?.length ? navigator.languages : [navigator.language]);
  const t = STRINGS[lang];
  document.documentElement.lang = lang;
  document.title = t.pageTitle;
  // El prototipo agrega este ícono en invitado-web.js; components.js no lo trae.
  ICONS.copy ??=
    '<rect x="8.5" y="8.5" width="11" height="11" rx="2.5"/><path d="M15.5 8.5V6.5a2 2 0 0 0-2-2h-7a2 2 0 0 0-2 2v7a2 2 0 0 0 2 2h2"/>';
  ICONS.download ??= '<path d="M12 4v11M7.5 10.5L12 15l4.5-4.5M5 19.5h14"/>';
  installSprings();
  Theme.refresh();

  page = { t, lang };
  showInvite();
  // Mientras está en la frecu, cambiar el fragmento no la saca de ella.
  addEventListener("hashchange", () => {
    if (!active) showInvite();
  });
  // Al cerrar la pestaña sale a propósito: el anfitrión lo saca al instante.
  addEventListener("pagehide", () => active?.leave());
}

let page: { t: Strings; lang: Lang };

/** Cuenta las navegaciones: una respuesta de `/a/<alias>` atrasada no pinta encima. */
let shown = 0;

/**
 * La invitación del enlace actual, con el aviso [error] si no pudo entrar.
 * Con el enlace corto, primero resuelve el alias: si no está al aire, lo dice.
 */
function showInvite(error?: Notice): void {
  const seq = ++shown;
  const parsed = parseLink(location.pathname, location.hash);
  if ("error" in parsed || "id" in parsed) {
    render(parsed, page.t, page.lang, error);
    return;
  }
  void resolveAlias(parsed, (url, init) => fetch(url, init)).then((resolved) => {
    if (seq !== shown || active) return;
    if ("error" in resolved) showAliasOffAir();
    else render(resolved, page.t, page.lang, error);
  });
}

/** El alias no tiene frecu: «Esta frecu no está al aire»; «Intentar de nuevo» lo resuelve otra vez. */
function showAliasOffAir(): void {
  const app = document.getElementById("app");
  if (!app) return;
  app.innerHTML = offAirView(page.t, page.lang);
  hydrate(app);
  window.scrollTo(0, 0);
  app.querySelector('[data-gw="retry"]')?.addEventListener("click", () => showInvite());
}

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", boot);
} else {
  boot();
}

/* ---------- Pantallas ---------- */

/** Avisos del anfitrión al no poder entrar (`rejected`). */
type Notice = "code" | "full" | "version";
type Screen = "invite" | "missingCode" | "browser" | Notice;

function render(parsed: ParsedInvite, t: Strings, lang: Lang, error?: Notice): void {
  const app = document.getElementById("app");
  if (!app) return;
  const invite = "error" in parsed ? null : parsed;
  const screen: Screen = !invite
    ? "missingCode"
    : !supportsVoice({
          mediaDevices: navigator.mediaDevices,
          RTCPeerConnection: window.RTCPeerConnection,
        })
      ? "browser"
      : (error ?? "invite");
  const name = loadName(storage());

  app.innerHTML = invitationView(invite, screen, name, t, lang);
  hydrate(app);
  window.scrollTo(0, 0);
  if (screen === "invite" && invite) bindInvite(app, invite, t);
  if (screen === "browser") bindCopy(app, t);
  if (invite) bindNotice(app, invite, name);
}

/** «Intentar de nuevo» entra otra vez con el nombre guardado; «Recargar la página» recarga. */
function bindNotice(root: HTMLElement, invite: Invite, name: string): void {
  root.querySelector('[data-gw="retry"]')?.addEventListener("click", () => {
    if (name) onEnter(invite, name);
    else showInvite();
  });
  root.querySelector('[data-gw="reload"]')?.addEventListener("click", () => location.reload());
}

/** La invitación del prototipo (`invite()` de invitado-web.js), con su aviso si hace falta. */
function invitationView(
  invite: Invite | null,
  screen: Screen,
  name: string,
  t: Strings,
  lang: Lang,
): string {
  const hero = invite?.note !== undefined ? heroView(invite.note, t, lang) : "";
  const title = esc(invite?.roomName ?? t.aFrecu);
  const { body, dock } = screenParts(invite, screen, name, t);
  return `<section class="view v-wjoin" data-screen="wjoin">
    <div class="appbar" style="padding-left:20px"><span class="wordmark"><canvas data-c="brand" aria-hidden="true"></canvas>frecu</span>${UI.tag(`${I("globe", "s12")}${t.internet}`, "s")}</div>
    ${hero}
    <div class="pad wj-copy"><span class="kicker t-label"><i></i>${t.invitedTo}</span><h1 class="h-screen">${title}</h1></div>
    <div class="pad wj-body">${body}</div>
    <div class="dock">${dock}<p class="t-label-s c3 wj-foot">${screen === "invite" ? t.footer : t.footerError}</p></div></section>`;
}

/** La nota de la frecu sobre el círculo de quintas, con sus Hz. */
function heroView(semitone: number, t: Strings, lang: Lang): string {
  const note = noteFromSemitone(semitone, lang);
  const hz = note.hz.toFixed(1).replace(".", lang === "es" ? "," : ".");
  return `<div class="ch-hero fifths"><canvas data-c="fifths" data-st="${st({ hour: note.hour, minute: 0 })}" aria-hidden="true"></canvas>
      <div class="chv"><span class="t-label-s c3">${t.soundsIn}</span>${UI.note(note, "big")}<span class="t-label-s c2">${hz} Hz</span></div></div>`;
}

/** Cuerpo y dock de cada pantalla: el campo y «Entrar», o el aviso. */
function screenParts(
  invite: Invite | null,
  screen: Screen,
  name: string,
  t: Strings,
): { body: string; dock: string } {
  if (screen === "code" || screen === "full" || screen === "version") {
    return invite ? noticeParts(invite, screen, t) : { body: "", dock: "" };
  }
  if (screen === "missingCode" || !invite) {
    return {
      body: UI.banner("alert", "lock", `<b>${t.missingCode}</b> ${t.missingCodeBody}`, { close: false }),
      dock: "",
    };
  }
  if (screen === "browser") {
    return {
      body: UI.banner("warn", "micOff", `<b>${t.browserTitle}</b> ${t.browserBody}`, { close: false }),
      dock: UI.btn(t.copyLink, { icon: "copy", attrs: 'type="button" data-gw="copy"' }),
    };
  }
  return { body: nameField(name, t), dock: inviteDock(invite, name, t) };
}

/** Avisos de rechazo del prototipo (`invite({ error })`). */
function noticeParts(invite: Invite, notice: Notice, t: Strings): { body: string; dock: string } {
  if (notice === "code") {
    return {
      body: UI.banner("alert", "lock", `<b>${t.codeTitle}</b> ${t.codeBody}`, { close: false }),
      dock: `<a class="btn btn-secondary" data-gw="app" href="${esc(appLink(invite))}">${I("arrow")}<span class="lbl">${t.openAppFrecu}</span></a>`,
    };
  }
  if (notice === "full") {
    return {
      body: UI.banner("warn", "users", `<b>${t.fullTitle}</b> ${t.fullBody}`, { close: false }),
      dock: UI.btn(t.retry, { icon: "regen", attrs: 'type="button" data-gw="retry"' }),
    };
  }
  return {
    body: UI.banner("warn", "regen", `<b>${t.versionTitle}</b> ${t.versionBody}`, { close: false }),
    dock: UI.btn(t.reload, { icon: "regen", attrs: 'type="button" data-gw="reload"' }),
  };
}

/** «Tu nombre» con la firma de señal y el contador. */
function nameField(name: string, t: Strings): string {
  const shown = esc(name);
  return `<div class="wj-name">${UI.sig(shown || "·", { size: 52, mode: name ? "speak" : "idle", level: "soft", r: 0.4 })}
      ${UI.field(t.nameLabel, shown, {
        count: `${name.length}/${NAME_MAX}`,
        ph: t.namePlaceholder,
        attrs: `maxlength="${NAME_MAX}" data-gw="name" autocomplete="nickname" autocapitalize="words" spellcheck="false" enterkeyhint="go"`,
      })}</div>
      <span class="field-h wj-help">${t.nameHelp}</span>`;
}

/** «Entrar a la frecu» (apagado sin nombre) y «¿Tienes Frecu? Abrir en la app». */
function inviteDock(invite: Invite, name: string, t: Strings): string {
  const off = name.length === 0;
  return `${UI.btn(t.enter, {
    icon: "antenna",
    cls: off ? "dis" : "",
    attrs: `type="button" data-gw="enter" ${off ? "disabled" : ""}`,
  })}
      <a class="btn btn-ghost" data-gw="app" href="${esc(appLink(invite))}"><span class="lbl">${t.openApp}</span></a>`;
}

/* ---------- Invitación: nombre y «Entrar» ---------- */

function bindInvite(root: HTMLElement, invite: Invite, t: Strings): void {
  const input = root.querySelector<HTMLInputElement>('[data-gw="name"]');
  const enter = root.querySelector<HTMLButtonElement>('[data-gw="enter"]');
  const sig = root.querySelector<HTMLCanvasElement>(".wj-name canvas.sig");
  const count = root.querySelector<HTMLElement>(".wj-name .field-count");
  if (!input || !enter) return;
  input.setAttribute("aria-label", t.nameLabel);

  const sync = () => {
    const name = input.value.trim();
    if (sig) {
      sig.dataset.name = name || "·";
      sig.dataset.mode = name ? "speak" : "idle";
    }
    if (count) count.textContent = `${input.value.length}/${NAME_MAX}`;
    enter.disabled = name.length === 0;
    enter.classList.toggle("dis", enter.disabled);
  };
  const go = () => {
    const name = input.value.trim();
    if (name) onEnter(invite, name);
  };

  input.addEventListener("input", sync);
  input.addEventListener("keydown", (e) => {
    if (e.key === "Enter") {
      e.preventDefault();
      go();
    }
  });
  enter.addEventListener("click", go);
}

/** «Entrar a la frecu»: recuerda el nombre y entra. */
function onEnter(invite: Invite, name: string): void {
  saveName(storage(), name);
  void enterRoom(invite, name);
}

/**
 * Entra a la frecu: desbloquea el audio en el gesto, pide el micrófono
 * (si lo niega, entra a escuchar), pinta «Conectando» y arranca la llamada.
 */
async function enterRoom(invite: Invite, name: string): Promise<void> {
  const app = document.getElementById("app");
  if (active || entering || !app) return;
  entering = true;
  const audio = AudioOut.shared();
  audio.unlock();
  const stream = await requestMic();
  entering = false;
  active = new Call(app, invite, name, stream, audio, {
    t: page.t,
    lang: page.lang,
    onEnd: (phase, note) => {
      active = null;
      showEnd(app, phase, invite, name, note);
    },
    copy: copyText,
  });
  active.start();
}

/** Mientras el navegador pregunta por el micrófono, otro toque no entra dos veces. */
let entering = false;

/** La llamada en curso, si hay una. */
let active: Call | null = null;

/** A dónde llega al terminar: el fin, «fuera del aire» o la invitación (con su aviso si lo rechazaron). */
function showEnd(app: HTMLElement, phase: Phase, invite: Invite, name: string, note?: number): void {
  if (phase.kind === "closed") showEnded(app, phase, note);
  else if (phase.kind === "offAir") showOffAir(app, invite, name, note);
  else if (phase.kind === "rejected") rejected(phase.reason, app, invite, name, note);
  else showInvite();
}

const NOTICES: Record<string, Notice> = {
  invalidAccessCode: "code",
  roomFull: "full",
  versionMismatch: "version",
};

/** Los rechazos conocidos vuelven a la invitación con su aviso; otro (`stale_term`), fuera del aire. */
function rejected(reason: string, app: HTMLElement, invite: Invite, name: string, note?: number): void {
  const notice = NOTICES[reason];
  if (notice) showInvite(notice);
  else showOffAir(app, invite, name, note);
}

function showOffAir(app: HTMLElement, invite: Invite, name: string, note?: number): void {
  app.innerHTML = offAirView(page.t, page.lang, note);
  hydrate(app);
  window.scrollTo(0, 0);
  app.querySelector('[data-gw="retry"]')?.addEventListener("click", () => onEnter(invite, name));
}

function showEnded(app: HTMLElement, ended: { durationMs: number; people: number }, note?: number): void {
  app.innerHTML = endedView(page.t, page.lang, ended, note);
  hydrate(app);
  window.scrollTo(0, 0);
  app.querySelector('[data-gw="download"]')?.addEventListener("click", () => location.assign(DOWNLOAD_URL));
  app.querySelector('[data-gw="close"]')?.addEventListener("click", () => showInvite());
}

/** A dónde lleva «Descargar Frecu» mientras no haya enlaces a las tiendas. */
const DOWNLOAD_URL = "https://frecu.app/";

/* ---------- Navegador sin soporte: «Copiar enlace» ---------- */

function bindCopy(root: HTMLElement, t: Strings): void {
  const btn = root.querySelector<HTMLButtonElement>('[data-gw="copy"]');
  const label = btn?.querySelector<HTMLElement>(".lbl");
  if (!btn || !label) return;
  let timer = 0;
  btn.addEventListener("click", async () => {
    const url = location.href;
    if (await copyText(url)) {
      label.textContent = t.copied;
      clearTimeout(timer);
      timer = window.setTimeout(() => {
        label.textContent = t.copyLink;
      }, 2400);
    } else {
      showLink(root, url);
    }
  });
}

async function copyText(text: string): Promise<boolean> {
  try {
    if (navigator.clipboard?.writeText) {
      await navigator.clipboard.writeText(text);
      return true;
    }
  } catch {
    // Sin permiso o sin contexto seguro: se intenta a la antigua.
  }
  const ta = document.createElement("textarea");
  ta.value = text;
  ta.setAttribute("readonly", "");
  ta.style.position = "fixed";
  ta.style.opacity = "0";
  document.body.appendChild(ta);
  ta.select();
  let ok = false;
  try {
    ok = document.execCommand("copy");
  } catch {
    ok = false;
  }
  ta.remove();
  return ok;
}

/** Si no se pudo copiar, deja el enlace a la vista y seleccionado para copiarlo a mano. */
function showLink(root: HTMLElement, url: string): void {
  const body = root.querySelector(".wj-body");
  if (!body) return;
  let field = body.querySelector<HTMLInputElement>('[data-gw="link"]');
  if (!field) {
    body.insertAdjacentHTML(
      "beforeend",
      `<label class="field wj-link"><span class="field-box"><input readonly data-gw="link" value="${esc(url)}"></span></label>`,
    );
    field = body.querySelector<HTMLInputElement>('[data-gw="link"]');
  }
  field?.focus();
  field?.select();
}

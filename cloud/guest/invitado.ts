/**
 * Página del invitado web: `/j/<id>#c=…&n=…&name=…`.
 *
 * Se carga en `<head>` sin `defer`: pone el tema del sistema antes del primer
 * pintado y arma la página en `DOMContentLoaded`, cuando ya cargaron
 * `vendor/engine.js` y `vendor/components.js` (el motor del prototipo
 * Portadora, que deja `UI`, `I`, `st`, `hydrate` y `Theme` como globales).
 * Sigue el prototipo aprobado `docs/diseno/prototipo/invitado-web.js`.
 */

import { STRINGS, pickLang, type Lang, type Strings } from "./i18n";
import {
  NAME_MAX,
  appLink,
  esc,
  loadName,
  noteFromSemitone,
  parseInvite,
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

function boot(): void {
  const lang = pickLang(navigator.languages?.length ? navigator.languages : [navigator.language]);
  const t = STRINGS[lang];
  document.documentElement.lang = lang;
  document.title = t.pageTitle;
  // El prototipo agrega este ícono en invitado-web.js; components.js no lo trae.
  ICONS.copy ??=
    '<rect x="8.5" y="8.5" width="11" height="11" rx="2.5"/><path d="M15.5 8.5V6.5a2 2 0 0 0-2-2h-7a2 2 0 0 0-2 2v7a2 2 0 0 0 2 2h2"/>';
  installSprings();
  Theme.refresh();

  const show = () => render(parseInvite(location.pathname, location.hash), t, lang);
  show();
  addEventListener("hashchange", show);
}

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", boot);
} else {
  boot();
}

/* ---------- Pantallas ---------- */

type Screen = "invite" | "missingCode" | "browser";

function render(parsed: ParsedInvite, t: Strings, lang: Lang): void {
  const app = document.getElementById("app");
  if (!app) return;
  const invite = "error" in parsed ? null : parsed;
  const screen: Screen = !invite
    ? "missingCode"
    : supportsVoice({
          mediaDevices: navigator.mediaDevices,
          RTCPeerConnection: window.RTCPeerConnection,
        })
      ? "invite"
      : "browser";
  const name = loadName(storage());

  app.innerHTML = invitationView(invite, screen, name, t, lang);
  hydrate(app);
  if (screen === "invite" && invite) bindInvite(app, invite, t);
  if (screen === "browser") bindCopy(app, t);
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
  enterRoom(invite, name);
}

/**
 * Punto de enganche de la sesión: C3 lo reemplaza para pedir el micrófono,
 * abrir `wss://…/rooms/<id>/guest`, mandar `join` con `client: "web"`, pedir
 * TURN y entrar en la malla. En C1 todavía no conecta.
 */
function enterRoom(_invite: Invite, _name: string): void {}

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

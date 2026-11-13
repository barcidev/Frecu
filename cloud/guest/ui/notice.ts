/**
 * Avisos sobre los controles de la sala (`.echo` de `webRoom()` en
 * `docs/diseno/prototipo/invitado-web.js`): «Primera vez» y «Volviste a la
 * pestaña». Se cierran con su ×, que atiende `components.js` (`data-dismiss`).
 */

import type { Strings } from "../i18n";

declare const UI: {
  banner(kind: string, icon: string, html: string, o?: { close?: boolean }): string;
};
declare const ICONS: Record<string, string>;

/** Hasta que haya enlaces a las tiendas (P259), como «Descargar Frecu». */
const APP_URL = "https://frecu.app/";

// El prototipo agrega este ícono en invitado-web.js; components.js no lo trae.
const SUN =
  '<circle cx="12" cy="12" r="4"/><path d="M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4"/>';

export type Notice =
  /** La primera vez: deja la pestaña abierta ([wakeLock]: la pantalla no se apaga). */
  | { kind: "tabTip"; wakeLock: boolean }
  /** Volvió a la pestaña y algo se había caído. */
  | { kind: "away" };

/** Pone [notice] sobre los controles de la sala de [root], en lugar del que hubiera. */
export function showNotice(root: HTMLElement, notice: Notice, t: Strings): void {
  const room = root.querySelector(".v-room");
  const ctrls = room?.querySelector(".ctrls");
  if (!room || !ctrls) return;
  room.querySelector('[data-gw="notice"]')?.remove();
  ICONS.sun ??= SUN;
  const banner =
    notice.kind === "tabTip"
      ? UI.banner("info", "sun", `<b>${t.tabTipTitle}</b>${notice.wakeLock ? ` ${t.tabTipBody}` : ""}`)
      : UI.banner(
          "warn",
          "micOff",
          `<b>${t.awayTitle}</b> ${t.awayBody}<br><a class="act" href="${APP_URL}" target="_blank" rel="noopener">${t.awayApp}</a>`,
        );
  const html = banner.replace("<button class=\"x\" data-dismiss>", `<button type="button" class="x" data-dismiss aria-label="${t.dismiss}">`);
  ctrls.insertAdjacentHTML("beforebegin", `<div class="echo" data-gw="notice" role="status">${html}</div>`);
}

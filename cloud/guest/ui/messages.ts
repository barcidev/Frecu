/**
 * Mensajes rápidos en la sala del navegador: la alarma de SOS
 * (`sosOverlay()`, `SosAlertView` de la app, sin distancia) y el contenido
 * de la isla (`ISLE_V1.msg` y `ISLE_V1.sent`). La hoja está en `sheets.ts`.
 */

import type { Strings } from "../i18n";
import { esc } from "../invite";
import type { IslandEvent, SosAlert } from "../messages";

/* ---------- Globales del motor del prototipo (vendor/) ---------- */

declare const UI: {
  btn(label: string, o?: { v?: string; icon?: string; cls?: string; attrs?: string }): string;
  sig(name: string, o?: { size?: number; color?: string; mode?: string; level?: string }): string;
};
declare const I: (name: string, cls?: string) => string;
declare function hydrate(root: ParentNode): void;


/** Alarma de SOS de [alert], siempre oscura: «Voy en camino» y «Entendido». */
export function sosOverlay(t: Strings, alert: SosAlert): string {
  const name = esc(alert.name);
  return `<div class="sos-ov gw-sos" data-theme="dark" role="alertdialog" aria-modal="true" aria-labelledby="gw-sos-t"><div class="sos-in">
    <span class="sos-ring">${I("sos", "s34")}</span>
    <span class="t-label sos-k">${t.sosKicker}</span>
    <h2 id="gw-sos-t">${t.sosTitle(name)}</h2>
    <p>${t.sosBody}</p>
    <div class="sos-acts">${UI.btn(t.sosOnMyWay, { icon: "check", attrs: 'type="button" data-gw="sos-go"' })}${UI.btn(t.sosDismiss, { v: "secondary", attrs: 'type="button" data-gw="sos-ok"' })}</div>
  </div></div>`;
}

/** Contenido de la isla para un mensaje recibido o enviado; [colorOf] da el color de la malla. */
export function islandEvent(t: Strings, event: IslandEvent, colorOf: (peerId: string) => string): string {
  const text = t.quick[event.message];
  if (event.kind === "sent") {
    return `<span style="color:var(--signal-fg);display:flex">${I("check", "s16")}</span><span class="t-label">${t.sent(text)}</span>`;
  }
  const ck = colorOf(event.peerId);
  const name = esc(event.name);
  return `${UI.sig(name, { size: 24, color: ck })}<span class="t-label">${t.received(`<span style="color:var(--${ck})">${name}</span>`, text)}</span>`;
}

/** La alarma en su caja de la sala: muestra el SOS más antiguo y pasa la respuesta. */
export class SosLayer {
  private key = "";
  private current: SosAlert | null = null;

  constructor(
    private readonly box: HTMLElement | null,
    private readonly t: Strings,
    answer: (peerId: string, onMyWay: boolean) => void,
  ) {
    box?.addEventListener("click", (e) => {
      const b = (e.target as Element).closest<HTMLElement>('[data-gw="sos-go"], [data-gw="sos-ok"]');
      if (b && this.current) answer(this.current.peerId, b.dataset.gw === "sos-go");
    });
  }

  render(sos: SosAlert | null): void {
    this.current = sos;
    const key = sos ? `${sos.peerId}|${sos.name}` : "";
    if (!this.box || key === this.key) return;
    this.key = key;
    this.box.innerHTML = sos ? sosOverlay(this.t, sos) : "";
    hydrate(this.box);
    this.box.querySelector<HTMLElement>('[data-gw="sos-go"]')?.focus();
  }
}

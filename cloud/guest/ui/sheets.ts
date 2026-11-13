/**
 * Hojas de la sala del navegador: salir (`SH.leave` del prototipo) y
 * «Mensajes rápidos» (`SH.quick` de `screens.js`, sin el botón de SOS ni
 * «Compartir mi ubicación»). Una a la vez, fijas a la pantalla.
 */

import type { Strings } from "../i18n";
import { PRESETS } from "../messages";
import type { QuickKind } from "../protocol";

/* ---------- Globales del motor del prototipo (vendor/) ---------- */

declare const UI: {
  btn(label: string, o?: { v?: string; icon?: string; cls?: string; attrs?: string }): string;
  ibtn(icon: string, o?: { cls?: string; attrs?: string; label?: string }): string;
};
declare const I: (name: string, cls?: string) => string;
declare function hydrate(root: ParentNode): void;

export interface SheetHandlers {
  /** Al abrir una hoja se suelta el botón de hablar. */
  release(): void;
  leave(): void;
  sendQuick(kind: QuickKind): void;
}

export class RoomSheets {
  /** Hay una hoja abierta (la barra espaciadora no habla). */
  open = false;

  constructor(
    private readonly root: HTMLElement,
    private readonly t: Strings,
    private readonly handlers: SheetHandlers,
  ) {}

  /** «¿Salir de la frecu?» con «Salir de la frecu» y «Cancelar». */
  leave(): void {
    const t = this.t;
    const sheet = this.show(
      `<div class="scrim gw-scrim" data-gw="cancel"></div><div class="sheet gw-sheet" role="dialog" aria-modal="true" aria-labelledby="gw-leave-t"><span class="grab"></span>
      <div class="gw-leave"><span class="pic">${I("exit", "s28")}</span>
        <h3 id="gw-leave-t">${t.leaveTitle}</h3><p class="p-screen">${t.leaveBody}</p></div>
      ${UI.btn(t.leaveConfirm, { v: "danger-solid", icon: "exit", attrs: 'type="button" data-gw="confirm"' })}
      ${UI.btn(t.cancel, { v: "secondary", attrs: 'type="button" data-gw="cancel"' })}</div>`,
    );
    sheet?.querySelector('[data-gw="confirm"]')?.addEventListener("click", () => this.handlers.leave());
    sheet?.querySelector<HTMLElement>('[data-gw="confirm"]')?.focus();
  }

  /** «Mensajes rápidos»: elegir uno lo envía y cierra la hoja. */
  quick(): void {
    const sheet = this.show(quickSheet(this.t));
    sheet?.querySelectorAll<HTMLElement>("[data-quick]").forEach((b) =>
      b.addEventListener("click", () => {
        this.close();
        this.handlers.sendQuick(b.dataset.quick as QuickKind);
      }),
    );
    sheet?.querySelector<HTMLElement>("[data-quick]")?.focus();
  }

  close(): void {
    this.open = false;
    this.root.querySelectorAll(".gw-sheet, .gw-scrim").forEach((n) => n.remove());
  }

  /** Abre la hoja [html] (con su velo) y engancha sus «Cancelar»; devuelve la hoja. */
  private show(html: string): HTMLElement | null {
    if (this.open) return null;
    this.open = true;
    this.handlers.release();
    this.root.insertAdjacentHTML("beforeend", html);
    const sheet = this.root.querySelector<HTMLElement>(".gw-sheet");
    if (sheet) hydrate(sheet);
    this.root.querySelectorAll('[data-gw="cancel"]').forEach((n) => n.addEventListener("click", () => this.close()));
    return sheet;
  }
}

/** Ícono de cada mensaje, como `QUICK` del prototipo. */
const ICONS: Record<QuickKind, string> = {
  behind: "back",
  stop: "flag",
  fuel: "fuel",
  ok: "check",
  onMyWay: "check",
  sos: "sos",
};

/** Hoja «Mensajes rápidos»: cada botón lleva `data-quick` con su `kind`. */
export function quickSheet(t: Strings): string {
  const buttons = PRESETS.map(
    (kind) => `<button type="button" class="qbtn" data-quick="${kind}">${I(ICONS[kind], "s20")}<span>${t.quick[kind]}</span></button>`,
  ).join("");
  return `<div class="scrim gw-scrim" data-gw="cancel"></div><div class="sheet gw-sheet" role="dialog" aria-modal="true" aria-labelledby="gw-quick-t"><span class="grab"></span>
    <div class="sh-h"><div><span class="t-label-s c3">${t.quickKicker}</span><h3 id="gw-quick-t" style="margin-top:8px">${t.quickTitle}</h3><p>${t.quickBody}</p></div>${UI.ibtn("close", { cls: "s40", attrs: 'type="button" data-gw="cancel"', label: t.close })}</div>
    <div class="qgrid">${buttons}</div></div>`;
}

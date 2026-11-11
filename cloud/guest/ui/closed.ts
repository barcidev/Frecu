/**
 * «Esta frecu no está al aire» y «Fin de la transmisión»: `offAir()` de
 * `docs/diseno/prototipo/invitado-web.js`, con la línea plana del motor.
 */

import type { Lang, Strings } from "../i18n";
import { noteFromSemitone } from "../invite";
import { formatDuration } from "../session";

declare const UI: {
  btn(label: string, o?: { v?: string; icon?: string; attrs?: string }): string;
  note(n: { name: string; oct: number }, cls?: string): string;
};

export interface Ended {
  durationMs: number;
  people: number;
}

/** «Esta frecu no está al aire», con «Intentar de nuevo» (`data-gw="retry"`). */
export function offAirView(t: Strings, lang: Lang, note?: number): string {
  return closedView(t, lang, note, {
    title: t.offAirTitle,
    body: t.offAirBody,
    stats: "",
    dock: UI.btn(t.retry, { icon: "regen", attrs: 'type="button" data-gw="retry"' }),
  });
}

/**
 * «Fin de la transmisión» con la duración, las personas y la nota, y
 * «Descargar Frecu» (`data-gw="download"`) y «Cerrar» (`data-gw="close"`).
 */
export function endedView(t: Strings, lang: Lang, ended: Ended, note?: number): string {
  const n = note === undefined ? null : noteFromSemitone(note, lang);
  const stats = `<div class="pad gw-stats"><div class="stats">
      <div><span class="t-label-s c3">${t.duration}</span><b class="t-dot">${formatDuration(ended.durationMs)}</b></div>
      <div><span class="t-label-s c3">${t.people}</span><b class="t-dot">${String(ended.people).padStart(2, "0")}</b></div>
      <div><span class="t-label-s c3">${t.note}</span>${n ? UI.note(n) : '<b class="t-dot">—</b>'}</div></div></div>`;
  const dock = `${UI.btn(t.download, { icon: "download", attrs: 'type="button" data-gw="download"' })}
      <button type="button" class="btn btn-ghost" data-gw="close"><span class="lbl">${t.close}</span></button>`;
  return closedView(t, lang, note, { title: t.endedTitle, body: t.endedBody, stats, dock });
}

function closedView(
  t: Strings,
  lang: Lang,
  note: number | undefined,
  parts: { title: string; body: string; stats: string; dock: string },
): string {
  const n = note === undefined ? null : noteFromSemitone(note, lang);
  const kicker = n ? t.noteOffAir(`${n.name}${n.oct}`) : t.offAirKicker;
  return `<section class="view v-closed" data-screen="closed">
    <div class="flat"><canvas data-c="flat" aria-hidden="true"></canvas></div>
    <div class="pad gw-closed"><span class="t-label c3">${kicker}</span>
      <h1 class="h-screen">${parts.title}</h1>
      <p class="p-screen">${parts.body}</p></div>
    ${parts.stats}
    <div class="dock">${parts.dock}</div></section>`;
}

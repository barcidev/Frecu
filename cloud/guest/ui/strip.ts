/**
 * El audio compartido en la sala del navegador: la franja `stripTheirs` de
 * `docs/diseno/prototipo/compartir-audio.js` (firma, «Audio de Nombre»,
 * volumen propio y silencio), los avisos (`.toast`) y `SharedAudioOut`, el
 * `<audio>` aparte donde suena, sin el procesado de la voz.
 */

import type { Strings } from "../i18n";
import { esc } from "../invite";
import type { ShareView } from "../share";

/* ---------- Globales del motor del prototipo (vendor/) ---------- */

declare const UI: {
  ibtn(icon: string, o?: { cls?: string; attrs?: string; label?: string }): string;
  sig(name: string, o?: { size?: number; color?: string; mode?: string; level?: string }): string;
  toast(html: string, o?: { sig?: string; color?: string; icon?: string; cls?: string }): string;
};
declare const ICONS: Record<string, string>;
declare const I: (name: string, cls?: string) => string;
declare function hydrate(root: ParentNode): void;

/** Íconos del prototipo de compartir audio que `components.js` no trae. */
export function addShareIcons(): void {
  ICONS.volOff ??= '<path d="M4 9.5h3.2L12 5.5v13l-4.8-4H4z"/><path d="M16 9.5l5 5M21 9.5l-5 5"/>';
  ICONS.music ??= '<path d="M9 18V5.5l11-2V16"/><circle cx="6.5" cy="18" r="2.5"/><circle cx="17.5" cy="16" r="2.5"/>';
}

/* ---------- Franja ---------- */

/** «Comparte audio» bajo el nombre de quien comparte, en la malla. */
export function meshShareLabel(t: Strings): string {
  return `<span class="sa-sub">${I("music", "s12")}${t.shareMesh}</span>`;
}

/**
 * Franja de quien comparte, con su firma de color [ck]. El volumen es un
 * `<input type="range">` con la apariencia de `.sa-track`; [syncStrip]
 * cambia en su sitio el silencio y la atenuación, sin rehacerla.
 */
export function stripView(t: Strings, name: string, ck: string, view: ShareView): string {
  const shown = esc(name);
  return `<div class="sa-strip" style="--nc:var(--${ck})">${UI.sig(shown, { size: 30, color: ck, mode: "speak", level: "voice" })}
    <span class="sa-txt"><b>${t.stripTheirs(shown)}</b><span class="sa-vol"><input type="range" class="sa-range" data-gw="sa-vol" min="0" max="100" step="1" value="${percent(view)}" aria-label="${t.stripVolume(shown)}"></span></span>
    ${UI.ibtn("speaker", { cls: "s40", attrs: 'type="button" data-gw="sa-mute"', label: t.stripMute })}</div>`;
}

/** Silencio, atenuación y volumen de la franja ya pintada. */
export function syncStrip(root: HTMLElement, t: Strings, view: ShareView): void {
  const strip = root.querySelector<HTMLElement>(".sa-strip");
  if (!strip) return;
  strip.classList.toggle("muted", view.muted);
  strip.classList.toggle("duck", view.ducked);
  syncRange(strip.querySelector<HTMLInputElement>('[data-gw="sa-vol"]'), view);
  const sig = strip.querySelector<HTMLCanvasElement>("canvas.sig");
  if (sig) {
    sig.dataset.mode = view.muted ? "idle" : "speak";
    sig.dataset.level = view.muted ? "" : "voice";
  }
  syncMute(strip.querySelector<HTMLButtonElement>('[data-gw="sa-mute"]'), t, view.muted);
}

/** El control de volumen, salvo mientras se arrastra. */
function syncRange(range: HTMLInputElement | null, view: ShareView): void {
  if (!range) return;
  if (document.activeElement !== range) range.value = String(percent(view));
  range.style.setProperty("--v", `${range.value}%`);
}

/** «Silenciar» o «Activar», con su ícono. */
function syncMute(mute: HTMLButtonElement | null, t: Strings, muted: boolean): void {
  if (!mute || mute.dataset.muted === String(muted)) return;
  mute.dataset.muted = String(muted);
  mute.classList.toggle("sa-off", muted);
  mute.setAttribute("aria-label", muted ? t.stripUnmute : t.stripMute);
  const icon = mute.querySelector("svg");
  if (icon) icon.outerHTML = I(muted ? "volOff" : "speaker");
}

/** Lo que muestra el control: 0 en silencio, como `shownVolume` de la app. */
function percent(view: ShareView): number {
  return view.muted ? 0 : Math.round(view.volume * 100);
}

/** Isla «Nombre comparte audio», con su firma de color [ck]. */
export function shareIsland(t: Strings, name: string, ck: string): string {
  const shown = esc(name);
  return `${UI.sig(shown, { size: 24, color: ck, mode: "speak", level: "voice" })}<span class="t-label">${t.shareIsland(`<span style="color:var(--${ck})">${shown}</span>`)}</span>`;
}

/** Quien comparte, como lo pinta la franja. */
export interface StripSharer {
  id: string;
  displayName: string;
  /** Color de su firma en la malla. */
  ck: string;
  view: ShareView;
}

export interface StripHandlers {
  setVolume(volume: number): void;
  toggleMute(): void;
  /** Empezó a compartir otra persona (para el aviso). */
  started(name: string, ck: string): void;
}

/**
 * La franja en su caja de la sala: la rehace solo cuando cambia quién
 * comparte (así no se corta un arrastre del volumen) y avisa cuando empieza.
 */
export class ShareStrip {
  private key = "";
  private sharer: string | null = null;

  constructor(
    private readonly box: HTMLElement | null,
    private readonly t: Strings,
    private readonly handlers: StripHandlers,
  ) {
    box?.addEventListener("input", (e) => {
      const range = e.target as HTMLInputElement;
      if (range.dataset.gw !== "sa-vol") return;
      range.style.setProperty("--v", `${range.value}%`);
      handlers.setVolume(Number(range.value) / 100);
    });
    box?.addEventListener("click", (e) => {
      if ((e.target as Element).closest('[data-gw="sa-mute"]')) handlers.toggleMute();
    });
  }

  render(sharer: StripSharer | null): void {
    if (sharer && sharer.id !== this.sharer) this.handlers.started(sharer.displayName, sharer.ck);
    this.sharer = sharer?.id ?? null;
    if (!this.box) return;
    const key = sharer ? `${sharer.id}|${sharer.displayName}|${sharer.ck}` : "";
    if (key !== this.key) {
      this.key = key;
      this.box.innerHTML = sharer ? stripView(this.t, sharer.displayName, sharer.ck, sharer.view) : "";
      hydrate(this.box);
    }
    if (sharer) syncStrip(this.box, this.t, sharer.view);
  }
}

/* ---------- Avisos ---------- */

/** Aviso corto fijo a la pantalla; [low] lo pone abajo, como un `FrToast` normal. */
export function showToast(
  root: HTMLElement,
  html: string,
  o: { sig?: string; color?: string; icon?: string; low?: boolean },
): void {
  root.querySelectorAll(".gw-toast").forEach((n) => n.remove());
  root.insertAdjacentHTML("beforeend", `<div class="gw-toast${o.low ? " low" : ""}" role="status">${UI.toast(html, o)}</div>`);
  const toast = root.querySelector<HTMLElement>(".gw-toast:last-child");
  if (!toast) return;
  hydrate(toast);
  window.setTimeout(() => toast.remove(), TOAST_MS);
}

/** Lo que dura un aviso. */
const TOAST_MS = 2_600;

/* ---------- Dónde suena ---------- */

/**
 * El `<audio>` del audio compartido, fuera de la vista. Se crea y arranca
 * en el toque de «Entrar» (Safari no reproduce sin un gesto). Donde
 * `audio.volume` no se puede cambiar (Safari en iPhone), el volumen pasa
 * por un `GainNode` de Web Audio y el `<audio>` queda en silencio.
 */
export class SharedAudioOut {
  private static instance: SharedAudioOut | null = null;
  private readonly el: HTMLAudioElement;
  private readonly fixedVolume: boolean;
  private ctx: AudioContext | null = null;
  private gain: GainNode | null = null;
  private source: MediaStreamAudioSourceNode | null = null;
  private level = 0;
  private stalled = false;

  static shared(): SharedAudioOut {
    SharedAudioOut.instance ??= new SharedAudioOut();
    return SharedAudioOut.instance;
  }

  private constructor() {
    this.el = document.createElement("audio");
    this.el.autoplay = true;
    this.el.setAttribute("playsinline", "");
    this.el.hidden = true;
    document.body.appendChild(this.el);
    this.fixedVolume = !volumeWorks(this.el);
    this.apply();
  }

  /** En el gesto: arranca el `<audio>` y, si hace falta, Web Audio. */
  unlock(): void {
    this.el.play().catch(() => undefined);
    if (this.fixedVolume && !this.ctx) {
      const Ctx = window.AudioContext ?? (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
      if (Ctx) {
        this.ctx = new Ctx();
        this.gain = this.ctx.createGain();
        this.gain.connect(this.ctx.destination);
      }
    }
    this.ctx?.resume().catch(() => undefined);
    this.apply();
  }

  /** Suena [stream] (una pista sola se envuelve en un stream). */
  attach(stream: MediaStream | MediaStreamTrack): void {
    const media = stream instanceof MediaStream ? stream : new MediaStream([stream]);
    if (this.el.srcObject !== media) this.el.srcObject = media;
    if (this.ctx && this.gain) {
      this.el.muted = true;
      this.source?.disconnect();
      this.source = this.ctx.createMediaStreamSource(media);
      this.source.connect(this.gain);
    }
    this.apply();
    this.el.play().catch(() => {
      this.stalled = true;
    });
  }

  /** El volumen que debe sonar (0..1). */
  setLevel(level: number): void {
    this.level = level;
    this.apply();
  }

  /** Un toque en la sala: vuelve a intentar lo que no suena. */
  retry(): void {
    this.ctx?.resume().catch(() => undefined);
    if (!this.stalled) return;
    this.stalled = false;
    this.el.play().catch(() => {
      this.stalled = true;
    });
  }

  /** Deja de sonar. */
  clear(): void {
    this.source?.disconnect();
    this.source = null;
    this.el.srcObject = null;
    this.stalled = false;
    this.level = 0;
    this.apply();
  }

  private apply(): void {
    const level = Math.min(1, Math.max(0, this.level));
    if (this.gain) this.gain.gain.value = level;
    else this.el.volume = level;
  }
}

/** Safari en iPhone ignora `audio.volume` (siempre vale 1). */
function volumeWorks(el: HTMLAudioElement): boolean {
  try {
    el.volume = 0.5;
    const ok = Math.abs(el.volume - 0.5) < 0.01;
    el.volume = 1;
    return ok;
  } catch {
    return false;
  }
}

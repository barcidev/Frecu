/**
 * La sala del navegador: `webRoom()` de `docs/diseno/prototipo/invitado-web.js`
 * (la `roomView()` del prototipo sin selector de salida, con el botón de
 * hablar algo menor). Isla, cabecera («Mensajes», «Compartir enlace» y
 * «Salir»), malla, nota, «Por internet», franja del audio compartido, PTT o
 * «Abierto», botón de hablar, barra espaciadora, hojas de mensajes y de
 * salir, alarma de SOS y avisos.
 *
 * Los lienzos `mesh` y `ptt` del motor leen su estado por referencia: la
 * sala cambia esos objetos en su sitio y solo vuelve a escribir la isla, las
 * leyendas, la cabecera y el botón.
 */

import type { Lang, Strings } from "../i18n";
import { esc, noteFromSemitone } from "../invite";
import type { LinkState } from "../mesh";
import type { IslandEvent, SosAlert } from "../messages";
import type { Participant, QuickKind } from "../protocol";
import { visibleShare, type ShareView } from "../share";
import { clampUnit, selfNodeLevelFn, syncPttTalk, type TalkMode, type TalkState } from "../talk";
import { SosLayer, islandEvent } from "./messages";
import { RoomSheets } from "./sheets";
import { ShareStrip, addShareIcons, meshShareLabel, shareIsland, showToast } from "./strip";

/* ---------- Globales del motor del prototipo (vendor/) ---------- */

interface SigParams {
  a: number;
  b: number;
  phase: number;
}
declare const UI: {
  btn(label: string, o?: { v?: string; icon?: string; cls?: string; attrs?: string }): string;
  ibtn(icon: string, o?: { cls?: string; attrs?: string; label?: string }): string;
  sig(name: string, o?: { size?: number; color?: string; mode?: string; level?: string }): string;
  seg(items: { label: string; icon?: string }[], on?: number, o?: { attrs?: string }): string;
  note(n: { name: string; oct: number }, cls?: string): string;
  isle(kind: string, html: string): string;
};
declare const I: (name: string, cls?: string) => string;
declare const st: (state: object) => string;
declare function releaseStates(root: ParentNode): void;
declare function hydrate(root: ParentNode): void;
declare function placeSeg(seg: Element, animate?: boolean): void;
declare function sigParams(name: string): SigParams;
declare function voice(t: number, seed?: number): number;
declare const Loop: { t: number };
declare const Theme: { c(key: string): string };

/* ---------- Modelo ---------- */

export interface RoomModel {
  joined: boolean;
  selfId: string | null;
  selfName: string;
  roomName: string;
  note?: number;
  participants: Participant[];
  /** Cambia de anfitrión: la isla y la cabecera dicen «Reconectando». */
  reconnecting: boolean;
  links: ReadonlyMap<string, LinkState>;
  talk: TalkState | null;
  /** Si hay teclado (para la pista de la barra espaciadora). */
  keyboard: boolean;
  /** Aviso de la isla: un mensaje rápido que llegó o que se envió. */
  event: IslandEvent | null;
  /** Quien comparte audio, con el volumen propio. */
  share: ShareView | null;
  /** El SOS sin atender más antiguo. */
  sos: SosAlert | null;
  /** Volvió a pedir el micrófono y el navegador lo negó. */
  micBlocked?: boolean;
}

export interface RoomHandlers {
  press(): void;
  release(): void;
  tap(): void;
  setMode(mode: TalkMode): void;
  leave(): void;
  /** Cualquier toque en la sala (reintenta el audio que no suena). */
  poke(): void;
  sendQuick(kind: QuickKind): void;
  shareLink(): void;
  /** Volumen del audio compartido (0..1). */
  setShareVolume(volume: number): void;
  toggleShareMute(): void;
  /** Atiende el SOS de [peerId]; con [onMyWay] responde «Voy en camino». */
  answerSos(peerId: string, onMyWay: boolean): void;
  /** «Sin micrófono»: vuelve a pedir el permiso. */
  askMic(): void;
}

/* ---------- Malla: lugares y colores como la app ---------- */

const SLOT_DEGREES = [90, 150, 210, 270, 330, 30];
const FREE_ORDER = [3, 1, 5, 2, 4];
const SLOT_COLOR: Record<number, string> = { 3: "p1", 1: "p2", 5: "p3", 2: "p4", 4: "p5" };
const MESH_CY = 304 / 2 - 14;
const MESH_R = 104;

/**
 * Lugar de cada participante, como `assignMeshSlots` de la app: la persona
 * propia en el 0, quien ya estaba conserva el suyo y quien llega toma el
 * primer libre de `[3, 1, 5, 2, 4]`.
 */
export function assignSlots(
  previous: ReadonlyMap<string, number>,
  ids: readonly string[],
  selfId: string | null,
): Map<string, number> {
  const slots = new Map<string, number>();
  const taken = () => new Set(slots.values());
  if (selfId !== null && ids.includes(selfId)) slots.set(selfId, 0);
  for (const id of ids) {
    const slot = previous.get(id);
    if (canKeep(slot, id, slots)) slots.set(id, slot);
  }
  for (const id of ids) {
    if (slots.has(id)) continue;
    const free = FREE_ORDER.find((s) => !taken().has(s));
    if (free === undefined) break;
    slots.set(id, free);
  }
  return slots;
}

/** Quien ya estaba conserva su lugar si no es el propio y sigue libre. */
function canKeep(slot: number | undefined, id: string, slots: ReadonlyMap<string, number>): slot is number {
  if (slot === undefined || slot === 0 || slots.has(id)) return false;
  return ![...slots.values()].includes(slot);
}

interface MeshNode {
  id: string;
  name: string;
  ck: string;
  readonly color: string;
  sig: SigParams;
  state: "ok" | "link" | "rec" | "weak";
  me: boolean;
  host: boolean;
  muted: boolean;
  levelFn: ((t: number) => number) | null;
  born: number;
}

interface PttState {
  mode: TalkMode;
  dis: boolean;
  tx: boolean;
  muted: boolean;
  level: number;
  levelFn: ((t: number) => number) | null;
  rx: { readonly color: string; readonly level: number } | null;
}

/* ---------- Pantalla ---------- */

export class RoomScreen {
  private model!: RoomModel;
  private slots = new Map<string, number>();
  private readonly mesh: { nodes: (MeshNode | null)[]; status: string } = {
    nodes: [null, null, null, null, null, null],
    status: "ok",
  };
  private readonly ptt: PttState = { mode: "ptt", dis: true, tx: false, muted: false, level: 0, levelFn: null, rx: null };
  private micLevel = 0;
  private isleKey = "";
  private timer = 0;
  private readonly sheets: RoomSheets;
  private strip: ShareStrip | null = null;
  private sosLayer: SosLayer | null = null;
  private readonly cleanup: (() => void)[] = [];

  constructor(
    private readonly root: HTMLElement,
    private readonly t: Strings,
    private readonly lang: Lang,
    private readonly handlers: RoomHandlers,
  ) {
    this.sheets = new RoomSheets(root, t, handlers);
  }

  /** Pinta la sala y engancha sus controles. */
  mount(model: RoomModel): void {
    this.model = model;
    addShareIcons();
    this.syncPtt();
    this.syncNodes();
    this.root.innerHTML = this.view();
    hydrate(this.root);
    const { handlers, t } = this;
    this.strip = new ShareStrip(this.el<HTMLElement>("strip"), t, {
      setVolume: (v) => handlers.setShareVolume(v),
      toggleMute: () => handlers.toggleShareMute(),
      started: (name, ck) => showToast(this.root, t.shareStarted(esc(name)), { sig: esc(name), color: ck }),
    });
    this.sosLayer = new SosLayer(this.el<HTMLElement>("sos"), t, (peerId, go) => handlers.answerSos(peerId, go));
    this.updateDynamic();
    this.bind();
    this.timer = window.setInterval(() => this.tick(), 1000);
  }

  /** Refleja [model] sin rehacer la vista. */
  update(model: RoomModel): void {
    this.model = model;
    this.syncPtt();
    this.syncNodes();
    this.updateDynamic();
  }

  /** Actualiza el nivel real del micrófono en los lienzos sin rehacer la vista. */
  setMicLevel(level: number): void {
    this.micLevel = clampUnit(level);
    if (this.ptt.mode === "open") this.ptt.level = this.ptt.tx && !this.ptt.dis ? this.micLevel : 0;
  }

  /** Suelta los oyentes de la ventana, el reloj y las entradas en `STATES`. */
  destroy(): void {
    clearInterval(this.timer);
    for (const fn of this.cleanup.splice(0)) fn();
    if (typeof releaseStates === "function") releaseStates(this.root);
    this.root.querySelectorAll(".gw-sheet, .gw-scrim, .gw-toast").forEach((n) => n.remove());
  }

  /** Aviso corto abajo, como «Enlace copiado». */
  toast(text: string, icon: string): void {
    showToast(this.root, text, { icon, low: true });
  }

  /* ---------- Vista ---------- */

  private view(): string {
    const t = this.t;
    const seg = UI.seg(
      [
        { label: t.modePtt, icon: "walkie" },
        { label: t.modeOpen, icon: "openMic" },
      ],
      0,
      { attrs: 'data-gw="mode"' },
    );
    return `<section class="view v-room wr" data-screen="room">
      <div class="isle-wrap" data-gw="isle"></div>
      <div class="room-h">
        <div class="rl"><span class="rn"><b data-gw="name"></b><span class="t-label-s" data-gw="host"></span></span></div>
        <div class="rr">${UI.ibtn("msg", { attrs: 'type="button" data-gw="msgs"', label: t.messages })}${UI.ibtn("share", { attrs: 'type="button" data-gw="sharelink"', label: t.shareLink })}${UI.ibtn("exit", { cls: "danger", attrs: 'type="button" data-gw="leave"', label: t.leave })}</div>
      </div>
      <div class="mesh"><canvas data-c="mesh" data-st="${st(this.mesh)}" aria-hidden="true"></canvas><div class="labels" data-gw="labels"></div>${this.noteChip()}<div class="net-tag">${I("globe", "s16")}<span class="t-label-s">${t.internet}</span></div></div>
      <div data-gw="strip"></div>
      <div class="ctrls">${seg}</div>
      <div class="ptt-zone"><div class="ptt" data-ptt><canvas data-c="ptt" data-st="${st(this.ptt)}" aria-hidden="true"></canvas>
        <button type="button" class="ptt-core" data-gw="ptt" aria-label="${t.talk}"></button></div>
        <span class="ptt-hint t-label-s" data-gw="hint"></span></div>
    </section><div data-gw="sos"></div>`;
  }

  private noteChip(): string {
    if (this.model.note === undefined) return "";
    const note = noteFromSemitone(this.model.note, this.lang);
    return `<span class="chip note-chip"><small class="t-label-s c3">${Math.round(note.hz)} Hz</small>${UI.note(note)}</span>`;
  }

  /** Isla, cabecera, leyendas, selector y botón. */
  private updateDynamic(): void {
    const { model, t } = this;
    this.text("name", model.roomName);
    const host = model.participants.find((p) => p.isHost);
    this.text("host", !model.joined ? t.connecting : model.reconnecting ? t.reconnecting : host ? t.hostedBy(host.displayName) : t.internet);
    this.renderIsle();
    const labels = this.el("labels");
    if (labels) labels.innerHTML = this.labels();
    this.renderPtt();
    this.renderSeg();
    const msgs = this.el("msgs");
    if (msgs) msgs.disabled = !model.joined;
    const sharer = this.sharerOf();
    this.strip?.render(model.share && sharer ? { ...sharer, ck: this.colorKey(sharer.id), view: model.share } : null);
    this.sosLayer?.render(model.sos);
  }

  private renderIsle(): void {
    const [kind, html] = this.isle();
    const key = `${kind}|${html}`;
    const wrap = this.el("isle");
    if (!wrap || key === this.isleKey) return;
    this.isleKey = key;
    wrap.outerHTML = UI.isle(kind, html).replace('class="isle-wrap"', 'class="isle-wrap" data-gw="isle"');
    const fresh = this.el("isle");
    if (fresh) hydrate(fresh);
    this.tick();
  }

  private isle(): [string, string] {
    const { model, t } = this;
    const count = model.participants.length;
    const talk = model.talk;
    if (!model.joined || model.reconnecting) {
      const label = model.joined ? t.reconnecting : t.islandConnecting;
      return ["", `<canvas class="wave-loader" style="width:34px;height:16px" data-c="wave"></canvas><span class="t-label">${label}</span>`];
    }
    if (talk?.transmitting && talk.mode === "ptt") {
      return ["tx", `<i class="dot"></i><span class="t-label">${t.islandOnAir} · <span data-timer>00:00</span></span>`];
    }
    if (model.event) return ["", islandEvent(t, model.event, (id) => this.colorKey(id))];
    const speaker = this.speaker();
    if (speaker) {
      const ck = this.colorKey(speaker.id);
      const name = esc(speaker.displayName);
      return ["", `${UI.sig(name, { size: 24, color: ck, mode: "speak", level: "voice" })}<span class="t-label" style="color:var(--${ck})">${t.islandReceiving(name)}</span>`];
    }
    const sharer = this.sharerOf();
    if (sharer) return ["", shareIsland(t, sharer.displayName, this.colorKey(sharer.id))];
    if (this.listenOnly()) return ["", `${I("ear", "s16")}<span class="t-label">${t.islandListenOnly(count)}</span>`];
    if (talk?.mode === "open") {
      return ["", `<i class="dot"></i><span class="t-label">${talk.muted ? t.islandMuted(count) : t.islandOpen(count)}</span>`];
    }
    return ["", `<i class="dot"></i><span class="t-label">${t.islandOnline(count)}</span>`];
  }

  /** Quien comparte audio, si sigue en la frecu y no está reconectando. */
  private sharerOf(): Participant | undefined {
    return visibleShare(this.model)?.sharer;
  }

  /** Dentro de la frecu y sin micrófono: solo escucha. */
  private listenOnly(): boolean {
    const talk = this.model.talk;
    return this.model.joined && talk !== null && !talk.available;
  }

  /** La primera persona (que no sea la propia) que está hablando. */
  private speaker(): Participant | undefined {
    return this.model.participants.find((p) => p.isSpeaking && p.id !== this.model.selfId);
  }

  private colorKey(id: string): string {
    const slot = this.slots.get(id);
    if (slot === 0) return "signal-fg";
    return (slot !== undefined && SLOT_COLOR[slot]) || "tx-2";
  }

  /** Leyendas bajo cada lugar, como `meshLabels()` del prototipo. */
  private labels(): string {
    return this.mesh.nodes
      .map((n, i) => {
        const rad = (SLOT_DEGREES[i] * Math.PI) / 180;
        const x = Math.round(Math.cos(rad) * MESH_R);
        const y = Math.round(MESH_CY + Math.sin(rad) * MESH_R);
        const pos = `left:calc(50% + ${x}px);top:${y + (n ? 33 : 30)}px`;
        if (!n) return `<span class="nl free" style="${pos}"><b class="t-label-s">${this.t.free}</b></span>`;
        const [cls, sub] = this.legend(n);
        const nc = n.ck === "signal" ? "signal-fg" : n.ck;
        return `<span class="nl ${cls}" style="${pos};--nc:var(--${nc})"><b>${esc(n.name)}</b><span class="t-label-s">${sub}</span></span>`;
      })
      .join("");
  }

  private legend(n: MeshNode): [string, string] {
    const t = this.t;
    let cls = "";
    let sub = this.baseLegend(n);
    if (n.levelFn) [cls, sub] = ["speak", n.me ? t.onAir : t.speaking];
    if (n.state === "weak") [cls, sub] = ["weak", t.noAudio];
    if (n.state === "rec") [cls, sub] = ["rec", t.reconnecting];
    if (n.muted) sub = t.muted;
    if (n.state === "link") sub = t.connecting;
    return [cls, sub];
  }

  /** «Tú», «Comparte audio», «Anfitrión», «Navegador» o «Por internet». */
  private baseLegend(n: MeshNode): string {
    const t = this.t;
    if (n.me) return t.you;
    if (this.sharerOf()?.id === n.id) return meshShareLabel(t);
    if (n.host) return t.host;
    const p = this.model.participants.find((x) => x.id === n.id);
    if (p?.web) return t.browser;
    return p?.remote ? t.internet : "";
  }

  /* ---------- Botón de hablar ---------- */

  private pttCopy(): [string, string, string] {
    const { model, t } = this;
    const talk = model.talk;
    if (!model.joined || !talk) return ["mic", t.coreStandby, t.hintConnecting];
    if (!talk.available) return ["micOff", t.coreNoMic, model.micBlocked ? t.hintMicBlocked : t.hintNoMic];
    if (talk.mode === "open") return talk.muted ? ["micOff", t.coreSilence, t.hintMuted] : ["openMic", t.coreOpen, t.hintOpen];
    if (talk.transmitting) return ["mic", t.coreOnAir, t.hintOnAir];
    const speaker = this.speaker();
    if (speaker) return ["mic", t.coreHold, t.hintReceiving(esc(speaker.displayName))];
    return ["mic", t.coreHold, model.keyboard ? t.hintIdleKeys : t.hintIdle];
  }

  private renderPtt(): void {
    const [icon, label, hint] = this.pttCopy();
    const core = this.el("ptt");
    const zone = this.root.querySelector<HTMLElement>("[data-ptt]");
    if (!core || !zone) return;
    const p = this.ptt;
    zone.classList.toggle("tx", p.tx);
    zone.classList.toggle("open", p.mode === "open");
    zone.classList.toggle("muted", p.muted);
    zone.classList.toggle("dis", p.dis);
    if (!p.tx) zone.classList.remove("down");
    // Sin micrófono se ve apagado, pero tocarlo vuelve a pedir el permiso.
    core.disabled = p.dis && !this.listenOnly();
    core.innerHTML = `${I(icon, "s34")}<span class="tm t-dot" data-timer>00:00</span><span class="pl t-label">${label}</span>`;
    this.text("hint", hint, true);
    this.tick();
  }

  private renderSeg(): void {
    const seg = this.el("mode");
    if (!seg) return;
    const on = this.model.talk?.mode === "open" ? 1 : 0;
    const off = !this.model.talk?.available;
    seg.querySelectorAll("button").forEach((b, i) => {
      b.classList.toggle("on", i === on);
      b.disabled = off;
    });
    seg.classList.toggle("dis", off);
    placeSeg(seg);
  }

  /** «Al aire · mm:ss» en la isla y en el botón. */
  private tick(): void {
    const since = this.model.talk?.since;
    if (since == null) return;
    const s = Math.max(0, Math.floor((Date.now() - since) / 1000));
    const txt = `${String(Math.floor(s / 60)).padStart(2, "0")}:${String(s % 60).padStart(2, "0")}`;
    this.root.querySelectorAll("[data-timer]").forEach((n) => {
      n.textContent = txt;
    });
  }

  /* ---------- Estado de los lienzos ---------- */

  private syncNodes(): void {
    const m = this.model;
    const ids = m.joined ? m.participants.map((p) => p.id) : ["self"];
    this.slots = assignSlots(this.slots, ids, m.joined ? m.selfId : "self");
    const next: (MeshNode | null)[] = [null, null, null, null, null, null];
    for (const [id, slot] of this.slots) next[slot] = this.node(id, slot);
    this.mesh.nodes.splice(0, 6, ...next);
  }

  private node(id: string, slot: number): MeshNode {
    const m = this.model;
    const p = m.participants.find((x) => x.id === id);
    const me = slot === 0;
    const node = this.reuse(id, slot, p?.displayName ?? m.selfName);
    node.host = p?.isHost ?? false;
    node.muted = me ? this.selfMuted() : (p?.isMuted ?? false);
    node.state = me ? (m.joined ? "ok" : "link") : nodeState(m.links.get(id));
    node.levelFn = this.levelFor(p, me, slot);
    return node;
  }

  /** El nodo que ya estaba en [slot] si es la misma persona (así no vuelve a nacer). */
  private reuse(id: string, slot: number, name: string): MeshNode {
    const me = slot === 0;
    const old = this.mesh.nodes[slot];
    const same = old !== null && old.name === name && (old.id === id || (old.me && me));
    const node = same ? old : newNode(id, name, me ? "signal" : (SLOT_COLOR[slot] ?? "tx-2"), me);
    node.id = id;
    return node;
  }

  private selfMuted(): boolean {
    const talk = this.model.talk;
    return talk?.mode === "open" && talk.muted;
  }

  private levelFor(p: Participant | undefined, me: boolean, slot: number): ((t: number) => number) | null {
    if (me) return selfNodeLevelFn(this.model.talk, () => this.micLevel, (t) => voice(t, 5));
    return p?.isSpeaking ? (t) => voice(t, slot) : null;
  }

  private syncPtt(): void {
    const talk = this.model.talk;
    this.micLevel = talk?.mode === "open" && talk.transmitting && this.model.joined ? clampUnit(talk.level) : 0;
    syncPttTalk(this.ptt, talk, this.model.joined, this.micLevel, (t) => voice(t, 5));
    const speaker = this.speaker();
    const slot = speaker ? (this.slots.get(speaker.id) ?? 1) : 1;
    const ck = speaker ? this.colorKey(speaker.id) : "p2";
    this.ptt.rx = speaker ? { get color() { return Theme.c(ck); }, get level() { return voice(Loop.t, slot); } } : null;
  }

  /* ---------- Entradas ---------- */

  private bind(): void {
    const core = this.el("ptt");
    const zone = this.root.querySelector<HTMLElement>("[data-ptt]");
    if (core && zone) this.bindPtt(core, zone);
    this.el("mode")?.addEventListener("click", (e) => {
      const b = (e.target as Element).closest<HTMLButtonElement>("button[data-i]");
      if (b && !b.disabled) this.handlers.setMode(b.dataset.i === "1" ? "open" : "ptt");
    });
    this.el("leave")?.addEventListener("click", () => this.sheets.leave());
    this.el("msgs")?.addEventListener("click", () => {
      if (this.model.joined) this.sheets.quick();
    });
    this.el("sharelink")?.addEventListener("click", () => this.handlers.shareLink());
    this.root.addEventListener("pointerdown", () => this.handlers.poke());
    this.bindKeys();
  }

  private bindPtt(core: HTMLButtonElement, zone: HTMLElement): void {
    const up = () => {
      zone.classList.remove("down");
      this.handlers.release();
    };
    core.addEventListener("pointerdown", (e) => {
      if (core.disabled || e.button > 0) return;
      e.preventDefault();
      if (this.listenOnly()) return this.handlers.askMic();
      if (this.model.talk?.mode === "open") return this.handlers.tap();
      core.setPointerCapture?.(e.pointerId);
      zone.classList.add("down");
      this.handlers.press();
    });
    for (const ev of ["pointerup", "pointercancel", "lostpointercapture"]) core.addEventListener(ev, up);
    core.addEventListener("contextmenu", (e) => e.preventDefault());
    // Enter o espacio con el foco en el botón: en «Abierto» silencia; sin micrófono, lo pide.
    core.addEventListener("click", (e) => {
      if (e.detail !== 0) return;
      if (this.listenOnly()) this.handlers.askMic();
      else if (this.model.talk?.mode === "open") this.handlers.tap();
    });
  }

  /** La barra espaciadora mantiene el botón en PTT, fuera de un campo de texto. */
  private bindKeys(): void {
    const typing = (e: KeyboardEvent) => (e.target as Element | null)?.closest?.("input, textarea, [contenteditable]");
    const down = (e: KeyboardEvent) => {
      if (e.code !== "Space" || typing(e) || this.sheets.open) return;
      e.preventDefault();
      if (!e.repeat && this.model.talk?.mode === "ptt") this.handlers.press();
    };
    const up = (e: KeyboardEvent) => {
      if (e.code !== "Space") return;
      e.preventDefault();
      this.handlers.release();
    };
    const away = () => this.handlers.release();
    const hidden = () => {
      if (document.visibilityState === "hidden") this.handlers.release();
    };
    window.addEventListener("keydown", down);
    window.addEventListener("keyup", up);
    window.addEventListener("blur", away);
    document.addEventListener("visibilitychange", hidden);
    this.cleanup.push(
      () => window.removeEventListener("keydown", down),
      () => window.removeEventListener("keyup", up),
      () => window.removeEventListener("blur", away),
      () => document.removeEventListener("visibilitychange", hidden),
    );
  }

  /* ---------- Ayudas ---------- */

  private el<T extends HTMLElement = HTMLButtonElement>(name: string): T | null {
    return this.root.querySelector<T>(`[data-gw="${name}"]`);
  }

  /** Pone texto (escapado por `textContent`) o HTML ya escapado. */
  private text(name: string, value: string, html = false): void {
    const n = this.el<HTMLElement>(name);
    if (!n) return;
    if (html) n.innerHTML = value;
    else n.textContent = value;
  }
}

function newNode(id: string, name: string, ck: string, me: boolean): MeshNode {
  return {
    id,
    name,
    ck,
    get color() {
      return Theme.c(ck === "signal" ? "signal" : ck);
    },
    sig: sigParams(name),
    state: "ok",
    me,
    host: false,
    muted: false,
    levelFn: null,
    born: Loop.t,
  };
}

function nodeState(link: LinkState | undefined): MeshNode["state"] {
  if (link === "connected") return "ok";
  if (link === "reconnecting") return "rec";
  if (link === "disconnected") return "weak";
  return "link";
}

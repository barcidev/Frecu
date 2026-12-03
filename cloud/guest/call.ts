/**
 * La llamada del invitado web: micrófono, sesión, TURN, malla, hablar,
 * mensajes rápidos, audio compartido y sala, más el socket, las voces y el
 * audio compartido del navegador. `invitado.ts` la arranca
 * con «Entrar a la frecu» y muestra a dónde llegó al terminar.
 */

import { CallDiag, browserSocket, diagFetch } from "./call_diag";
import { diag } from "./diag";
import { relink } from "./handover";
import type { Lang, Strings } from "./i18n";
import { shareContent, shareLink, type Invite, type StorageLike } from "./invite";
import {
  BoundedSignalQueue,
  LazyIceServers,
  Mesh,
  relayAllowed,
  withRelay,
  type IceServer,
  type LinkState,
  type PeerLike,
  type StreamLike,
} from "./mesh";
import { Messages } from "./messages";
import type { RelayMessage } from "./protocol";
import { GuestSession, guestSocketUrl, type Phase, type SessionEvent } from "./session";
import { SharedAudio } from "./share";
import { Talk, type MicAudioContextLike } from "./talk";
import { showNotice } from "./ui/notice";
import { RoomScreen, type RoomModel } from "./ui/room";
import { SharedAudioOut } from "./ui/strip";
import { TabWatch, firstTabTip, type PageLike } from "./wake";

/** Idioma, textos y qué hacer al terminar. */
export interface CallUi {
  t: Strings;
  lang: Lang;
  onEnd(phase: Phase, note?: number): void;
  /** Copia al portapapeles (con el respaldo de `execCommand`). */
  copy(text: string): Promise<boolean>;
}

/** El micrófono con cancelación de eco, supresión de ruido y ganancia automática; `null` si no hay permiso. */
export async function requestMic(): Promise<MediaStream | null> {
  try {
    return await navigator.mediaDevices.getUserMedia({
      audio: { echoCancellation: true, noiseSuppression: true, autoGainControl: true },
      video: false,
    });
  } catch {
    // Permiso negado o sin micrófono: entra a escuchar y puede volver a pedirlo.
    return null;
  }
}

/* ---------- La llamada: sesión, TURN, malla, hablar y sala ---------- */

export class Call {
  private readonly session: GuestSession;
  private readonly screen: RoomScreen;
  private readonly iceServers: LazyIceServers;
  private readonly links = new Map<string, LinkState>();
  private readonly early = new BoundedSignalQueue();
  private readonly page = browserPage();
  private readonly tab: TabWatch;
  private ice: IceServer[] = [];
  private mesh: Mesh | null = null;
  /** A quiénes ofrecer al armar la malla, si volvió a su lugar antes de tenerla. */
  private offerTo: string[] | null = null;
  private talk: Talk | null = null;
  private messages: Messages | null = null;
  private share: SharedAudio | null = null;
  private readonly sharedOut = SharedAudioOut.shared();
  private done = false;
  /** Volvió a la pestaña con la señalización caída: el `rejoined` lo cuenta. */
  private wasAway = false;
  /** Pidiendo el micrófono otra vez. */
  private asking = false;
  private micBlocked = false;
  /** `relay=1` en el enlace (solo en depuración): solo candidatos del relé TURN. */
  private readonly relayOnly = relayAllowed(location.hash, location.search);
  private relayTag: HTMLElement | null = null;
  /** Diagnóstico (`?diag=1`): no hace nada si está apagado. */
  private readonly diag = new CallDiag({
    state: () => this.session.state,
    talk: () => this.talk?.state ?? null,
    links: this.links,
    mic: () => this.stream?.getAudioTracks()[0]?.readyState ?? "none",
    speaking: () => this.someoneSpeaking(),
  });

  constructor(
    private readonly app: HTMLElement,
    private readonly invite: Invite,
    private readonly name: string,
    private stream: MediaStream | null,
    private readonly audio: AudioOut,
    private readonly ui: CallUi,
  ) {
    this.tab = new TabWatch({ page: this.page, onReturn: () => this.onReturn() });
    this.session = new GuestSession({
      url: guestSocketUrl(location, invite.id),
      name,
      code: invite.code,
      openSocket: browserSocket,
      // Fuera de la pestaña (o recién de vuelta) una caída espera para volver con su id.
      holdDrop: () => this.tab.away,
    });
    this.iceServers = new LazyIceServers(invite.id, diagFetch, undefined, (servers) => this.updateIceServers(servers));
    this.screen = new RoomScreen(app, ui.t, ui.lang, {
      press: () => this.talk?.press(),
      release: () => this.talk?.release(),
      tap: () => this.talk?.tap(),
      setMode: (mode) => this.talk?.setMode(mode),
      leave: () => this.leave(),
      poke: () => {
        this.audio.retry();
        this.sharedOut.retry();
      },
      askMic: () => void this.askMic(),
      sendQuick: (kind) => this.messages?.send(kind),
      shareLink: () => void this.shareLink(),
      setShareVolume: (volume) => {
        this.share?.setMuted(false);
        this.share?.setVolume(volume);
      },
      toggleShareMute: () => this.share?.setMuted(!this.share.state?.muted),
      answerSos: (peerId, onMyWay) => this.messages?.dismiss(peerId, onMyWay),
    });
  }

  start(): void {
    this.screen.mount(this.model());
    if (this.relayOnly) this.showRelayTag();
    window.scrollTo(0, 0);
    this.session.subscribe((e) => this.onEvent(e));
    this.session.start();
    this.tab.start();
    this.diag.start();
  }

  /** Etiqueta discreta y una línea de log: la opción `relay=1` está activa. */
  private showRelayTag(): void {
    console.info("Frecu: relay=1, solo candidatos del relé TURN (pruebas de consumo)");
    const tag = document.createElement("div");
    tag.className = "gw-relay";
    tag.textContent = "relay";
    tag.setAttribute("aria-hidden", "true");
    document.body.appendChild(tag);
    this.relayTag = tag;
  }

  leave(): void {
    this.session.leave();
  }

  private onEvent(e: SessionEvent): void {
    if (this.done) return;
    this.diag.event(e);
    switch (e.type) {
      case "welcome":
        return this.joined(e.others);
      case "suspended":
        return this.suspended();
      case "rejoined":
        return this.rejoined(e);
      case "peer_joined":
        return this.talk?.announce();
      case "relay":
        return this.relay(e.message);
      case "peer_left":
        this.early.delete(e.peerId);
        this.share?.peerLeft(e.peerId);
        this.mesh?.close(e.peerId);
        this.audio.remove(e.peerId);
        this.links.delete(e.peerId);
        return this.refresh();
      case "signal":
        if (this.mesh) void this.mesh.handle(e.message);
        else this.early.push(e.message);
        return;
      default:
        return this.refresh();
    }
  }

  /** Con el `welcome`: hablar, el aviso de la primera vez y la malla en cuanto haya servidores ICE. */
  private joined(others: string[]): void {
    this.talk = this.newTalk();
    this.buildExtras();
    this.refresh();
    if (firstTabTip(localStore())) showNotice(this.app, { kind: "tabTip", wakeLock: !!this.page.requestWakeLock }, this.ui.t);
    // Con el socket ya abierto: el Worker solo da TURN a quien está en la sala.
    this.iceServers.start();
    void this.iceServers.servers.then((iceServers) => {
      if (this.done) return;
      this.ice = iceServers;
      // Si volvió a su lugar antes de tener malla, ofrece a quienes había al volver.
      this.buildMesh(this.offerTo ?? others);
      for (const m of this.early.drain()) void this.mesh?.handle(m);
    });
  }

  /** Actualiza los servidores ICE en la malla y en el audio compartido tras renovar TURN. */
  private updateIceServers(servers: IceServer[]): void {
    if (this.done) return;
    this.ice = servers;
    this.mesh?.setIceServers(servers);
    this.share?.setIceServers(servers);
  }

  /** Mensajes rápidos y audio compartido con el id actual (otro tras un traspaso con id nuevo). */
  private buildExtras(): void {
    const peerId = this.session.state.peerId ?? "";
    this.messages?.dispose();
    this.share?.close();
    this.messages = new Messages({
      peerId,
      send: (m) => this.session.send(m),
      nameOf: (id) => this.session.state.participants.find((p) => p.id === id)?.displayName,
      vibrate: vibrate,
      onChange: () => this.refresh(),
    });
    this.share = new SharedAudio({
      localId: peerId,
      iceServers: this.iceServers.latest(),
      createPeer: (config) => this.diag.track("share", new RTCPeerConnection(withRelay(config, this.relayOnly))) as unknown as PeerLike,
      send: (m) => this.session.send(m),
      onStream: (stream) => {
        if (stream) this.sharedOut.attach(stream as MediaStream | MediaStreamTrack);
        else this.sharedOut.clear();
      },
      onLevel: (level) => this.sharedOut.setLevel(level),
      onChange: () => this.refresh(),
    });
  }

  /** Mensajes rápidos y audio compartido, a sus módulos. */
  private relay(message: RelayMessage): void {
    if (message.type === "quick_message") this.messages?.receive(message);
    else if (message.type !== "share_answer" && !this.session.state.reconnecting) void this.share?.handle(message);
  }

  /**
   * «Compartir enlace»: la hoja del sistema o, sin ella, copiar con un aviso.
   * Solo la URL, para que el chat arme la vista previa: por alias, el enlace
   * corto; si no, el largo.
   */
  private async shareLink(): Promise<void> {
    const share = typeof navigator.share === "function" ? (data: ShareData) => navigator.share(data) : undefined;
    const result = await shareLink(shareContent(this.invite, location), { share, copy: this.ui.copy });
    if (this.done) return;
    if (result === "copied") this.screen.toast(this.ui.t.copied, "check");
    else if (result === "failed") this.screen.toast(this.ui.t.linkFailed, "alert");
  }

  /** Alguien habla (otra persona, o la propia en PTT o micrófono abierto): el audio compartido baja. */
  private someoneSpeaking(): boolean {
    const st = this.session.state;
    const talk = this.talk?.state;
    return st.participants.some((p) => p.isSpeaking && p.id !== st.peerId) || (talk?.speaking ?? false);
  }

  /** Una malla con el id y el micrófono actuales, que ofrece a [others]. */
  private buildMesh(others: string[]): void {
    this.mesh = new Mesh({
      localId: this.session.state.peerId ?? "",
      iceServers: this.ice,
      localStream: this.stream as StreamLike | null,
      createPeer: (config) => this.diag.track("mesh", new RTCPeerConnection(withRelay(config, this.relayOnly))) as unknown as PeerLike,
      send: (m) => this.session.send(m),
      onTrack: (id, stream) => this.audio.attach(id, stream as MediaStream),
      onLink: (id, link) => {
        this.links.set(id, link);
        this.refresh();
      },
    });
    for (const id of others) void this.mesh.connectTo(id);
  }

  /** Hablar con el id y la pista actuales, en el modo que tenía. */
  private newTalk(): Talk {
    const mode = this.talk?.state.mode;
    this.talk?.dispose();
    const talk = new Talk({
      peerId: this.session.state.peerId ?? "",
      track: this.stream?.getAudioTracks()[0] ?? null,
      stream: this.stream,
      createAudioContext: createMicAudioContext,
      send: (m) => this.session.send(m),
      onLevel: (level) => this.screen.setMicLevel(level),
      onChange: () => this.refresh(),
    });
    this.talk = talk;
    if (mode === "open") talk.setMode("open");
    return talk;
  }

  /* ---------- Sin micrófono ---------- */

  /** «Sin micrófono»: vuelve a pedirlo; si lo concede, rehace los enlaces con él. */
  private async askMic(): Promise<void> {
    if (this.asking || this.done) return;
    this.asking = true;
    const stream = await requestMic();
    this.asking = false;
    if (this.done) {
      stream?.getTracks().forEach((track) => track.stop());
      return;
    }
    if (!stream) {
      this.micBlocked = true;
      return this.refresh();
    }
    this.useStream(stream);
  }

  /** Un micrófono nuevo: hablar con su pista y cada enlace rehecho con él. */
  private useStream(stream: MediaStream): void {
    this.stream?.getTracks().forEach((track) => track.stop());
    this.stream = stream;
    this.micBlocked = false;
    if (this.talk) this.talk = this.newTalk();
    if (this.mesh) {
      this.mesh.setStream(stream as StreamLike);
      // Uno que ya no conecta no espera su answer: se rehace ya.
      for (const [id, link] of this.links) void (link === "disconnected" ? this.mesh.redo(id) : this.mesh.renew(id));
    }
    this.refresh();
  }

  /* ---------- Vuelta a la pestaña ---------- */

  /** Cayó fuera de la pestaña: vuelve con su id ya, si está a la vista, o al volver. */
  private suspended(): void {
    if (!this.page.hidden()) this.resume();
    this.refresh();
  }

  /** Vuelve a su lugar con su id si la sesión esperaba; devuelve si lo intentó. */
  private resume(): boolean {
    const resumed = this.session.resume();
    if (resumed) this.wasAway = true;
    return resumed;
  }

  /** Volvió: retoma la señalización, rehace la voz caída y lo cuenta si algo cayó. */
  private onReturn(): void {
    if (this.done) return;
    // Con la señalización caída, el aviso sale al volver a su lugar (`rejoined`).
    if (this.resume() || this.session.state.reconnecting) return;
    let fell = false;
    for (const [id, link] of this.links) {
      if (link !== "reconnecting" && link !== "disconnected") continue;
      fell = true;
      void this.mesh?.redo(id);
    }
    if (this.micEnded()) {
      fell = true;
      void this.recoverMic();
    }
    if (fell) this.showAway();
  }

  /**
   * De vuelta en su lugar, tras salir de la pestaña o con el anfitrión nuevo.
   * Con su mismo id la voz con los demás no se corta: cierra solo los enlaces
   * de quienes se fueron y rehace los caídos (`relink`). Con otro id rehace la
   * malla como quien llega. Si volvía de fuera de la pestaña, lo cuenta.
   */
  private rejoined(e: Extract<SessionEvent, { type: "rejoined" }>): void {
    void this.iceServers.refresh();
    if (this.wasAway) {
      this.wasAway = false;
      this.showAway();
      if (this.micEnded()) void this.recoverMic();
    }
    const { close, redo } = relink({ ...e, links: this.links });
    for (const id of close) {
      this.share?.peerLeft(id);
      this.mesh?.close(id);
      this.audio.remove(id);
      this.links.delete(id);
    }
    if (!e.sameId) this.buildExtras();
    if (!this.mesh || !e.sameId) {
      this.mesh?.closeAll();
      this.talk = this.newTalk();
      // Sin malla todavía, la arma `joined` al tener los servidores ICE.
      if (this.mesh) this.buildMesh(redo);
      else this.offerTo = redo;
      return this.refresh();
    }
    for (const id of redo) void this.mesh.redo(id);
    this.talk?.announce();
    this.refresh();
  }

  /** El navegador cortó el micrófono fuera de la pestaña. */
  private micEnded(): boolean {
    return this.stream?.getAudioTracks().some((track) => track.readyState === "ended") ?? false;
  }

  private async recoverMic(): Promise<void> {
    const stream = await requestMic();
    if (this.done) stream?.getTracks().forEach((track) => track.stop());
    else if (stream) this.useStream(stream);
  }

  private showAway(): void {
    showNotice(this.app, { kind: "away" }, this.ui.t);
  }

  private refresh(): void {
    if (this.done) return;
    this.diag.state();
    if (this.session.state.reconnecting) this.share?.clear();
    this.share?.setSpeaking(this.someoneSpeaking());
    const phase = this.session.state.phase;
    if (phase.kind === "connecting" || phase.kind === "joined") this.screen.update(this.model());
    else this.end(phase);
  }

  private model(): RoomModel {
    const st = this.session.state;
    return {
      joined: st.phase.kind === "joined",
      selfId: st.peerId,
      selfName: this.name,
      roomName: st.roomName ?? this.invite.roomName ?? this.ui.t.aFrecu,
      note: st.note ?? this.invite.note,
      participants: st.participants,
      reconnecting: st.reconnecting,
      links: this.links,
      talk: this.talk?.state ?? null,
      keyboard: matchMedia("(hover: hover) and (pointer: fine)").matches,
      micBlocked: this.micBlocked,
      event: this.messages?.event ?? null,
      share: this.share?.state ?? null,
      sos: this.messages?.alerts[0] ?? null,
    };
  }

  /** Suelta el micrófono, los enlaces y el audio, y avisa a dónde llegó. */
  private end(phase: Phase): void {
    this.done = true;
    this.iceServers.stop();
    this.early.clear();
    this.diag.stop(phase);
    diag.flush();
    this.tab.stop();
    this.talk?.dispose();
    this.mesh?.closeAll();
    this.messages?.dispose();
    this.share?.close();
    this.sharedOut.clear();
    this.stream?.getTracks().forEach((track) => track.stop());
    this.audio.clear();
    this.screen.destroy();
    this.relayTag?.remove();
    this.ui.onEnd(phase, this.session.state.note ?? this.invite.note);
  }
}

function createMicAudioContext(): MicAudioContextLike | null {
  const Ctx = window.AudioContext ?? (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
  if (!Ctx) return null;
  const ctx = new Ctx();
  return {
    get state() {
      return ctx.state;
    },
    resume: () => ctx.resume(),
    close: () => ctx.close(),
    createAnalyser: () => ctx.createAnalyser(),
    createMediaStreamSource: (stream) => ctx.createMediaStreamSource(stream as MediaStream),
  };
}

/** Vibra si el navegador puede (Safari no). */
function vibrate(pattern: readonly number[]): void {
  try {
    navigator.vibrate?.([...pattern]);
  } catch {
    // Sin permiso para vibrar (p. ej. sin un toque previo): solo se ve.
  }
}

/** La pestaña del navegador: visibilidad y Wake Lock de pantalla, si lo tiene. */
function browserPage(): PageLike {
  const wakeLock = "wakeLock" in navigator ? navigator.wakeLock : undefined;
  return {
    hidden: () => document.visibilityState === "hidden",
    onVisibility: (fn) => {
      document.addEventListener("visibilitychange", fn);
      return () => document.removeEventListener("visibilitychange", fn);
    },
    requestWakeLock: wakeLock ? () => wakeLock.request("screen") : undefined,
  };
}

function localStore(): StorageLike | null {
  try {
    return window.localStorage;
  } catch {
    return null;
  }
}

/**
 * Las voces de la frecu: un `<audio playsinline>` por persona, fuera de la
 * vista. Se crean y arrancan en el toque de «Entrar» (Safari no reproduce
 * sin un gesto); los que no suenan se reintentan con un toque en la sala.
 */
export class AudioOut {
  private static instance: AudioOut | null = null;
  private readonly box: HTMLElement;
  private readonly spare: HTMLAudioElement[] = [];
  private readonly used = new Map<string, HTMLAudioElement>();
  private readonly stalled = new Set<HTMLAudioElement>();

  static shared(): AudioOut {
    AudioOut.instance ??= new AudioOut();
    return AudioOut.instance;
  }

  private constructor() {
    this.box = document.createElement("div");
    this.box.hidden = true;
    document.body.appendChild(this.box);
  }

  /** En el gesto: deja listos los `<audio>` para las 5 personas posibles y el del audio compartido. */
  unlock(): void {
    SharedAudioOut.shared().unlock();
    while (this.spare.length + this.used.size < 5) {
      const el = document.createElement("audio");
      el.autoplay = true;
      el.setAttribute("playsinline", "");
      this.box.appendChild(el);
      el.play().catch(() => undefined);
      this.spare.push(el);
    }
  }

  attach(peerId: string, stream: MediaStream): void {
    const el = this.used.get(peerId) ?? this.spare.pop() ?? this.create();
    this.used.set(peerId, el);
    if (el.srcObject !== stream) el.srcObject = stream;
    el.play().catch(() => this.stalled.add(el));
  }

  retry(): void {
    for (const el of this.stalled) {
      this.stalled.delete(el);
      el.play().catch(() => this.stalled.add(el));
    }
  }

  remove(peerId: string): void {
    const el = this.used.get(peerId);
    if (!el) return;
    this.used.delete(peerId);
    this.stalled.delete(el);
    el.srcObject = null;
    this.spare.push(el);
  }

  clear(): void {
    for (const id of [...this.used.keys()]) this.remove(id);
  }

  private create(): HTMLAudioElement {
    const el = document.createElement("audio");
    el.autoplay = true;
    el.setAttribute("playsinline", "");
    this.box.appendChild(el);
    return el;
  }
}

/**
 * Textos del invitado web en español (base, como la app) e inglés.
 * Los que ya existen en la app salen de sus claves de slang
 * (`lib/i18n/strings*.i18n.json`).
 */

import type { QuickKind } from "./protocol";

export type Lang = "es" | "en";

const es = {
  pageTitle: "Frecu · Te invitaron a una frecu",
  /** slang: room.header.internetTag */
  internet: "Por internet",
  soundsIn: "La frecu suena en",
  invitedTo: "Te invitaron a",
  aFrecu: "una frecu",
  /** slang: settings.editName.title */
  nameLabel: "Tu nombre",
  namePlaceholder: "Cómo te verá tu grupo",
  nameHelp: "Lo recordamos en este navegador.",
  enter: "Entrar a la frecu",
  openApp: "¿Tienes Frecu? Abrir en la app",
  footer: "Sin instalar nada · tu voz viaja cifrada",
  footerError: "Frecu · voz de grupo",
  missingCode: "Al enlace le falta el código de la frecu.",
  missingCodeBody: "Pídele al anfitrión que te lo comparta otra vez.",
  browserTitle: "Este navegador no deja usar el micrófono.",
  browserBody: "Abre el enlace en Chrome o Safari.",
  copyLink: "Copiar enlace",
  copied: "Enlace copiado",

  /* Rechazos del anfitrión (prototipo invitado-web.js) */
  codeTitle: "El código del enlace no coincide.",
  codeBody: "Pídele al anfitrión que te lo comparta otra vez.",
  openAppFrecu: "Abrir en la app Frecu",
  fullTitle: "La frecu está llena.",
  fullBody: "Ya hay 6 personas. Cuando alguien salga podrás entrar.",
  versionTitle: "Esta página quedó desactualizada.",
  versionBody: "Recárgala para entrar.",
  reload: "Recargar la página",
  retry: "Intentar de nuevo",

  /* Sala (slang: room.talk.*, room.mesh.*, room.header.*) */
  islandOnline: (n: number) => `En línea · ${n}/6`,
  islandOpen: (n: number) => `Micrófono abierto · ${n}/6`,
  islandMuted: (n: number) => `Silenciado · ${n}/6`,
  islandOnAir: "Al aire",
  islandReceiving: (name: string) => `${name} · hablando`,
  islandConnecting: "Conectando…",
  islandListenOnly: (n: number) => `Solo escuchas · ${n}/6`,
  you: "Tú",
  host: "Anfitrión",
  hostedBy: (name: string) => `Anfitrión · ${name}`,
  onAir: "Al aire",
  speaking: "Hablando",
  muted: "Silenciado",
  connecting: "Conectando",
  reconnecting: "Reconectando",
  noAudio: "Sin audio",
  browser: "Navegador",
  free: "Libre",
  modePtt: "PTT",
  modeOpen: "Abierto",
  talk: "Hablar",
  coreHold: "Mantén",
  coreOnAir: "Al aire",
  coreOpen: "Abierto",
  coreSilence: "Silencio",
  coreStandby: "En espera",
  coreNoMic: "Sin micrófono",
  hintIdle: "Mantén para hablar",
  hintIdleKeys: "Mantén para hablar · o la barra espaciadora",
  hintReceiving: (name: string) => `${name} está hablando · puedes responder`,
  hintOnAir: "Suelta para escuchar",
  hintOpen: "Toca para silenciarte",
  hintMuted: "Toca para activar tu micrófono",
  hintConnecting: "Conectando con el anfitrión…",
  hintNoMic: "Toca para permitir el micrófono y hablar",
  hintMicBlocked: "El navegador bloqueó el micrófono. Permítelo en los ajustes del sitio.",
  leave: "Salir",
  leaveTitle: "¿Salir de la frecu?",
  leaveBody: "Podrás volver a unirte con el código de acceso.",
  leaveConfirm: "Salir de la frecu",
  cancel: "Cancelar",

  /* Avisos de la pestaña */
  tabTipTitle: "Deja esta pestaña abierta.",
  tabTipBody: "La pantalla se queda encendida mientras estés en la frecu.",
  awayTitle: "Estuviste fuera de la pestaña.",
  awayBody: "Mientras tanto no te oyeron ni oíste a tu grupo.",
  awayApp: "Con la app sigues con la pantalla apagada",
  dismiss: "Cerrar aviso",

  /* Fuera del aire y fin (slang: room.closure.*) */
  offAirKicker: "Fuera del aire",
  noteOffAir: (note: string) => `${note} · fuera del aire`,
  offAirTitle: "Esta frecu no está al aire",
  offAirBody: "Puede que el anfitrión la haya cerrado o que aún no la abra. Si te pasó el enlace hace poco, prueba en un momento.",
  endedTitle: "Fin de la transmisión",
  endedBody: "El anfitrión cerró la frecu. Con la app también puedes abrir las tuyas y hablar con la pantalla apagada.",
  duration: "Duración",
  people: "Personas",
  note: "Nota",
  download: "Descargar Frecu",
  close: "Cerrar",

  /* Mensajes rápidos y SOS (slang: messages.*) */
  messages: "Mensajes",
  quickKicker: "Para toda la frecu",
  quickTitle: "Mensajes rápidos",
  quickBody: "Llegan al instante y vibran, aunque tengan la pantalla apagada.",
  quick: {
    behind: "Me quedé atrás",
    stop: "Parada en la próxima",
    fuel: "Necesito combustible",
    ok: "Todo bien",
    onMyWay: "Voy en camino",
    sos: "SOS",
  } as Record<QuickKind, string>,
  sent: (text: string) => `Enviado · ${text}`,
  received: (name: string, text: string) => `${name} · ${text}`,
  sosKicker: "SOS",
  sosTitle: (name: string) => `${name} necesita ayuda`,
  sosBody: "Avisa al grupo si vas hacia allá. La alarma sigue hasta que la atiendas.",
  sosOnMyWay: "Voy en camino",
  sosDismiss: "Entendido",

  /* Audio compartido (slang: shareAudio.*) */
  shareStarted: (name: string) => `${name} empezó a compartir audio`,
  shareIsland: (name: string) => `${name} comparte audio`,
  shareMesh: "Comparte audio",
  stripTheirs: (name: string) => `Audio de ${name}`,
  stripVolume: (name: string) => `Volumen del audio de ${name}`,
  stripMute: "Silenciar",
  stripUnmute: "Activar",

  /* «Compartir enlace» (slang: room.sheets.invite.internet.share) */
  shareLink: "Compartir enlace",
  linkFailed: "No se pudo copiar el enlace",
  /** El texto de la app al compartir el enlace corto (slang: room.sheets.invite.internet.shareText). */
  shareText: (name: string, link: string) => `Únete a mi frecu «${name}» en Frecu: ${link}`,
};

export type Strings = typeof es;

const en: Strings = {
  pageTitle: "Frecu · You're invited to a frecu",
  internet: "Over the internet",
  soundsIn: "The frecu sounds in",
  invitedTo: "You're invited to",
  aFrecu: "a frecu",
  nameLabel: "Your name",
  namePlaceholder: "How your group will see you",
  nameHelp: "We'll remember it in this browser.",
  enter: "Join the frecu",
  openApp: "Have Frecu? Open in the app",
  footer: "Nothing to install · your voice travels encrypted",
  footerError: "Frecu · group voice",
  missingCode: "The link is missing the frecu's code.",
  missingCodeBody: "Ask the host to share it with you again.",
  browserTitle: "This browser can't use the microphone.",
  browserBody: "Open the link in Chrome or Safari.",
  copyLink: "Copy link",
  copied: "Link copied",

  codeTitle: "The link's code doesn't match.",
  codeBody: "Ask the host to share it with you again.",
  openAppFrecu: "Open in the Frecu app",
  fullTitle: "The frecu is full.",
  fullBody: "There are already 6 people. You can join when someone leaves.",
  versionTitle: "This page is out of date.",
  versionBody: "Reload it to join.",
  reload: "Reload the page",
  retry: "Try again",

  islandOnline: (n: number) => `Online · ${n}/6`,
  islandOpen: (n: number) => `Open mic · ${n}/6`,
  islandMuted: (n: number) => `Muted · ${n}/6`,
  islandOnAir: "On air",
  islandReceiving: (name: string) => `${name} · talking`,
  islandConnecting: "Connecting…",
  islandListenOnly: (n: number) => `Listening only · ${n}/6`,
  you: "You",
  host: "Host",
  hostedBy: (name: string) => `Host · ${name}`,
  onAir: "On air",
  speaking: "Speaking",
  muted: "Muted",
  connecting: "Connecting",
  reconnecting: "Reconnecting",
  noAudio: "No audio",
  browser: "Browser",
  free: "Free",
  modePtt: "PTT",
  modeOpen: "Open",
  talk: "Talk",
  coreHold: "Hold",
  coreOnAir: "On air",
  coreOpen: "Open",
  coreSilence: "Muted",
  coreStandby: "Standby",
  coreNoMic: "No mic",
  hintIdle: "Hold to talk",
  hintIdleKeys: "Hold to talk · or the space bar",
  hintReceiving: (name: string) => `${name} is talking · you can reply`,
  hintOnAir: "Release to listen",
  hintOpen: "Tap to mute yourself",
  hintMuted: "Tap to turn on your microphone",
  hintConnecting: "Connecting to the host…",
  hintNoMic: "Tap to allow the microphone and talk",
  hintMicBlocked: "The browser blocked the microphone. Allow it in the site settings.",
  leave: "Leave",
  leaveTitle: "Leave the frecu?",
  leaveBody: "You can join again with the access code.",
  leaveConfirm: "Leave the frecu",
  cancel: "Cancel",

  tabTipTitle: "Keep this tab open.",
  tabTipBody: "The screen stays on while you're in the frecu.",
  awayTitle: "You were away from this tab.",
  awayBody: "Meanwhile nobody heard you and you didn't hear your group.",
  awayApp: "With the app you keep going with the screen off",
  dismiss: "Dismiss",

  offAirKicker: "Off the air",
  noteOffAir: (note: string) => `${note} · off the air`,
  offAirTitle: "This frecu is not on the air",
  offAirBody: "The host may have closed it or not opened it yet. If they sent you the link recently, try again in a moment.",
  endedTitle: "End of transmission",
  endedBody: "The host closed the frecu. With the app you can also open your own and talk with the screen off.",
  duration: "Duration",
  people: "People",
  note: "Note",
  download: "Download Frecu",
  close: "Close",

  messages: "Messages",
  quickKicker: "For the whole frecu",
  quickTitle: "Quick messages",
  quickBody: "They arrive instantly and vibrate, even with the screen off.",
  quick: {
    behind: "I fell behind",
    stop: "Stop at the next one",
    fuel: "I need fuel",
    ok: "All good",
    onMyWay: "On my way",
    sos: "SOS",
  },
  sent: (text: string) => `Sent · ${text}`,
  received: (name: string, text: string) => `${name} · ${text}`,
  sosKicker: "SOS",
  sosTitle: (name: string) => `${name} needs help`,
  sosBody: "Tell the group if you're heading there. The alarm continues until you answer.",
  sosOnMyWay: "On my way",
  sosDismiss: "Got it",

  shareStarted: (name: string) => `${name} started sharing audio`,
  shareIsland: (name: string) => `${name} is sharing audio`,
  shareMesh: "Sharing audio",
  stripTheirs: (name: string) => `${name}'s audio`,
  stripVolume: (name: string) => `Volume of ${name}'s audio`,
  stripMute: "Mute",
  stripUnmute: "Unmute",

  shareLink: "Share link",
  linkFailed: "Couldn't copy the link",
  shareText: (name: string, link: string) => `Join my frecu “${name}” on Frecu: ${link}`,
};

export const STRINGS: Record<Lang, Strings> = { es, en };

/**
 * El primer idioma del navegador que sea español o inglés; si no hay
 * ninguno, español, el idioma base de la app.
 */
export function pickLang(languages: readonly string[]): Lang {
  for (const l of languages) {
    const base = l.toLowerCase().split("-")[0];
    if (base === "es" || base === "en") return base;
  }
  return "es";
}

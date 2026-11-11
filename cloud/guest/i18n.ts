/**
 * Textos del invitado web en español (base, como la app) e inglés.
 * Los que ya existen en la app salen de sus claves de slang
 * (`lib/i18n/strings*.i18n.json`).
 */

export type Lang = "es" | "en";

const es = {
  pageTitle: "Frecu · Te invitaron a una frecu",
  brand: "Frecu",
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
};

export type Strings = typeof es;

const en: Strings = {
  pageTitle: "Frecu · You're invited to a frecu",
  brand: "Frecu",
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

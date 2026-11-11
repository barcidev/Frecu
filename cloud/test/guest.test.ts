import { describe, expect, it } from "vitest";
import { STRINGS, pickLang } from "../guest/i18n";
import {
  NAME_KEY,
  NAME_MAX,
  appLink,
  esc,
  loadName,
  noteFromSemitone,
  parseInvite,
  saveName,
  supportsVoice,
  type StorageLike,
} from "../guest/invite";

const ID = "0123456789abcdef0123456789abcdef";

/** Almacenamiento en memoria, como `localStorage`. */
function memoryStorage(): StorageLike & { data: Map<string, string> } {
  const data = new Map<string, string>();
  return {
    data,
    getItem: (k) => data.get(k) ?? null,
    setItem: (k, v) => {
      data.set(k, v);
    },
  };
}

/** Almacenamiento que lanza, como Safari en privado o con el sitio bloqueado. */
const brokenStorage: StorageLike = {
  getItem: () => {
    throw new Error("SecurityError");
  },
  setItem: () => {
    throw new Error("QuotaExceededError");
  },
};

describe("AC1: enlace de la invitación", () => {
  it("AC1: lee id, código, nota y nombre de la frecu del fragmento", () => {
    const inv = parseInvite(`/j/${ID}`, "#c=4827&n=7&name=Ruta%20del%20domingo");
    expect(inv).toEqual({
      id: ID,
      code: "4827",
      note: 7,
      roomName: "Ruta del domingo",
    });
  });

  it("AC1: la nota y el nombre son opcionales", () => {
    expect(parseInvite(`/j/${ID}`, "#c=4827")).toEqual({ id: ID, code: "4827" });
  });

  it("AC1: ignora una nota fuera de 0–23 o que no es un entero", () => {
    for (const n of ["24", "-1", "x", "1.5", ""]) {
      const inv = parseInvite(`/j/${ID}`, `#c=4827&n=${n}`);
      expect(inv).toEqual({ id: ID, code: "4827" });
    }
  });

  it("AC1: ignora un nombre de frecu vacío", () => {
    expect(parseInvite(`/j/${ID}`, "#c=4827&name=%20%20")).toEqual({
      id: ID,
      code: "4827",
    });
  });

  it("AC1: el enlace a la app lleva x, c y, si vienen, n y name", () => {
    expect(appLink({ id: ID, code: "4827" })).toBe(
      `frecu://join?x=${ID}&c=4827`,
    );
    const link = appLink({ id: ID, code: "4827", note: 7, roomName: "Ruta & co" });
    const url = new URL(link);
    expect(url.protocol).toBe("frecu:");
    expect(link.startsWith("frecu://join?")).toBe(true);
    expect(url.searchParams.get("x")).toBe(ID);
    expect(url.searchParams.get("c")).toBe("4827");
    expect(url.searchParams.get("n")).toBe("7");
    expect(url.searchParams.get("name")).toBe("Ruta & co");
  });

  it("AC1: la nota sale del semitono como RoomNote, con nombre según el idioma", () => {
    // Do4: 261,6 Hz, a las 12 del círculo de quintas.
    expect(noteFromSemitone(0, "es")).toMatchObject({ name: "Do", oct: 4, hour: 0 });
    expect(noteFromSemitone(0, "es").hz).toBeCloseTo(261.63, 1);
    // Sol4: una quinta arriba, a la 1.
    expect(noteFromSemitone(7, "es")).toMatchObject({ name: "Sol", oct: 4, hour: 1 });
    // La4 = 440 Hz, a las 3.
    expect(noteFromSemitone(9, "en")).toMatchObject({ name: "A", oct: 4, hour: 3 });
    expect(noteFromSemitone(9, "en").hz).toBeCloseTo(440, 5);
    // Re♭5: octava 5, a las 7 de la tarde (19).
    expect(noteFromSemitone(13, "es")).toMatchObject({ name: "Re♭", oct: 5, hour: 19 });
    expect(noteFromSemitone(13, "en")).toMatchObject({ name: "D♭", oct: 5 });
  });

  it("AC1: el nombre recordado se lee y se guarda recortado a 20", () => {
    const s = memoryStorage();
    expect(loadName(s)).toBe("");
    saveName(s, "  Jorge  ");
    expect(s.data.get(NAME_KEY)).toBe("Jorge");
    expect(loadName(s)).toBe("Jorge");
    saveName(s, "x".repeat(30));
    expect(loadName(s)).toHaveLength(NAME_MAX);
    expect(NAME_MAX).toBe(20);
  });

  it("AC1: si el navegador no deja guardar, no lanza", () => {
    expect(loadName(brokenStorage)).toBe("");
    expect(() => saveName(brokenStorage, "Jorge")).not.toThrow();
    expect(loadName(null)).toBe("");
    expect(() => saveName(null, "Jorge")).not.toThrow();
  });

  it("AC1: escapa el texto que viene del enlace antes de ponerlo en el HTML", () => {
    expect(esc(`<img src=x onerror="a('b')">&`)).toBe(
      "&lt;img src=x onerror=&quot;a(&#39;b&#39;)&quot;&gt;&amp;",
    );
  });

  it("AC1: elige español o inglés según el navegador", () => {
    expect(pickLang(["es-CO", "en"])).toBe("es");
    expect(pickLang(["en-US", "es"])).toBe("en");
    expect(pickLang(["fr-FR", "en-GB"])).toBe("en");
    expect(pickLang(["fr-FR", "de"])).toBe("es");
    expect(pickLang([])).toBe("es");
  });

  it("AC1: los textos en español e inglés tienen las mismas claves", () => {
    expect(Object.keys(STRINGS.en).sort()).toEqual(Object.keys(STRINGS.es).sort());
    expect(STRINGS.es.internet).toBe("Por internet");
    expect(STRINGS.en.internet).toBe("Over the internet");
    expect(STRINGS.es.nameLabel).toBe("Tu nombre");
    expect(STRINGS.es.enter).toBe("Entrar a la frecu");
    expect(STRINGS.es.openApp).toBe("¿Tienes Frecu? Abrir en la app");
    expect(STRINGS.es.nameHelp).toBe("Lo recordamos en este navegador.");
  });
});

describe("AC2: avisos de la invitación", () => {
  it("AC2: sin código el enlace es inválido", () => {
    expect(parseInvite(`/j/${ID}`, "")).toEqual({ error: "missingCode" });
    expect(parseInvite(`/j/${ID}`, "#n=7&name=Ruta")).toEqual({ error: "missingCode" });
    expect(parseInvite(`/j/${ID}`, "#c=")).toEqual({ error: "missingCode" });
  });

  it("AC2: fuera de /j/<id> válido cuenta como enlace sin código", () => {
    expect(parseInvite("/invitado.html", "#c=4827")).toEqual({ error: "missingCode" });
    expect(parseInvite("/j/ABC", "#c=4827")).toEqual({ error: "missingCode" });
  });

  it("AC2: un navegador sin getUserMedia o sin RTCPeerConnection no sirve", () => {
    const gum = { getUserMedia: () => undefined };
    const pc = function RTCPeerConnection() {};
    expect(supportsVoice({ mediaDevices: gum, RTCPeerConnection: pc })).toBe(true);
    expect(supportsVoice({ mediaDevices: undefined, RTCPeerConnection: pc })).toBe(false);
    expect(supportsVoice({ mediaDevices: {}, RTCPeerConnection: pc })).toBe(false);
    expect(supportsVoice({ mediaDevices: gum, RTCPeerConnection: undefined })).toBe(false);
  });

  it("AC2: los textos de los avisos son los del prototipo", () => {
    expect(STRINGS.es.missingCode).toBe("Al enlace le falta el código de la frecu.");
    expect(STRINGS.es.browserTitle).toBe("Este navegador no deja usar el micrófono.");
    expect(STRINGS.es.browserBody).toBe("Abre el enlace en Chrome o Safari.");
    expect(STRINGS.es.copyLink).toBe("Copiar enlace");
    expect(STRINGS.es.copied).toBe("Enlace copiado");
  });
});

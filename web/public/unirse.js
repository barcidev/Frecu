/* ==========================================================================
   FRECU · /unirse — lleva al invitado web desde el enlace de la invitación.
   Todo pasa en el navegador: el código va en el fragmento (#c=…), que nunca
   llega a ningún servidor, tampoco a este.
   ========================================================================== */

/** Donde vive el invitado web (Worker de la épica «Invitado web»). */
export const UNIRSE_BASE = 'https://join.frecu.app';

export const MENSAJES = {
  vacio: 'Pega primero el enlace de la invitación.',
  'no-es-invitacion': 'Ese enlace no es una invitación de Frecu.',
  'sin-codigo': 'Al enlace le falta el código de la frecu.',
  'solo-red-local': 'Esta frecu es solo de la red local: únete desde la app Frecu.',
};

/** Los mismos errores, dichos desde el escáner: lo que se leyó es un QR. */
export const MENSAJES_QR = {
  ...MENSAJES,
  'no-es-invitacion': 'Ese QR no es una invitación de Frecu.',
  'sin-codigo': 'A ese QR le falta el código de la frecu.',
};

const RUTA = /^\/j\/([0-9a-f]{32})\/?$/;
const ID_INTERNET = /^[0-9a-f]{32}$/;
/** Alias del enlace corto: 6 caracteres sin 0, O, 1, I ni L (en minúsculas también). */
const ALIAS = '[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{6}';
const RUTA_ALIAS = new RegExp(`^\\/(${ALIAS})\\/?$`, 'i');
const ALIAS_SUELTO = new RegExp(`^(${ALIAS})(?:#(.*))?$`, 'is');

/**
 * Lee el enlace de una invitación (`https://<host>/j/<id>#c=<código>&…`), el
 * enlace corto (`join.frecu.app/<alias>#<código>`), el alias suelto
 * (`<alias>#<código>`) o el QR de la app (`frecu://join?…&c=<código>&x=<id>`,
 * ver `BuildInviteQr`).
 * Devuelve `{ ok: true, destino }` con el enlace en UNIRSE_BASE, o
 * `{ ok: false, error }` con `vacio`, `no-es-invitacion`, `sin-codigo` o
 * `solo-red-local` (un QR de la app sin id de internet).
 */
export function leerInvitacion(texto) {
  const s = String(texto ?? '').trim();
  if (!s) return { ok: false, error: 'vacio' };
  if (/^frecu:/i.test(s)) return leerQrDeLaApp(s);
  const suelto = ALIAS_SUELTO.exec(s);
  return suelto ? destinoCorto(suelto[1], suelto[2] ?? '') : leerEnlace(s);
}

const NO_ES = { ok: false, error: 'no-es-invitacion' };

/** `URL` del texto, o `null` si no lo es. */
function comoUrl(s) {
  try { return new URL(s); } catch (e) { return null; }
}

/**
 * Enlace https `/j/<id>#c=…` (el fragmento pasa tal cual) o enlace corto
 * `/<alias>#<código>`.
 */
function leerEnlace(s) {
  const url = comoUrl(/^[a-z][a-z0-9+.-]*:\/\//i.test(s) ? s : `https://${s}`);
  const ruta = url && ['https:', 'http:'].includes(url.protocol) ? url.pathname : null;
  const i = s.indexOf('#');
  const fragmento = i < 0 ? '' : s.slice(i + 1);
  const corto = ruta === null ? null : RUTA_ALIAS.exec(ruta);
  if (corto) return destinoCorto(corto[1], fragmento);
  const m = ruta === null ? null : RUTA.exec(ruta);
  if (!m) return NO_ES;
  if (!new URLSearchParams(fragmento).get('c')) return { ok: false, error: 'sin-codigo' };
  return { ok: true, destino: `${UNIRSE_BASE}/j/${m[1]}#${fragmento}` };
}

/**
 * `https://join.frecu.app/<ALIAS>#<código>`. El código son los dígitos del
 * fragmento (`#4827`) o su `c` (`#c=4827`).
 */
function destinoCorto(alias, fragmento) {
  const codigo = /^\d+$/.test(fragmento) ? fragmento : new URLSearchParams(fragmento).get('c') ?? '';
  if (!/^\d+$/.test(codigo)) return { ok: false, error: 'sin-codigo' };
  return { ok: true, destino: `${UNIRSE_BASE}/${alias.toUpperCase()}#${codigo}` };
}

/**
 * `frecu://join?…` → destino por internet con `c`, `n` y `name`, como el
 * enlace que comparte la app (`inviteLink`). `h`, `p`, `r`, `ws` y `wk` son de
 * la red local (`wk` es la clave del Wi-Fi) y no salen de aquí.
 */
function leerQrDeLaApp(s) {
  const url = /^frecu:\/\/join([?#/]|$)/i.test(s) ? comoUrl(s) : null;
  if (!url) return NO_ES;
  const q = url.searchParams;
  const x = q.get('x');
  if (!x) return { ok: false, error: 'solo-red-local' };
  if (!ID_INTERNET.test(x)) return NO_ES;
  if (!q.get('c')) return { ok: false, error: 'sin-codigo' };
  return { ok: true, destino: `${UNIRSE_BASE}/j/${x}#${fragmentoDeLaApp(q)}` };
}

/** `c`, `n` y `name` (recortado), codificados; los vacíos no viajan. */
function fragmentoDeLaApp(q) {
  return [['c', q.get('c')], ['n', q.get('n')], ['name', String(q.get('name') ?? '').trim()]]
    .filter(([, v]) => v)
    .map(([k, v]) => `${k}=${encodeURIComponent(v)}`)
    .join('&');
}

/** Nombres de solfeo de `RoomNote` (0 = Do … 11 = Si). */
const NOTAS = ['Do', 'Re♭', 'Re', 'Mi♭', 'Mi', 'Fa', 'Fa♯', 'Sol', 'La♭', 'La', 'Si♭', 'Si'];

/**
 * Nombre y nota de la frecu, sacados del fragmento de un destino, para la
 * tarjeta del escáner. La nota es el semitono `n` desde Do4 (0–23): «La4».
 */
export function resumenFrecu(destino) {
  const s = String(destino ?? '');
  const i = s.indexOf('#');
  const q = new URLSearchParams(i < 0 ? '' : s.slice(i + 1));
  const nombre = (q.get('name') ?? '').trim();
  const n = q.get('n') ?? '';
  const semitono = /^\d{1,2}$/.test(n) ? Number(n) : -1;
  const nota = semitono >= 0 && semitono < 24 ? `${NOTAS[semitono % 12]}${4 + Math.floor(semitono / 12)}` : '';
  return { nombre, nota };
}

/* ---------- Página ---------- */
const ALERTA = '<svg class="ic s18" viewBox="0 0 24 24" aria-hidden="true"><path d="M12 3.5 2.8 19.5h18.4L12 3.5z" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round"/><path d="M12 10v4.2" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/><circle cx="12" cy="16.9" r="1.1" fill="currentColor"/></svg>';

function montar() {
  const form = document.querySelector('[data-unirse]');
  if (!form) return;
  const campo = form.querySelector('input');
  const caja = form.querySelector('.field');
  const aviso = document.querySelector('[data-aviso]');
  const pegar = form.querySelector('[data-pegar]');

  const limpiar = () => { aviso.textContent = ''; caja.classList.remove('error'); };
  const mostrar = (error) => {
    aviso.innerHTML = `<div class="banner alert">${ALERTA}<div></div><span></span></div>`;
    aviso.querySelector('.banner > div').textContent = MENSAJES[error];
    caja.classList.remove('error'); void caja.offsetWidth; caja.classList.add('error');
    campo.focus();
  };
  const entrar = () => {
    const r = leerInvitacion(campo.value);
    if (r.ok) { limpiar(); location.assign(r.destino); } else mostrar(r.error);
  };

  form.addEventListener('submit', (e) => { e.preventDefault(); entrar(); });
  campo.addEventListener('input', limpiar);
  montarEscaneo(form, campo, limpiar);

  // «Pegar» solo si el navegador deja leer el portapapeles; si lo niega, no pasa nada.
  if (pegar && navigator.clipboard && typeof navigator.clipboard.readText === 'function') {
    pegar.hidden = false;
    pegar.addEventListener('click', async () => {
      try {
        const t = await navigator.clipboard.readText();
        if (t && t.trim()) { campo.value = t.trim(); limpiar(); entrar(); } else campo.focus();
      } catch (e) { campo.focus(); }
    });
  }
}

/**
 * «Escanear QR» es la acción principal: con JavaScript aparece sobre el campo,
 * que pasa a «Entrar» secundario. El escáner (`escaner.js`) se carga al tocarlo.
 */
function montarEscaneo(form, campo, limpiar) {
  const bloque = document.querySelector('[data-escaneo]');
  if (!bloque) return;
  const boton = bloque.querySelector('[data-escanear]');
  bloque.hidden = false;
  form.querySelector('[data-entrar-enlace]').classList.replace('btn-primary', 'btn-secondary');
  boton.addEventListener('click', async () => {
    limpiar();
    const { abrirEscaner } = await import('./escaner.js');
    abrirEscaner({
      alEntrar: (destino) => location.assign(destino),
      alCerrar: (motivo) => (motivo === 'pegar' ? campo : boton).focus(),
    });
  });
}

if (typeof document !== 'undefined') {
  document.readyState === 'loading' ? document.addEventListener('DOMContentLoaded', montar) : montar();
}

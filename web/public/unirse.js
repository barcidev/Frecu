/* ==========================================================================
   FRECU · /unirse — lleva al invitado web desde el enlace de la invitación.
   Todo pasa en el navegador: el código va en el fragmento (#c=…), que nunca
   llega a ningún servidor, tampoco a este.
   ========================================================================== */

/** Donde vive el invitado web (Worker de la épica «Invitado web»). */
export const UNIRSE_BASE = 'https://unirse.frecu.app';

export const MENSAJES = {
  vacio: 'Pega primero el enlace de la invitación.',
  'no-es-invitacion': 'Ese enlace no es una invitación de Frecu.',
  'sin-codigo': 'Al enlace le falta el código de la frecu.',
};

const RUTA = /^\/j\/([0-9a-f]{32})\/?$/;

/**
 * Lee el enlace de una invitación (`https://<host>/j/<id>#c=<código>&…`).
 * Devuelve `{ ok: true, destino }` con el enlace en UNIRSE_BASE y el fragmento
 * tal cual, o `{ ok: false, error }` con `vacio`, `no-es-invitacion` o `sin-codigo`.
 */
export function leerInvitacion(texto) {
  const s = String(texto ?? '').trim();
  if (!s) return { ok: false, error: 'vacio' };
  let url = null;
  try { url = new URL(/^[a-z][a-z0-9+.-]*:\/\//i.test(s) ? s : `https://${s}`); } catch (e) { /* no es una URL */ }
  if (!url || !['https:', 'http:'].includes(url.protocol)) return { ok: false, error: 'no-es-invitacion' };
  const m = RUTA.exec(url.pathname);
  if (!m) return { ok: false, error: 'no-es-invitacion' };
  const i = s.indexOf('#');
  const fragmento = i < 0 ? '' : s.slice(i + 1);
  if (!new URLSearchParams(fragmento).get('c')) return { ok: false, error: 'sin-codigo' };
  return { ok: true, destino: `${UNIRSE_BASE}/j/${m[1]}#${fragmento}` };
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

if (typeof document !== 'undefined') {
  document.readyState === 'loading' ? document.addEventListener('DOMContentLoaded', montar) : montar();
}

/* ==========================================================================
   FRECU · /unirse — escáner del QR de la invitación, el de la app (retícula,
   haz y tarjeta «Frecu encontrada») sobre la cámara trasera. La imagen se lee
   en el navegador y no se guarda ni se envía: ni el video ni los cuadros
   salen de esta página.
   ========================================================================== */
import { leerInvitacion, MENSAJES_QR, resumenFrecu } from './unirse.js';

/** Lado mayor del cuadro que se decodifica: basta para leer el QR sin calentar el teléfono. */
export const LADO_MAX = 640;
/** Pausa entre lecturas (~9 por segundo). */
export const PAUSA_MS = 110;
export const RUTA_JSQR = '/vendor-qr/jsQR.js';

export const TEXTOS = {
  guia: 'Apunta al QR que muestra el anfitrión en su teléfono.',
  sinCamara: 'No pudimos abrir la cámara. Revisa el permiso o pega el enlace.',
  encontrada: 'Frecu encontrada · por internet',
  sinNombre: 'Frecu sin nombre',
  navegador: 'Entras desde el navegador',
};

/** Medidas del cuadro reducido: el lado mayor a `max` como mucho, sin agrandar. */
export function medidasReducidas(ancho, alto, max = LADO_MAX) {
  const k = Math.min(1, max / Math.max(ancho, alto, 1));
  return { ancho: Math.max(1, Math.round(ancho * k)), alto: Math.max(1, Math.round(alto * k)) };
}

/**
 * Elige el lector: `BarcodeDetector` con `qr_code` si el navegador lo trae; si
 * no, jsQR (`cargarJsQR`). Devuelve `async (canvas, ctx) => texto | null`, o
 * `null` si no hay ninguno.
 */
export async function elegirLector({ BarcodeDetector, cargarJsQR }) {
  const nativo = await lectorNativo(BarcodeDetector);
  if (nativo) return nativo;
  const jsQR = await cargarJsQR().catch(() => null);
  if (typeof jsQR !== 'function') return null;
  return async (canvas, ctx) => {
    const img = ctx.getImageData(0, 0, canvas.width, canvas.height);
    const r = jsQR(img.data, img.width, img.height, { inversionAttempts: 'dontInvert' });
    return r ? r.data : null;
  };
}

async function lectorNativo(BarcodeDetector) {
  if (typeof BarcodeDetector !== 'function') return null;
  try {
    const formatos = typeof BarcodeDetector.getSupportedFormats === 'function'
      ? await BarcodeDetector.getSupportedFormats() : ['qr_code'];
    if (!formatos.includes('qr_code')) return null;
    const detector = new BarcodeDetector({ formats: ['qr_code'] });
    return async (canvas) => {
      const [r] = await detector.detect(canvas);
      return r ? r.rawValue : null;
    };
  } catch (e) {
    return null;
  }
}

/** Carga jsQR del propio sitio solo cuando hace falta (un `<script>` 'self'). */
function cargarJsQR() {
  if (typeof window.jsQR === 'function') return Promise.resolve(window.jsQR);
  return new Promise((resolver, fallar) => {
    const s = document.createElement('script');
    s.src = RUTA_JSQR;
    s.async = true;
    s.onload = () => resolver(window.jsQR);
    s.onerror = () => fallar(new Error('jsQR no cargó'));
    document.head.appendChild(s);
  });
}

/* ---------- Vista ---------- */
const svg = (d, cls = '') => `<svg class="ic ${cls}" viewBox="0 0 24 24" aria-hidden="true">${d}</svg>`;
const ATRAS = svg('<path d="M14.5 5.5L8 12l6.5 6.5"/>');
const CHECK = svg('<path d="M5 12.5l4.5 4.5L19 7.5"/>', 's28');
const ALERTA = '<svg class="ic s18" viewBox="0 0 24 24" aria-hidden="true"><path d="M12 3.5 2.8 19.5h18.4L12 3.5z" stroke-width="1.8"/><path d="M12 10v4.2" stroke-width="1.8"/><circle cx="12" cy="16.9" r="1.1" fill="currentColor" stroke="none"/></svg>';

const PLANTILLA = `<video class="cam" playsinline muted autoplay></video>
  <div class="scan-top"><div class="appbar"><button class="ibtn" type="button" aria-label="Atrás" data-atras>${ATRAS}</button><span class="ttl"><b>Escanear invitación</b><span class="t-label-s c3">QR de la frecu</span></span><span class="lp-scan-hueco" aria-hidden="true"></span></div></div>
  <div class="reticle"><i class="cn a"></i><i class="cn b"></i><i class="cn c"></i><i class="cn d"></i><span class="beam"></span><span class="found"><i>${CHECK}</i></span></div>
  <div class="scan-bottom"><div class="lp-scan-aviso" data-aviso-qr role="alert"></div><p data-guia></p></div>`;

function crearVista() {
  const vista = document.createElement('section');
  vista.className = 'view v-scan lp-scan';
  vista.dataset.theme = 'dark';
  vista.setAttribute('role', 'dialog');
  vista.setAttribute('aria-modal', 'true');
  vista.setAttribute('aria-label', 'Escanear invitación');
  vista.innerHTML = PLANTILLA;
  vista.querySelector('[data-guia]').textContent = TEXTOS.guia;
  return vista;
}

function banner(texto) {
  const b = document.createElement('div');
  b.className = 'banner alert';
  b.innerHTML = `${ALERTA}<div></div><span></span>`;
  b.querySelector('div').textContent = texto;
  return b;
}

function tarjeta(destino) {
  const { nombre, nota } = resumenFrecu(destino);
  const t = document.createElement('div');
  t.className = 'scan-card';
  t.innerHTML = '<span><span class="t-label-s cs" data-k></span><b class="lp-scan-nombre" data-n></b><span class="t-label-s c3" data-s></span></span><button class="btn btn-primary btn-s" type="button" data-entrar><span class="lbl">Entrar</span></button>';
  t.querySelector('[data-k]').textContent = TEXTOS.encontrada;
  t.querySelector('[data-n]').textContent = nombre || TEXTOS.sinNombre;
  t.querySelector('[data-s]').textContent = nota ? `${nota} · ${TEXTOS.navegador}` : TEXTOS.navegador;
  return t;
}

/* ---------- Escáner ---------- */

/**
 * Abre el escáner a pantalla completa. `alEntrar(destino)` lleva a la frecu;
 * `alCerrar(motivo)` vuelve a la página (`'pegar'` si pidió pegar el enlace).
 * Devuelve `cerrar`.
 */
export function abrirEscaner({ alEntrar, alCerrar }) {
  const e = { vista: crearVista(), stream: null, lector: null, cerrado: false, ultimo: '', reloj: 0, motivo: '' };
  e.video = e.vista.querySelector('video');
  e.canvas = document.createElement('canvas');
  e.ctx = e.canvas.getContext('2d', { willReadFrequently: true });
  e.cerrar = () => cerrar(e, alCerrar);
  e.entrar = (destino) => { cerrar(e); alEntrar(destino); };
  e.alTecla = (ev) => { if (ev.key === 'Escape') e.cerrar(); };
  e.vista.querySelector('[data-atras]').addEventListener('click', e.cerrar);
  document.addEventListener('keydown', e.alTecla);
  window.addEventListener('pagehide', e.cerrar);
  document.documentElement.classList.add('lp-scan-abierto');
  document.body.appendChild(e.vista);
  e.vista.querySelector('[data-atras]').focus();
  arrancar(e);
  return e.cerrar;
}

async function arrancar(e) {
  const [stream, lector] = await Promise.all([
    abrirCamara(),
    elegirLector({ BarcodeDetector: window.BarcodeDetector, cargarJsQR }),
  ]);
  if (e.cerrado) return apagar(stream);
  if (!stream || !lector) return sinCamara(e, stream);
  e.stream = stream;
  e.lector = lector;
  e.video.srcObject = stream;
  e.video.play().catch(() => { /* autoplay con muted: el navegador lo deja */ });
  leer(e);
}

async function abrirCamara() {
  const md = navigator.mediaDevices;
  if (!window.isSecureContext || !md || typeof md.getUserMedia !== 'function') return null;
  try {
    return await md.getUserMedia({ video: { facingMode: 'environment' }, audio: false });
  } catch (err) {
    return null;
  }
}

function apagar(stream) {
  if (stream) stream.getTracks().forEach((t) => t.stop());
}

function sinCamara(e, stream) {
  apagar(stream);
  e.vista.classList.add('lp-scan-sin');
  const abajo = e.vista.querySelector('.scan-bottom');
  abajo.replaceChildren(banner(TEXTOS.sinCamara));
  const volver = document.createElement('button');
  volver.className = 'btn btn-secondary btn-s';
  volver.type = 'button';
  volver.innerHTML = '<span class="lbl">Pegar el enlace</span>';
  volver.addEventListener('click', () => { e.motivo = 'pegar'; e.cerrar(); });
  abajo.appendChild(volver);
}

/** Lee un cuadro reducido cada PAUSA_MS hasta dar con una invitación. */
async function leer(e) {
  if (e.cerrado) return;
  const texto = await leerCuadro(e).catch(() => null);
  if (e.cerrado) return;
  if (texto && texto !== e.ultimo) {
    e.ultimo = texto;
    const r = leerInvitacion(texto);
    if (r.ok) return encontrada(e, r.destino);
    avisar(e, MENSAJES_QR[r.error] || MENSAJES_QR['no-es-invitacion']);
  }
  e.reloj = setTimeout(() => leer(e), PAUSA_MS);
}

async function leerCuadro(e) {
  const v = e.video;
  if (v.readyState < 2 || !v.videoWidth) return null;
  const { ancho, alto } = medidasReducidas(v.videoWidth, v.videoHeight);
  if (e.canvas.width !== ancho) e.canvas.width = ancho;
  if (e.canvas.height !== alto) e.canvas.height = alto;
  e.ctx.drawImage(v, 0, 0, ancho, alto);
  return e.lector(e.canvas, e.ctx);
}

function avisar(e, texto) {
  e.vista.querySelector('[data-aviso-qr]').replaceChildren(banner(texto));
}

function encontrada(e, destino) {
  e.vista.querySelector('.reticle').classList.add('lock');
  const abajo = e.vista.querySelector('.scan-bottom');
  const t = tarjeta(destino);
  abajo.replaceChildren(t);
  const entrar = t.querySelector('[data-entrar]');
  entrar.addEventListener('click', () => e.entrar(destino));
  entrar.focus();
}

function cerrar(e, alCerrar) {
  if (e.cerrado) return;
  e.cerrado = true;
  clearTimeout(e.reloj);
  apagar(e.stream);
  e.video.srcObject = null;
  document.removeEventListener('keydown', e.alTecla);
  window.removeEventListener('pagehide', e.cerrar);
  document.documentElement.classList.remove('lp-scan-abierto');
  e.vista.remove();
  if (alCerrar) alCerrar(e.motivo);
}

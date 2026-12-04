/* ==========================================================================
   Frecu · Pro y anuncios — prototipo
   Página aparte: reutiliza engine.js, components.js, screens.js y las piezas
   de compartir-audio.js sin tocarlos (su galería se reemplaza aquí).
   ========================================================================== */

ICONS.star = '<path d="M12 3.5l2.6 5.3 5.9.9-4.3 4.1 1 5.8-5.2-2.7-5.2 2.7 1-5.8-4.3-4.1 5.9-.9z"/>';
ICONS.noAd = '<rect x="3.5" y="6" width="17" height="12" rx="3"/><path d="M4 4l16 16"/>';
ICONS.play = '<path d="M8 5.5v13l10.5-6.5z" fill="currentColor"/>';
ICONS.timer = '<circle cx="12" cy="13" r="7.5"/><path d="M12 9v4.5l3 1.8M9.5 2.5h5"/>';

const PRICE = { month: 'COP 3.900', year: 'COP 34.900' };
const proMark = '<span class="pro-mark">PRO</span>';

/* ---------- Inicio con y sin banner ---------- */
const adBanner = () => `<div class="ad-bn"><span class="adtag">AD</span><span>Banner de ejemplo · lo pone Google</span></div>`;
function lobbyAd() {
  return V.lobby({ kind: 'rooms' }).replace('class="view v-lobby"', 'class="view v-lobby has-ad"').replace(/<\/section>$/, `${adBanner()}</section>`);
}
const lobbyPro = () => V.lobby({ kind: 'rooms' }).replace('<i></i>Frecus cercanas</span>', `<i></i>Frecus cercanas</span>${proMark}`);

/* ---------- Nueva frecu: aviso del video ---------- */
function createAd() {
  return V.create().replace('<div class="dock">', `<div class="dock"><p class="ad-note">${I('play', 's12')}Antes de abrir verás un anuncio corto · <b data-go="pro">Quitar con Pro</b></p>`);
}

/* ---------- Video de pantalla completa (AdMob) ---------- */
function adVideo(o = {}) {
  return `<div class="ad-full" data-theme="dark">
    <div class="top"><span class="adtag">Anuncio</span><span class="skip ${o.skip ? '' : 'wait'}">${o.skip ? 'Saltar anuncio ›' : 'Saltar en 3'}</span></div>
    <div class="vid"><span class="play">${I('play', 's24')}</span>Video de ejemplo<br>5–15 s</div>
    <div class="bar"><i style="width:${o.skip ? 62 : 22}%"></i></div>
    <div class="bot"><span>Anunciante de ejemplo</span><span class="cta">Más información</span></div>
    <em>Lo dibuja Google (AdMob) · luego abre la frecu</em></div>`;
}

/* ---------- Consentimiento ---------- */
function attDialog() {
  return `<div class="sys-scrim"></div><div class="sys-ios"><div class="b"><h4>¿Permitir que «Frecu» rastree tu actividad en las apps y sitios web de otras empresas?</h4>
    <p>Con tu permiso, los anuncios gratis de Frecu serán más relevantes. Sin él, verás los mismos anuncios, menos personalizados.</p></div>
    <div class="a">Pedir a la app que no rastree</div><div class="a b2">Permitir</div></div>
    <span class="sys-cap">Diálogo de iOS · el texto de abajo lo pone Frecu</span>`;
}
function umpDialog() {
  return `<div class="sys-scrim"></div><div class="ump"><h4>Frecu te pide permiso para usar tus datos personales para:</h4>
    <p>• Anuncios y contenido personalizados, medición de anuncios y contenido</p>
    <p>• Almacenar información en tu dispositivo o acceder a ella</p>
    <span class="lk">Más información</span>
    <div class="acts"><span class="p">Consentir</span><span class="s">No consentir</span><span class="s">Gestionar opciones</span></div></div>
    <span class="sys-cap">Formulario de Google (UMP) · solo Europa y Reino Unido</span>`;
}

/* ---------- Audio compartido con límite ---------- */
function stripFree(o = {}) {
  const left = o.left || '22:40';
  return `<div class="sa-strip mine ${o.low ? 'low' : ''}"><span class="sa-eq">${bars()}</span>
    <span class="sa-txt"><b>Compartes el audio</b><span class="t-label-s ${o.low ? 'warn' : ''}">${o.low ? `Quedan ${left} de 30 min` : `Gratis · quedan ${left}`}</span></span>
    <button class="btn btn-secondary btn-s">${I('stop', 's16')}<span class="lbl">Detener</span></button></div>`;
}
function stripProMine() {
  return `<div class="sa-strip mine"><span class="sa-eq">${bars()}</span>
    <span class="sa-txt"><b>Compartes el audio</b><span class="t-label-s">1:12:40 · sin límite</span></span>
    <button class="btn btn-secondary btn-s">${I('stop', 's16')}<span class="lbl">Detener</span></button></div>`;
}
function sharerFree(o = {}) {
  let html = room('idle', { ms: meshShare('me'), cls: 'sa-compact', host: o.host });
  html = withHeaderBtn(html, true);
  html = html.replace(isleFor('idle', 5), UI.isle(o.low ? 'warn' : '', `<span style="color:${o.low ? 'var(--warn)' : 'var(--signal-fg)'};display:flex">${I('timer', 's16')}</span><span class="t-label" ${o.low ? 'style="color:var(--warn)"' : ''}>Audio · quedan ${o.left || '22:40'}</span>`));
  return withOverlay(html, stripFree(o));
}
function sharerPro() {
  let html = room('idle', { ms: meshShare('me'), cls: 'sa-compact', host: true });
  html = withHeaderBtn(html, true).replace('Eres el anfitrión', 'Eres el anfitrión · Pro');
  html = html.replace(isleFor('idle', 5), UI.isle('', `<span style="color:var(--signal-fg);display:flex">${I('music', 's16')}</span><span class="t-label">Compartes audio · sin límite</span>`));
  return withOverlay(html, stripProMine());
}
function limitSheet(host) {
  return `<div class="sheet"><span class="grab"></span>
    <div class="sh-h"><div><span class="t-label-s c3">Compartir audio</span><h3 style="margin-top:8px">Se acabaron los 30 min gratis</h3>
      <p>${host ? 'El audio compartido de esta frecu llegó al límite gratis. Con Pro lo compartes sin límite, y también quien esté en tus frecus.' : 'El audio compartido de esta frecu llegó al límite gratis. Si Andrés, el anfitrión, tiene Pro, no hay límite para nadie.'}</p></div>${UI.ibtn('close', { cls: 's40', label: 'Cerrar' })}</div>
    ${host ? `${UI.btn('Ver Frecu Pro', { icon: 'star', attrs: 'data-go="pro"' })}${UI.btn('Ahora no', { v: 'ghost' })}` : UI.btn('Entendido', { v: 'secondary' })}
  </div>`;
}
const listenerEnded = () => withOverlay(withHeaderBtn(room('idle'), false), `<div class="sa-toast">${UI.toast('El audio de Ana terminó: llegó a los 30 min gratis de esta frecu', { icon: 'timer' })}</div>`);

/* ---------- Pantalla Pro ---------- */
function proView(o = {}) {
  const year = o.plan !== 'month';
  const plan = (on, title, sub, price) => `<div class="plan ${on ? 'on' : ''}"><span class="rd"></span><span class="pt"><b>${title}</b><span>${sub}</span></span><span class="pp">${price}</span></div>`;
  return `<section class="view v-pro" data-screen="pro">
    <div class="appbar">${UI.ibtn('close', { cls: 'ghost', attrs: 'data-back', label: 'Cerrar' })}<span class="ttl"></span><button class="btn btn-ghost btn-s"><span class="lbl">Restaurar</span></button></div>
    <div class="hero"><canvas data-c="brand"></canvas><h1>Frecu <span>Pro</span></h1><p>Paga quien abre la frecu. Quienes se unen siempre entran gratis.</p></div>
    <div class="pro-ben">
      <div>${I('noAd', 's18')}<span><b>Sin anuncios</b>Ni banner en el inicio ni video al abrir.</span></div>
      <div>${I('music', 's18')}<span><b>Audio compartido sin límite</b>Para cualquiera en tus frecus, no solo para ti.</span></div>
      <div class="soon">${I('globe', 's18')}<span><b>Pronto · frecus por internet</b>Sin límite de tiempo, hasta 6 personas y con audio compartido.</span></div>
    </div>
    <div class="pro-plans">
      ${plan(year, 'Anual', `Ahorra 25 % · ${PRICE.year}/año`, `${PRICE.year}`)}
      ${plan(!year, 'Mensual', 'Cancela cuando quieras', `${PRICE.month}`)}
    </div>
    <div class="dock">${UI.btn(year ? 'Suscribirme por un año' : 'Suscribirme por un mes', { icon: 'star' })}
      <p class="legal">Se renueva sola hasta que la canceles en Google Play.<br><u>Términos de uso</u> · <u>Privacidad</u></p></div></section>`;
}
function playSheet() {
  return `<div class="sys-scrim"></div><div class="sys-sheet"><span class="gp"><i></i>Google Play</span>
    <h4>Frecu Pro · Anual</h4><p>Frecu · Palyris</p>
    <div class="ln"><span>${PRICE.year}/año</span><span>Visa ···· 4242</span></div>
    <p style="margin-top:12px">Se renueva automáticamente cada año. Cancela cuando quieras en Suscripciones de Google Play.</p>
    <div class="go">Suscribirse</div><em>Hoja de Google Play · la pone el sistema</em></div>`;
}

/* ---------- Ajustes con la tarjeta de Pro ---------- */
function settingsCard(pro) {
  const card = pro
    ? `<div class="pro-card"><div class="h">${proMark}<b>Frecu Pro · Anual</b></div><p>Se renueva el 3 dic 2027. Sin anuncios y audio compartido sin límite en tus frecus.</p>
        <div class="acts">${UI.btn('Gestionar en Google Play', { v: 'secondary', cls: 'btn-s' })}</div></div>`
    : `<div class="pro-card"><div class="h">${I('star', 's18')}<b>Frecu Pro</b></div><p>Sin anuncios y audio compartido sin límite para toda tu frecu. Desde ${PRICE.month} al mes.</p>
        <div class="acts">${UI.btn('Ver planes', { cls: 'btn-s', attrs: 'data-go="pro"' })}<button class="btn btn-ghost btn-s"><span class="lbl">Restaurar compras</span></button></div></div>`;
  return V.settings().replace('<div class="set-label t-label-s">Voz</div>', `${card}<div class="set-label t-label-s">Voz</div>`);
}

/* ---------- Galería ---------- */
const PRO_GALLERY = [
  { flow: 'Gratis · anuncios', items: [
    { title: 'Inicio con banner', route: 'LobbyRoute · gratis', desc: 'Un banner adaptable al pie, debajo de los botones. Solo en el inicio.', html: () => lobbyAd() },
    { title: 'Nueva frecu', route: 'CreateRoute · gratis', desc: 'Una línea avisa del video antes de tocar «Abrir frecu» y ofrece quitarlo con Pro.', html: () => createAd() },
    { title: 'Video antes de abrir', route: 'Intersticial · AdMob', desc: 'Lo dibuja Google. Se puede saltar a los 5 s. Si no carga en 3 s o no hay internet, la frecu abre directo.', html: () => V.create() + adVideo() },
    { title: 'Ya se puede saltar', route: 'Intersticial · AdMob', desc: 'Al cerrarlo, la frecu queda abierta y al aire.', html: () => V.create() + adVideo({ skip: true }) },
  ] },
  { flow: 'Consentimiento · primera apertura con internet', items: [
    { title: 'Rastreo en iPhone', route: 'ATT · iOS', desc: 'iOS lo exige para el identificador de publicidad. Con «No rastrear» los anuncios siguen, menos personalizados.', html: () => lobbyAd() + attDialog() },
    { title: 'Aviso de Google', route: 'UMP · Europa y Reino Unido', desc: 'Google lo muestra solo donde la ley lo pide. En Colombia no aparece.', html: () => lobbyAd() + umpDialog() },
  ] },
  { flow: 'Audio compartido · 30 min gratis por frecu', items: [
    { title: 'Compartiendo gratis', route: 'Franja · cuenta atrás', desc: 'La franja y la isla muestran cuánto queda del tiempo gratis de la frecu.', html: () => sharerFree() },
    { title: 'Quedan 5 min', route: 'Aviso a los 25 min', desc: 'La cuenta se pone en amarillo para que nadie se sorprenda.', html: () => sharerFree({ low: true, left: '04:52' }) },
    { title: 'Límite · invitado', route: 'Hoja · quien comparte', desc: 'Si comparte un invitado, se explica que depende de que el anfitrión tenga Pro. Sin botón de compra.', html: () => under(withHeaderBtn(room('idle'), false)) + scrim + limitSheet(false) },
    { title: 'Límite · anfitrión', route: 'Hoja · anfitrión', desc: 'Si comparte el anfitrión, se le ofrece Pro una vez, con «Ahora no».', html: () => under(withHeaderBtn(room('idle', { host: true }), false)) + scrim + limitSheet(true) },
    { title: 'Quienes escuchan', route: 'Toast · fin del audio', desc: 'Un aviso corto dice por qué paró el audio.', html: () => listenerEnded() },
  ] },
  { flow: 'Frecu Pro · mensual o anual', items: [
    { title: 'Ajustes · gratis', route: 'SettingsRoute', desc: 'Una tarjeta arriba lleva a los planes y deja restaurar compras.', html: () => settingsCard(false) },
    { title: 'Planes', route: 'ProRoute', desc: 'Dos planes, el anual marcado. Lo de internet aparece como «Pronto» hasta que salga.', html: () => proView() },
    { title: 'Compra', route: 'Google Play Billing', desc: 'La hoja la pone la tienda. En iPhone es la del App Store.', html: () => proView() + playSheet() },
    { title: 'Ajustes · Pro', route: 'SettingsRoute · Pro', desc: 'Muestra el plan y la renovación. Cancelar o cambiar de plan se hace en la tienda.', html: () => settingsCard(true) },
    { title: 'Inicio · Pro', route: 'LobbyRoute · Pro', desc: 'Sin banner y con la marca PRO junto al logo.', html: () => lobbyPro() },
    { title: 'Audio sin límite', route: 'Frecu de un anfitrión Pro', desc: 'Con el anfitrión en Pro, nadie en la frecu tiene cuenta atrás. «PRO» aparece junto al anfitrión.', html: () => sharerPro() },
  ] },
];

function buildPro() {
  const root = document.getElementById('gallery');
  root.innerHTML = PRO_GALLERY.map((f) => `<div class="flow-label"><b>${f.flow}</b><span>${f.items.length} pantallas</span><i></i></div>
    <div class="gal">${f.items.map((it) => `<div class="gitem"><div class="scaler">${phone(it.html())}</div><div class="cap"><em>${it.route}</em><b>${it.title}</b><span>${it.desc}</span></div></div>`).join('')}</div>`).join('');
}

function bootPro() {
  buildPro();
  hydrate(document);
  if (document.fonts) document.fonts.ready.then(() => document.querySelectorAll('.seg').forEach((s) => placeSeg(s)));
}
/* compartir-audio.js arranca primero con su galería; esta la reemplaza. */
document.readyState === 'loading' ? document.addEventListener('DOMContentLoaded', bootPro) : bootPro();

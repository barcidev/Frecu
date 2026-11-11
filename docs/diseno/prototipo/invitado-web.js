/* ==========================================================================
   Frecu · Invitado desde el navegador (solo frecus por internet) — prototipo
   Página aparte: reutiliza engine.js, components.js y screens.js sin tocarlos.
   ========================================================================== */

ICONS.volOff = '<path d="M4 9.5h3.2L12 5.5v13l-4.8-4H4z"/><path d="M16 9.5l5 5M21 9.5l-5 5"/>';
ICONS.copy = '<rect x="8.5" y="8.5" width="11" height="11" rx="2.5"/><path d="M15.5 8.5V6.5a2 2 0 0 0-2-2h-7a2 2 0 0 0-2 2v7a2 2 0 0 0 2 2h2"/>';
ICONS.download = '<path d="M12 4v11M7.5 10.5L12 15l4.5-4.5M5 19.5h14"/>';
ICONS.sun = '<circle cx="12" cy="12" r="4"/><path d="M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4"/>';

/* ---------- Marco: el teléfono con la barra del navegador ---------- */
const URLBAR = `<div class="wb"><span class="wb-in">${I('lock', 's12')}<span>frecu.app</span></span></div>`;
const web = (inner) => phone(URLBAR + inner, { attrs: 'data-web' });

/* ---------- Sala en el navegador ----------
   Sin selector de salida (lo decide el navegador) y con «Compartir enlace» en lugar del QR. */
const QR_BTN = UI.ibtn('qr', { attrs: 'data-sheet="invite"', label: 'Invitar' });
const SHARE_BTN = UI.ibtn('share', { label: 'Compartir enlace' });
const ROUTE_RE = /<button class="route"[\s\S]*?<\/button>/;
function webRoom(kind = 'idle', o = {}) {
  let html = roomView(kind, { net: true, ...o });
  html = html.replace(QR_BTN, SHARE_BTN).replace(ROUTE_RE, '').replace(' · o usa el botón de volumen', '').replace('class="view v-room ', 'class="view v-room wr ');
  if (o.isle) html = html.replace(isleFor(kind, 5), o.isle);
  if (o.banner) html = html.replace('<div class="ctrls">', `<div class="echo">${o.banner}</div><div class="ctrls">`);
  return html;
}

/* Sin micrófono: entra a escuchar y el botón de hablar queda apagado. */
PTT_COPY.nomic = ['micOff', 'Sin micrófono', 'Toca para permitir el micrófono y hablar'];
const listenOnly = () => webRoom('nomic', {
  pst: { mode: 'ptt', dis: true, tx: false, muted: false, level: 0, rx: null },
  isle: UI.isle('', `${I('ear', 's16')}<span class="t-label">Solo escuchas · 5/6</span>`),
});

/* ---------- Invitación: lo primero que se ve al abrir el enlace ---------- */
function invite(o = {}) {
  const err = o.error;
  const body = {
    code: UI.banner('alert', 'lock', '<b>El código del enlace no coincide.</b> Pídele al anfitrión que te lo comparta otra vez.', { close: false }),
    full: UI.banner('warn', 'users', '<b>La frecu está llena.</b> Ya hay 6 personas. Cuando alguien salga podrás entrar.', { close: false }),
    browser: UI.banner('warn', 'micOff', '<b>Este navegador no deja usar el micrófono.</b> Abre el enlace en Chrome o Safari.', { close: false }),
  }[err];
  const name = o.typed === false ? '' : ME;
  const field = `<div class="wj-name">${UI.sig(name || '·', { size: 52, mode: name ? 'speak' : 'idle', level: 'soft', r: .4 })}
    ${UI.field('Tu nombre', name, { count: `${name.length}/20`, ph: 'Cómo te verá tu grupo', cls: o.focus ? 'focus' : '', attrs: 'maxlength="20"' })}</div>
    <span class="field-h wj-help">Lo recordamos en este navegador.</span>`;
  const dock = {
    code: UI.btn('Abrir en la app Frecu', { v: 'secondary', icon: 'arrow' }),
    full: UI.btn('Intentar de nuevo', { icon: 'regen' }),
    browser: UI.btn('Copiar enlace', { icon: 'copy' }),
  }[err] || `${UI.btn('Entrar a la frecu', { icon: 'antenna', cls: o.typed === false ? 'dis' : '', attrs: o.typed === false ? 'disabled' : '' })}
    <button class="btn btn-ghost"><span class="lbl">¿Tienes Frecu? Abrir en la app</span></button>`;
  return `<section class="view v-wjoin" data-screen="wjoin">
    <div class="appbar" style="padding-left:20px"><span class="wordmark"><canvas data-c="brand"></canvas>frecu</span>${UI.tag(`${I('globe', 's12')}Por internet`, 's')}</div>
    <div class="ch-hero fifths"><canvas data-c="fifths" data-st="${st({ hour: 16, minute: 24 })}"></canvas>
      <div class="chv"><span class="t-label-s c3">La frecu suena en</span>${UI.note(ROOM.note, 'big')}<span class="t-label-s c2">${fmtHz(ROOM.note.hz)} Hz</span></div></div>
    <div class="pad wj-copy"><span class="kicker t-label"><i></i>Te invitaron a</span><h1 class="h-screen">${ROOM.name}</h1></div>
    <div class="pad wj-body">${body || field}</div>
    <div class="dock">${dock}<p class="t-label-s c3 wj-foot">${err ? 'Frecu · voz de grupo' : 'Sin instalar nada · tu voz viaja cifrada'}</p></div></section>`;
}

/* ---------- Diálogo del navegador (Safari en iPhone) ---------- */
const micDialog = () => `<div class="wd-scrim"></div><div class="wd">
  <b>«frecu.app» quiere acceder al micrófono</b>
  <div class="wd-acts"><span>No permitir</span><span class="on">Permitir</span></div></div>
  <em class="wd-note t-label-s">Diálogo del navegador · el texto lo pone Safari</em>`;

/* ---------- Fuera del aire y fin ---------- */
function offAir(o = {}) {
  const ended = o.ended;
  return `<section class="view v-closed" data-screen="closed">
    <div class="flat"><canvas data-c="flat"></canvas></div>
    <div class="pad" style="text-align:center;display:flex;flex-direction:column;gap:12px;align-items:center">
      <span class="t-label c3">${noteTxt(ROOM.note)} · fuera del aire</span>
      <h1 class="h-screen">${ended ? 'Fin de la transmisión' : 'Esta frecu no está al aire'}</h1>
      <p class="p-screen" style="max-width:300px">${ended ? 'El anfitrión cerró la frecu. Con la app también puedes abrir las tuyas y hablar con la pantalla apagada.' : 'Puede que el anfitrión la haya cerrado o que aún no la abra. Si te pasó el enlace hace poco, prueba en un momento.'}</p></div>
    ${ended ? `<div class="pad" style="margin-top:26px"><div class="stats">
      <div><span class="t-label-s c3">Duración</span><b class="t-dot">42:17</b></div>
      <div><span class="t-label-s c3">Personas</span><b class="t-dot">05</b></div>
      <div><span class="t-label-s c3">Nota</span>${UI.note(ROOM.note)}</div></div></div>` : ''}
    <div class="dock">${ended
      ? `${UI.btn('Descargar Frecu', { icon: 'download' })}<button class="btn btn-ghost"><span class="lbl">Cerrar</span></button>`
      : UI.btn('Intentar de nuevo', { icon: 'regen' })}</div></section>`;
}

/* ---------- Lo que ve el anfitrión en la app ---------- */
function hostSees() {
  const me = node('Andrés', 'p1', { me: true, host: true });
  const ana = node('Ana', 'p2'), leo = node('Leo', 'p3'), sofi = node(ME, 'p4');
  const ms = { nodes: [me, ana, sofi, null, null, leo], status: 'ok' };
  let html = roomView('idle', { ms, host: true, net: true });
  html = html.replace(/(<b>Andrés<\/b><span class="t-label-s">)[^<]*(<\/span>)/, '$1Tú · anfitrión$2');
  return html.replace(new RegExp(`(<b>${ME}</b><span class="t-label-s">)[^<]*(</span>)`), `$1<span class="wv-sub">${I('globe', 's12')}Navegador</span>$2`);
}
const webToast = (txt, icon) => `<div class="wt">${UI.toast(txt, { icon })}</div>`;
const withToast = (html, t) => html.replace('<div class="ctrls">', `${t}<div class="ctrls">`);

/* ---------- Galería ---------- */
const WG_GALLERY = [
  { flow: 'Abrir el enlace', items: [
    { title: 'Invitación', route: 'frecu.app/j/<id>#c=…', desc: 'Un solo paso: la frecu, su nota y tu nombre. La app queda como opción para quien ya la tiene.', html: () => web(invite({ typed: false })) },
    { title: 'Con tu nombre', route: 'localStorage', desc: 'Tu firma de señal nace mientras escribes. La próxima vez el nombre ya está.', html: () => web(invite({ focus: true })) },
    { title: 'Permiso del micrófono', route: 'getUserMedia', desc: 'Se pide al tocar «Entrar», no antes. Si lo niegas, entras igual a escuchar.', html: () => web(invite() + micDialog()) },
    { title: 'Conectando', route: 'wss://…/rooms/<id>/guest', desc: 'Mismo socket y mismo protocolo que el invitado por internet de la app.', html: () => web(webRoom('connecting')) },
  ] },
  { flow: 'En la frecu', items: [
    { title: 'Primera vez', route: 'Wake Lock', desc: 'Aviso único: la pantalla se queda encendida mientras estés dentro. Sin selector de salida: suena por donde el navegador decida.', html: () => web(webRoom('idle', { banner: UI.banner('info', 'sun', '<b>Deja esta pestaña abierta.</b> La pantalla se queda encendida mientras estés en la frecu.') })) },
    { title: 'En línea', route: 'RoomPage web', desc: 'La misma malla de la app. «Compartir enlace» reemplaza al QR y abre la hoja para compartir del teléfono.', html: () => web(webRoom('idle')) },
    { title: 'Hablando', route: 'PTT · track.enabled', desc: 'Mantén el botón. En computador también con la barra espaciadora.', html: () => web(webRoom('tx')) },
    { title: 'Escuchando a Ana', route: 'Audio entrante', desc: 'Igual que en la app: la isla y su nodo dicen quién habla.', html: () => web(webRoom('rx')) },
    { title: 'Micrófono abierto', route: 'Modo Abierto', desc: 'Funciona igual. El navegador quita el eco por su cuenta.', html: () => web(webRoom('open', { echo: false })) },
    { title: 'Sin micrófono', route: 'Permiso negado · solo escuchas', desc: 'Oyes a tu grupo y puedes mandar mensajes rápidos. Tocar el botón vuelve a pedir el permiso.', html: () => web(listenOnly()) },
    { title: 'Volviste a la pestaña', route: 'visibilitychange · reconexión', desc: 'Al salir del navegador o apagar la pantalla, el teléfono corta el micrófono. Al volver se reconecta solo y lo cuenta.', html: () => web(webRoom('idle', { banner: UI.banner('warn', 'micOff', '<b>Estuviste fuera de la pestaña.</b> Mientras tanto no te oyeron ni oíste a tu grupo.<br><span class="act">Con la app sigues con la pantalla apagada</span>') })) },
  ] },
  { flow: 'Desde la app del anfitrión', items: [
    { title: 'Entró desde el navegador', route: 'participant.web', desc: 'El anfitrión lo ve bajo su nombre: sabe que esa persona no oye con la pantalla apagada.', html: () => withToast(hostSees(), webToast(`${ME} entró desde el navegador`, 'globe')) },
  ] },
  { flow: 'Cuando algo falla', items: [
    { title: 'Código incorrecto', route: 'rejected(invalidAccessCode)', desc: 'El enlace está mal copiado o el anfitrión cambió el código.', html: () => web(invite({ error: 'code' })) },
    { title: 'Frecu llena', route: 'rejected(roomFull)', desc: 'El navegador cuenta para el tope de 6, como cualquiera.', html: () => web(invite({ error: 'full' })) },
    { title: 'Navegador sin micrófono', route: 'Sin getUserMedia', desc: 'Algunos navegadores dentro de otras apps no dejan usar el micrófono.', html: () => web(invite({ error: 'browser' })) },
    { title: 'Fuera del aire', route: 'Socket de invitado · 404', desc: 'Nadie lleva esa frecu ahora mismo.', html: () => web(offAir()) },
    { title: 'Fin de la transmisión', route: 'room_closed', desc: 'Única invitación a instalar la app, cuando ya no estorba.', html: () => web(offAir({ ended: true })) },
  ] },
];

function buildWG() {
  const root = document.getElementById('gallery');
  root.innerHTML = WG_GALLERY.map((f) => `<div class="flow-label"><b>${f.flow}</b><span>${f.items.length} ${f.items.length === 1 ? 'pantalla' : 'pantallas'}</span><i></i></div>
    <div class="gal">${f.items.map((it) => { const h = it.html(); return `<div class="gitem"><div class="scaler">${h.startsWith('<div class="phone"') ? h : phone(h)}</div><div class="cap"><em>${it.route.replace(/</g, '&lt;')}</em><b>${it.title}</b><span>${it.desc}</span></div></div>`; }).join('')}</div>`).join('');
  document.querySelectorAll('[data-theme-set]').forEach((b) => b.addEventListener('click', () => {
    document.documentElement.dataset.theme = b.dataset.themeSet;
    document.querySelectorAll('[data-theme-set]').forEach((x) => x.classList.toggle('on', x === b));
  }));
}

function bootWG() {
  document.documentElement.dataset.theme = document.documentElement.dataset.theme || 'dark';
  installSprings(); Theme.refresh();
  buildWG();
  hydrate(document);
  if (document.fonts) document.fonts.ready.then(() => document.querySelectorAll('.seg').forEach((s) => placeSeg(s)));
}
document.readyState === 'loading' ? document.addEventListener('DOMContentLoaded', bootWG) : bootWG();

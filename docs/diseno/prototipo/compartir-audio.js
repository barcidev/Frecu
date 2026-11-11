/* ==========================================================================
   Frecu · Compartir el audio del teléfono (solo Android) — prototipo
   Página aparte: reutiliza engine.js, components.js y screens.js sin tocarlos.
   ========================================================================== */

ICONS.cast = '<path d="M3.5 9V6.5a2 2 0 0 1 2-2h13a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2H14"/><path d="M3.5 12.5a7 7 0 0 1 7 7M3.5 16a3.5 3.5 0 0 1 3.5 3.5"/><circle cx="3.9" cy="19.1" r=".6" fill="currentColor"/>';
ICONS.music = '<path d="M9 18V5.5l11-2V16"/><circle cx="6.5" cy="18" r="2.5"/><circle cx="17.5" cy="16" r="2.5"/>';
ICONS.stop = '<rect x="6.5" y="6.5" width="11" height="11" rx="2.5"/>';
ICONS.volOff = '<path d="M4 9.5h3.2L12 5.5v13l-4.8-4H4z"/><path d="M16 9.5l5 5M21 9.5l-5 5"/>';

/* La tarjeta de la nota y los Hz sale de la cabecera. */
const NOTE_CHIP = /<span class="chip">[\s\S]*?<\/sub><\/span><\/span>/;
const dropNote = (html) => html.replace(NOTE_CHIP, '');
const room = (kind, o = {}) => dropNote(roomView(kind, o));
const under = (html) => html.replace('class="view v-room ', 'class="view v-room under ');
const withOverlay = (html, overlay) => html.replace('<div class="ctrls">', `${overlay}<div class="ctrls">`);

/* ---------- Malla: quién comparte ---------- */
function meshShare(who) {
  const me = node(ME, 'signal', { me: true }), andres = node('Andrés', 'p1', { host: true });
  const ana = node('Ana', 'p2'), leo = node('Leo', 'p3'), sofi = node('Sofi', 'p4');
  const nodes = [me, ana, sofi, andres, null, leo];
  return { nodes, status: 'ok', who };
}
/* El nombre de quien comparte lleva «Comparte audio» debajo. */
function shareLabel(html, who) {
  const name = who === 'me' ? ME : who;
  return html.replace(new RegExp(`(<b>${name}</b><span class="t-label-s">)[^<]*(</span>)`), `$1<span class="sa-sub">${I('music', 's12')}${who === 'me' ? 'Tú · compartes audio' : 'Comparte audio'}</span>$2`);
}

/* ---------- Entrada: opción A en la cabecera, opción B en la hoja de audio ---------- */
const castBtn = (on) => UI.ibtn('cast', { cls: on ? 'sa-on' : '', attrs: 'data-sheet="share"', label: 'Compartir audio' });
const withHeaderBtn = (html, on) => html.replace('<div class="rr">', `<div class="rr sa-rr">${castBtn(on)}`);


/* ---------- Hoja «Compartir audio» ---------- */
function shareSheet(o = {}) {
  const busy = o.busy;
  return `<div class="sheet" data-sheet-el="share"><span class="grab"></span>
    <div class="sh-h"><div><span class="t-label-s c3">Para toda la frecu</span><h3 style="margin-top:8px">Compartir audio</h3><p>Tu grupo oye lo que suena en tu teléfono, como el navegador o un video. Tu voz sigue igual, con el botón.</p></div>${UI.ibtn('close', { cls: 's40', label: 'Cerrar' })}</div>
    <div class="sa-list">
      <div class="sa-li ok">${I('check', 's16')}<span>Navegador, videos, juegos y la mayoría de apps</span></div>
      <div class="sa-li no">${I('close', 's16')}<span>Apps que lo bloquean, como Spotify o Netflix: llegan en silencio</span></div>
      <div class="sa-li no">${I('close', 's16')}<span>Llamadas, notificaciones y las voces de la frecu</span></div>
    </div>
    ${busy
      ? `${UI.banner('info', 'music', '<b>Ana ya está compartiendo audio.</b> Cuando termine podrás compartir el tuyo.', { close: false })}${UI.btn('Compartir audio', { icon: 'cast', cls: 'dis', attrs: 'disabled' })}`
      : `${UI.btn('Compartir audio', { icon: 'cast' })}<p class="t-label-s c3" style="text-align:center">Android te pedirá permiso cada vez</p>`}
  </div>`;
}

/* ---------- Diálogo del sistema (Android, MediaProjection) ---------- */
function systemDialog() {
  return `<div class="sa-sys-scrim"></div><div class="sa-sys" data-theme="dark">
    <span class="sa-sys-ic">${I('cast', 's24')}</span>
    <h4>¿Iniciar la grabación o la transmisión con Frecu?</h4>
    <p>Frecu tendrá acceso a toda la información visible en la pantalla o que se reproduzca en el dispositivo mientras grabas o transmites.</p>
    <div class="sa-sys-acts"><span>Cancelar</span><span class="on">Iniciar</span></div>
    <em class="t-label-s">Diálogo del sistema · el texto lo pone Android</em></div>`;
}

/* ---------- Franja de audio compartido ---------- */
const bars = (n = 18) => Array.from({ length: n }, (_, i) => `<i style="--d:${(i * 97) % 700}ms"></i>`).join('');
function stripMine(o = {}) {
  return `<div class="sa-strip mine ${o.duck ? 'duck' : ''}"><span class="sa-eq">${bars()}</span>
    <span class="sa-txt"><b>Compartes el audio</b><span class="t-label-s">${o.duck ? 'Baja mientras alguien habla' : '01:12 · 4 personas'}</span></span>
    <button class="btn btn-secondary btn-s">${I('stop', 's16')}<span class="lbl">Detener</span></button></div>`;
}
function stripTheirs(o = {}) {
  return `<div class="sa-strip ${o.muted ? 'muted' : ''} ${o.duck ? 'duck' : ''}">${UI.sig('Ana', { size: 30, color: 'p2', mode: o.muted ? '' : 'speak', level: 'voice' })}
    <span class="sa-txt"><b>Audio de Ana</b><span class="sa-vol"><span class="sa-track"><span class="sa-fill" style="width:${o.muted ? 0 : 70}%"></span><span class="sa-knob" style="left:${o.muted ? 0 : 70}%"></span></span></span></span>
    ${UI.ibtn(o.muted ? 'volOff' : 'speaker', { cls: 's40 ' + (o.muted ? 'sa-off' : ''), label: o.muted ? 'Activar' : 'Silenciar' })}</div>`;
}

/* ---------- Pantallas armadas ---------- */
const sharerRoom = (o = {}) => {
  const kind = o.kind || 'idle';
  let html = room(kind, { ms: meshShare('me'), cls: 'sa-compact' });
  html = withHeaderBtn(html, true);
  if (kind === 'idle') html = html.replace(isleFor('idle', 5), UI.isle('', `<span style="color:var(--signal-fg);display:flex">${I('music', 's16')}</span><span class="t-label">Compartes audio · 01:12</span>`));
  return withOverlay(html, stripMine({ duck: o.duck }));
};
const listenerRoom = (o = {}) => {
  const kind = o.kind || 'idle';
  let html = room(kind, { ms: meshShare('Ana'), cls: 'sa-compact' });
  html = withHeaderBtn(shareLabel(html, 'Ana'), false);
  if (kind === 'idle') html = html.replace(isleFor('idle', 5), UI.isle('', `${UI.sig('Ana', { size: 24, color: 'p2', mode: 'speak', level: 'voice' })}<span class="t-label"><span style="color:var(--p2)">Ana</span> comparte audio</span>`));
  return withOverlay(html, stripTheirs(o));
};
const startedToast = () => `<div class="sa-toast">${UI.toast('Ana empezó a compartir audio', { sig: 'Ana', color: 'p2' })}</div>`;
const iphoneNote = (html) => html.replace('<div class="rr sa-rr">' + castBtn(false), '<div class="rr">');

/* ---------- Galería ---------- */
const SA_GALLERY = [
  { flow: 'Cabecera nueva', items: [
    { title: 'Hoy', route: 'RoomRoute · antes', desc: 'La tarjeta de la nota ocupa la izquierda de la cabecera.', html: () => roomView('idle') },
    { title: 'Con «Compartir audio»', route: 'RoomRoute · Android', desc: 'Sin la tarjeta de la nota: el nombre de la frecu queda completo junto a los cuatro botones.', html: () => withHeaderBtn(room('idle'), false) },
    { title: 'En iPhone', route: 'RoomRoute · iOS', desc: 'La misma cabecera, sin el botón de compartir.', html: () => room('idle') },
  ] },
  { flow: 'Quien comparte · Android 10 o más', items: [
    { title: 'Compartir audio', route: 'Hoja · ShareAudioSheet', desc: 'Dice qué se oye y qué no antes de pedir el permiso.', html: () => under(withHeaderBtn(room('idle'), false)) + scrim + shareSheet() },
    { title: 'Permiso de Android', route: 'MediaProjection · cada vez', desc: 'Android lo exige para captar el audio de otras apps y muestra su propio aviso en la barra de estado.', html: () => under(withHeaderBtn(room('idle'), false)) + systemDialog() },
    { title: 'Compartiendo', route: 'Pista de audio aparte', desc: 'La franja muestra el nivel y «Detener», y el botón de hablar se compacta para que quepa. También se detiene desde la notificación.', html: () => sharerRoom() },
    { title: 'Hablas mientras compartes', route: 'PTT presionado', desc: 'Tu voz va por su pista de siempre. Mientras alguien habla, el audio compartido baja para que se entienda.', html: () => sharerRoom({ kind: 'tx', duck: true }) },
    { title: 'Otra persona ya comparte', route: 'Hoja · una persona a la vez', desc: 'Solo una persona comparte a la vez. El botón se apaga y dice quién comparte.', html: () => under(listenerRoom()) + scrim + shareSheet({ busy: true }) },
  ] },
  { flow: 'Quienes escuchan · Android y iPhone', items: [
    { title: 'Empieza a compartir', route: 'Mensaje share_audio · inicio', desc: 'Aviso corto con su firma. Su audio entra suave, sin golpe.', html: () => withOverlay(listenerRoom(), startedToast()) },
    { title: 'Escuchando', route: 'Volumen propio', desc: 'Cada quien sube, baja o silencia el audio compartido sin afectar las voces.', html: () => listenerRoom() },
    { title: 'Silenciado', route: 'Solo en tu teléfono', desc: 'Silenciarlo no le avisa a Ana ni a los demás.', html: () => listenerRoom({ muted: true }) },
    { title: 'En iPhone', route: 'Sin botón · solo escucha', desc: 'iOS no deja captar el audio de otras apps: no hay botón, pero se oye igual.', html: () => iphoneNote(listenerRoom()) },
  ] },
];

function buildSA() {
  const root = document.getElementById('gallery');
  root.innerHTML = SA_GALLERY.map((f) => `<div class="flow-label"><b>${f.flow}</b><span>${f.items.length} pantallas</span><i></i></div>
    <div class="gal">${f.items.map((it) => `<div class="gitem"><div class="scaler">${phone(it.html())}</div><div class="cap"><em>${it.route}</em><b>${it.title}</b><span>${it.desc}</span></div></div>`).join('')}</div>`).join('');
  document.querySelectorAll('[data-theme-set]').forEach((b) => b.addEventListener('click', () => {
    document.documentElement.dataset.theme = b.dataset.themeSet;
    document.querySelectorAll('[data-theme-set]').forEach((x) => x.classList.toggle('on', x === b));
  }));
}

function bootSA() {
  document.documentElement.dataset.theme = document.documentElement.dataset.theme || 'dark';
  installSprings(); Theme.refresh();
  buildSA();
  hydrate(document);
  if (document.fonts) document.fonts.ready.then(() => document.querySelectorAll('.seg').forEach((s) => placeSeg(s)));
}
document.readyState === 'loading' ? document.addEventListener('DOMContentLoaded', bootSA) : bootSA();

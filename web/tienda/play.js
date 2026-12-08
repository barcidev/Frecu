/* FRECU · Imágenes de la ficha de Google Play
   Cada lámina monta pantallas reales del prototipo Portadora (screens.js, el mismo
   motor de frecu.app) dentro de un teléfono, con un titular que dice qué se puede hacer.
   ?s=1…8 → capturas de 1080 × 1920 · ?s=feature → gráfico de funciones de 1024 × 500. */

/* Personas de la landing: la frecu es de Jorge, Yiris, Leo, Milagros, Aldair y Sandra. */
const PEOPLE = { 'Ana': 'Yiris', 'Andrés': 'Aldair', 'Sofi': 'Milagros', 'Marta': 'Sandra' };
const _node = node;
node = (name, ck, o) => _node(PEOPLE[name] || name, ck, o);
Object.entries(PEOPLE).forEach(([a, b]) => { GEO[b] = GEO[a]; });
const _meshFor = meshFor;
meshFor = (kind) => { // la frecu va completa: Sandra ocupa el sexto lugar
  const ms = _meshFor(kind);
  if (!['alone', 'connecting'].includes(kind) && !ms.nodes[4]) {
    ms.nodes[4] = node('Marta', 'p5');
    if (GEO_KINDS.includes(kind)) applyGeo(ms, { behind: kind === 'behind' });
  }
  return ms;
};
const PEOPLE_RE = new RegExp(`(?<!\\p{L})(${Object.keys(PEOPLE).join('|')})(?!\\p{L})`, 'gu');
const cast = (html) => html.replace(PEOPLE_RE, (m) => PEOPLE[m]);

/* ---------- Dibujantes de fondo ---------- */
DRAW.pldial = (cv, t) => { // dial de radio de la landing, con la portadora en ondas
  const S = surface(cv); if (!S) return; const { c, w, h } = S; const cx = w / 2, cy = h / 2;
  const sig = Theme.c(cv.dataset.col || 'signal'); const R = w * .47;
  for (let i = 0; i < 144; i++) {
    const a = i / 144 * TAU; const major = i % 12 === 0; const r1 = R + (major ? 18 : i % 3 ? 5 : 10);
    c.strokeStyle = ink(major ? .3 : .1); c.lineWidth = major ? 1.8 : 1.2;
    c.beginPath(); c.moveTo(cx + Math.cos(a) * R, cy + Math.sin(a) * R); c.lineTo(cx + Math.cos(a) * r1, cy + Math.sin(a) * r1); c.stroke();
  }
  c.strokeStyle = ink(.06); c.beginPath(); c.arc(cx, cy, R * .78, 0, TAU); c.stroke();
  const na = -Math.PI / 2 + .35;
  c.strokeStyle = rgba(sig, .9); c.lineWidth = 3; c.lineCap = 'round'; c.shadowColor = glow(sig); c.shadowBlur = 14;
  c.beginPath(); c.moveTo(cx + Math.cos(na) * (R - 14), cy + Math.sin(na) * (R - 14)); c.lineTo(cx + Math.cos(na) * (R + 30), cy + Math.sin(na) * (R + 30)); c.stroke(); c.shadowBlur = 0;
  for (let k = 0; k < 4; k++) {
    const f = (k + .35) / 4;
    c.strokeStyle = rgba(sig, (1 - f) * .2); c.lineWidth = 1.6;
    c.beginPath(); c.arc(cx, cy, R * (.4 + f * .58), 0, TAU); c.stroke();
  }
};
DRAW.plcurve = (cv, t) => { // firma de señal enorme, en tinta, para las láminas lima
  const S = surface(cv); if (!S) return; const { c, w, h } = S;
  drawSig(c, w / 2, h / 2, Math.min(w, h) * .46, { a: 2, b: 3, phase: .6, rot: 0, drift: .12 }, 2.4, { color: '#0C0F0D', alpha: .1, n: 260 });
};

/* ---------- Piezas ---------- */
const sheetOver = (view, sheet) => view.replace('class="view ', 'class="view under ') + scrim + sheet;
const ph = (inner, { s = 1.56, x, y, rot = 0, cls = '' }) =>
  `<div class="lp-phone pl-phone ${cls}" style="--s:${s};left:${x}px;top:${y}px;transform:rotate(${rot}deg)">${cast(phone(inner))}</div>`;
const copy = ({ k, h, sub, alert = false, cls = '' }) =>
  `<div class="pl-copy ${cls}"><span class="pl-k ${alert ? 'alert' : ''}"><i></i>${k}</span><h1>${h}</h1>${sub ? `<p class="pl-sub">${sub}</p>` : ''}</div>`;
const chip = ({ x, y, r, icon, tone = '', sig, title, small, cls = '' }) => {
  const pos = `top:${y}px;${r !== undefined ? `right:${r}px` : `left:${x}px`}`;
  const lead = sig ? UI.sig(sig.name, { size: 64, color: sig.color, mode: 'speak', level: 'voice', cls: 'sg' }) : `<span class="ic ${tone}">${I(icon)}</span>`;
  return `<div class="pl-chip ${cls}" style="${pos}">${lead}<span><b>${title}</b>${small ? `<small>${small}</small>` : ''}</span></div>`;
};
const glowAt = (x, y, d, tone = 'sig') => `<div class="pl-glow ${tone}" style="left:${x - d / 2}px;top:${y - d / 2}px;width:${d}px;height:${d}px"></div>`;
const dial = (x, y, d, col = 'signal') => `<canvas class="pl-dial" data-c="pldial" data-col="${col}" style="left:${x}px;top:${y}px;width:${d}px;height:${d}px"></canvas>`;
const bgCurve = () => '<canvas class="pl-bgcurve" data-c="plcurve" style="left:-180px;top:520px;width:1440px;height:1440px"></canvas>';
const PX = 236; // x del teléfono centrado a escala 1,56 (608 px de ancho)

/* ---------- Láminas ---------- */
const SLIDES = {
  1: () => ({
    html: dial(540, 1300, 1180) + glowAt(540, 1260, 900)
      + copy({ k: 'Sin internet · sin cobertura', h: 'Todo tu grupo en la <em>misma frecu.</em>', sub: 'Intercomunicador de voz para motos, rutas y equipos de trabajo.' })
      + ph(V.room({ kind: 'rx' }), { x: PX, y: 650 })
      + chip({ x: 40, y: 1130, sig: { name: 'Yiris', color: 'p2' }, title: 'Yiris · hablando', small: 'Ruta del domingo' })
      + chip({ r: 40, y: 1520, icon: 'users', title: '6 personas', small: 'En la misma frecu' }),
  }),
  2: () => ({
    lime: true,
    html: bgCurve()
      + copy({ k: 'Pulsa para hablar', h: 'Mantén y <em>habla.</em>', sub: 'Como un radio: mantén el botón para hablar o deja el micrófono abierto, manos libres.' })
      + ph(V.room({ kind: 'tx' }), { x: PX, y: 640 })
      + chip({ x: 40, y: 1060, icon: 'walkie', title: 'Al aire', small: 'Todo tu grupo te oye', cls: 'ink' })
      + chip({ r: 40, y: 1460, icon: 'openMic', title: 'Micrófono abierto', small: 'O manos libres', cls: 'ink' }),
  }),
  3: () => ({
    html: dial(540, 1320, 1180) + glowAt(540, 1300, 880)
      + copy({ k: 'Red propia del grupo', cls: 'tight', h: 'Sin internet. <em>Sin cobertura.</em>', sub: 'Un teléfono abre la frecu y crea la Wi-Fi del grupo. La voz va directo entre ustedes, cifrada.' })
      + ph(V.create({}), { x: PX, y: 690 })
      + chip({ x: 40, y: 1330, icon: 'hotspot', title: 'Wi-Fi de la frecu', small: 'La crea el anfitrión' })
      + chip({ r: 40, y: 1600, icon: 'lock', title: 'Cifrada', small: 'No pasa por servidores' }),
  }),
  4: () => ({
    html: glowAt(540, 1300, 1000)
      + copy({ k: 'Invita en segundos', h: 'Escanea <em>y entra.</em>', sub: 'El QR ya trae la red y el código. También por NFC, Bluetooth o enlace.' })
      + ph(sheetOver(V.room({ kind: 'alone' }), SH.invite({})), { s: 1.3, x: 24, y: 700, rot: -6, cls: 'back' })
      + ph(V.scan({ lock: true }), { s: 1.3, x: 552, y: 780, rot: 5 })
      + chip({ x: 300, y: 1700, icon: 'nfc', title: 'O acerca los teléfonos', small: 'Invitación por NFC' }),
  }),
  5: () => ({
    lime: true,
    html: bgCurve()
      + copy({ k: 'Ubicación compartida', h: 'Nadie se queda <em>atrás.</em>', sub: 'Distancia y rumbo a cada persona, y un aviso si alguien se aleja del grupo.' })
      + ph(V.room({ kind: 'behind' }), { x: PX, y: 650 })
      + chip({ x: 40, y: 1180, icon: 'pin', tone: 'warn', title: 'Milagros · 850 m', small: 'Se quedó atrás', cls: 'ink' })
      + chip({ r: 40, y: 1540, icon: 'dir', title: 'Yiris · 120 m', small: 'Hacia el norte', cls: 'ink' }),
  }),
  6: () => ({
    html: glowAt(540, 1240, 1000, 'alert') + dial(540, 1320, 1180, 'alert')
      + copy({ k: 'Para emergencias', alert: true, h: 'SOS con <em class="alert">un gesto.</em>', sub: 'Alarma para todo el grupo, con tu ubicación. Y mensajes rápidos que llegan aunque tengan la pantalla apagada.' })
      + ph(V.room({ kind: 'sos' }), { x: PX, y: 690 })
      + chip({ x: 40, y: 1290, icon: 'flag', title: 'Parada en la próxima', small: 'Mensaje rápido' })
      + chip({ r: 40, y: 1000, icon: 'sos', tone: 'alert', title: 'SOS de Yiris', small: 'A 120 m de ti' }),
  }),
  7: () => ({
    html: dial(540, 1320, 1180) + glowAt(540, 1300, 880)
      + copy({ k: 'Con señal, desde lejos', h: '¿Lejos? <em>Por internet.</em>', sub: 'Abre la frecu por internet y comparte el enlace. Quien está cerca sigue entrando por la Wi-Fi.' })
      + ph(sheetOver(V.room({ kind: 'net', host: true }), SH.invite({ net: true })), { x: PX, y: 650 })
      + chip({ x: 40, y: 820, icon: 'link', title: 'frecu.app/j/7KQ2X9', small: 'Invitación por enlace' })
      + chip({ r: 40, y: 950, icon: 'globe', title: 'Desde cualquier lugar', small: 'Con datos o Wi-Fi' }),
  }),
  8: () => {
    const F = [
      ['volume', 'Botón de volumen', 'Habla sin desbloquear el teléfono'],
      ['headset', 'Audífonos Bluetooth', 'O altavoz y auricular'],
      ['signal', 'Pantalla apagada', 'Sigue en segundo plano'],
      ['wind', 'Filtro de viento', 'Tu voz clara en la moto'],
      ['users', 'Hasta 6 personas', 'En la misma frecu'],
      ['regen', 'Se reconecta solo', 'Si alguien sale del rango y vuelve'],
      ['share', 'Comparte audio', 'Tu música para todo el grupo'],
      ['lock', 'Privada', 'Cifrada, no se graba ni se guarda'],
    ];
    return {
      html: glowAt(540, 300, 900) + glowAt(900, 1500, 700)
        + copy({ k: 'Hecho para la ruta', h: 'Todo lo que <em>necesita tu grupo.</em>' })
        + `<div class="pl-grid">${F.map(([ic, b, s]) => `<div class="pl-feat"><span class="ic">${I(ic)}</span><b>${b}</b><span>${s}</span></div>`).join('')}</div>`
        + '<div class="pl-sign"><canvas data-c="brand"></canvas><b>Frecu</b><span>frecu.app</span></div>',
    };
  },
  feature: () => ({
    feature: true,
    html: `<div class="ft">${dial(800, 250, 700)}${glowAt(800, 260, 520)}
      <div class="pl-copy"><span class="brand"><canvas data-c="brand"></canvas><b>Frecu</b></span>
        <h1>Todo tu grupo en la <em>misma frecu.</em></h1>
        <span class="pl-k"><i></i>Voz en grupo · sin internet · sin cobertura</span></div>
      ${ph(V.room({ kind: 'rx' }), { s: .7, x: 664, y: 46 })}</div>`,
  }),
};

const key = new URLSearchParams(location.search).get('s') || '1';
const slide = (SLIDES[key] || SLIDES[1])();
if (slide.lime) { document.documentElement.classList.add('lime-bg'); document.getElementById('slide').classList.add('lime'); }
if (slide.feature) document.documentElement.classList.add('feature');
installSprings(); Theme.refresh();
const host = document.getElementById('slide');
host.innerHTML = cast(slide.html);
host.querySelectorAll('.phone').forEach((p) => p.setAttribute('aria-hidden', 'true'));
hydrate(document);

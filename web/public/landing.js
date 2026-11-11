/* ==========================================================================
   FRECU · Landing — usa el motor y las pantallas del prototipo Portadora
   (engine.js, components.js y screens.js) para mostrar la app de verdad.
   ========================================================================== */

const $ = (s, r = document) => r.querySelector(s);
const $$ = (s, r = document) => [...r.querySelectorAll(s)];

/* ---------- Personas de la landing ----------
   El prototipo usa otro reparto; aquí la frecu es de Jorge, Yiris, Leo, Milagros, Aldair y Sandra. */
const PEOPLE = { 'Ana': 'Yiris', 'Andrés': 'Aldair', 'Sofi': 'Milagros', 'Marta': 'Sandra' };
const _node = node;
node = (name, ck, o) => _node(PEOPLE[name] || name, ck, o); // la malla (canvas) toma los nombres de aquí
Object.entries(PEOPLE).forEach(([a, b]) => { GEO[b] = GEO[a]; });
const _meshFor = meshFor;
meshFor = (kind) => { // la frecu va completa: Sandra ocupa el sexto lugar
  const ms = _meshFor(kind);
  if (['rx', 'tx', 'open', 'geo'].includes(kind) && !ms.nodes[4]) { ms.nodes[4] = node('Marta', 'p5'); if (GEO_KINDS.includes(kind)) applyGeo(ms); }
  return ms;
};
const PEOPLE_RE = new RegExp(`(?<!\\p{L})(${Object.keys(PEOPLE).join('|')})(?!\\p{L})`, 'gu');
const cast = (html) => html.replace(PEOPLE_RE, (m) => PEOPLE[m]); // textos y firmas en el HTML

/* ---------- Pantallas de la app dentro de los teléfonos ---------- */
const SCREEN = {
  rx: () => V.room({ kind: 'rx' }),
  tx: () => V.room({ kind: 'tx' }),
  open: () => V.room({ kind: 'open', route: 'bluetooth' }),
  geo: () => V.room({ kind: 'geo' }),
  create: () => V.create({}),
  scan: () => V.scan({ lock: true }),
};
function mount(host, k) {
  host.innerHTML = cast(phone(SCREEN[k]()));
  $$('button, input, [tabindex]', host).forEach((e) => { e.tabIndex = -1; });
  host.querySelector('.phone').setAttribute('aria-hidden', 'true');
  hydrate(host);
}

/* Héroe: recorre los estados de la frecu; un toque en las pestañas lo fija */
const Demo = {
  order: ['rx', 'tx', 'open'], i: 0, timer: null,
  init() {
    this.host = $('[data-demo]'); mount(this.host, 'rx');
    $$('[data-demo-k]').forEach((b) => b.addEventListener('click', () => { this.stop(); this.show(this.order.indexOf(b.dataset.demoK)); }));
    if (!REDUCED.on) this.timer = setInterval(() => this.show((this.i + 1) % this.order.length), 5200);
  },
  stop() { clearInterval(this.timer); this.timer = null; },
  show(i) {
    if (i === this.i) return; this.i = i;
    $$('[data-demo-k]').forEach((b, k) => { b.classList.toggle('on', k === i); b.setAttribute('aria-selected', k === i); });
    const old = this.host.querySelector('.view'); old && old.classList.add('fade');
    setTimeout(() => {
      mount(this.host, this.order[i]);
      const v = this.host.querySelector('.view'); v.classList.add('fade');
      requestAnimationFrame(() => requestAnimationFrame(() => v.classList.remove('fade')));
    }, REDUCED.on ? 0 : 260);
  },
};

/* ---------- Dibujantes propios de la landing ---------- */
const BRAND = { a: 2, b: 3, phase: .6, rot: 0, drift: .12 };
const MESH = meshFor('rx');

Object.assign(DRAW, {
  // Dial de radio detrás del teléfono: marcas, y ondas que salen cuando hay voz
  lpdial(cv, t) {
    const S = surface(cv); if (!S) return; const { c, w, h } = S; const cx = w / 2, cy = h / 2;
    const sig = Theme.c('signal'); const R = w * .47;
    for (let i = 0; i < 144; i++) {
      const a = i / 144 * TAU; const major = i % 12 === 0; const r1 = R + (major ? 14 : i % 3 ? 4 : 8);
      c.strokeStyle = ink(major ? .3 : .1); c.lineWidth = major ? 1.4 : 1;
      c.beginPath(); c.moveTo(cx + Math.cos(a) * R, cy + Math.sin(a) * R); c.lineTo(cx + Math.cos(a) * r1, cy + Math.sin(a) * r1); c.stroke();
    }
    c.strokeStyle = ink(.06); c.beginPath(); c.arc(cx, cy, R * .78, 0, TAU); c.stroke();
    // aguja de sintonía que deriva despacio
    const na = -Math.PI / 2 + Math.sin(t * .17) * .5;
    c.strokeStyle = rgba(sig, .9); c.lineWidth = 2; c.lineCap = 'round'; c.shadowColor = glow(sig); c.shadowBlur = 10;
    c.beginPath(); c.moveTo(cx + Math.cos(na) * (R - 10), cy + Math.sin(na) * (R - 10)); c.lineTo(cx + Math.cos(na) * (R + 22), cy + Math.sin(na) * (R + 22)); c.stroke(); c.shadowBlur = 0;
    for (let k = 0; k < 3; k++) { // portadora: ondas concéntricas
      const f = ((t * .16 + k / 3) % 1);
      c.strokeStyle = rgba(sig, (1 - f) * .14 * (Theme.mode === 'light' ? 2.4 : 1)); c.lineWidth = 1.2;
      c.beginPath(); c.arc(cx, cy, R * (.42 + f * .56), 0, TAU); c.stroke();
    }
  },
  // Círculo de quintas con la hora real de quien visita
  lpfifths(cv, t) {
    const S = surface(cv); if (!S) return; const d = new Date(); const k = .84;
    S.c.translate(S.w * (1 - k) / 2, S.h * (1 - k) / 2); S.c.scale(k, k);
    drawFifths(S.c, S.w, S.h, { hour: d.getHours(), minute: d.getMinutes() + d.getSeconds() / 60 }, t);
  },
  // Malla de la frecu: seis lugares, cada uno con su firma
  lpmesh(cv, t) {
    const S = surface(cv); if (!S) return; const k = S.w / 390;
    S.c.scale(k, k); drawMesh(S.c, 390, S.h / k, MESH, t);
  },
  // Intro: el splash del motor (portadora → onda → firma) a 1,75× y quieto antes de su fundido
  lpsplash(cv) {
    const S = surface(cv); if (!S) return; const k = Intro.k;
    const t = (performance.now() - Intro.t0) / 1000;
    S.c.scale(k, k); drawSplash(S.c, S.w / k, S.h / k, Math.min(t * 1.75, 4.6), BRAND);
  },
  // Firma de marca grande en el cierre
  lpbig(cv, t) {
    const S = surface(cv); if (!S) return; const { c, w, h } = S;
    const sig = Theme.c('signal'); const day = Theme.mode === 'light';
    const R = w * .36, N = 480, d = BRAND.phase + t * .05, lv = voice(t, 3);
    const pts = [];
    for (let i = 0; i <= N; i++) { const u = i / N * TAU; pts.push([w / 2 + Math.sin(2 * u + d) * R, h / 2 + Math.sin(3 * u) * R]); }
    c.lineCap = 'round'; c.lineJoin = 'round';
    const line = (from, to, col, a, lw) => { c.strokeStyle = rgba(col, a); c.lineWidth = lw; c.beginPath(); c.moveTo(...pts[from]); for (let i = from + 1; i <= to; i++) c.lineTo(...pts[i]); c.stroke(); };
    c.shadowColor = glow(sig); c.shadowBlur = 24 + 30 * lv;
    line(0, N, Theme.c('signal-fill') || sig, day ? .55 : .22 + .14 * lv, 3 + 2 * lv);
    c.shadowBlur = 0;
    const head = Math.floor(((t * .07) % 1) * N), L = 70; // cometa de fósforo
    for (let k = 0; k < L; k++) { const i = (head - k + N) % N; c.strokeStyle = rgba(day ? Theme.c('tx-1') : sig, (1 - k / L) * .8); c.lineWidth = 3; c.beginPath(); c.moveTo(...pts[i]); c.lineTo(...pts[i + 1]); c.stroke(); }
  },
});

/* ---------- Funciones ---------- */
const FEATS = [
  ['users', 'Hasta 6 personas', 'Todos oyen a todos en una malla directa entre teléfonos, sin un centro que se caiga.'],
  ['walkie', 'PTT o micrófono abierto', 'Mantén para hablar, como un radio. Con un toque, pasas a manos libres.'],
  ['lock', 'Con la pantalla apagada', 'La frecu sigue en el bolsillo y la manejas desde la notificación.'],
  ['headset', 'Bluetooth y altavoz', 'Audífonos o el intercomunicador del casco. Y auricular al acercarlo a la oreja.'],
  ['sos', 'SOS y mensajes rápidos', '«Me quedé atrás», «Parada en la próxima» o una alarma para todo el grupo.'],
  ['regen', 'Se reconecta solo', 'Si alguien sale del rango y vuelve, Frecu lo trae de vuelta a la frecu.'],
  ['wind', 'Voz clara con viento', 'Filtro de viento y ecualización pensados para moto, bici y montaña.'],
  ['globe', 'Por internet, con Pro', '¿Alguien va lejos? Con Frecu Pro, se une desde donde esté con un enlace. Requiere registro.', 'pro'],
];
function buildFeats() {
  $('[data-feats]').innerHTML = FEATS.map(([ic, t, d, pro]) => `<div class="lp-feat${pro ? ' pro' : ''}"><span class="fi">${I(ic)}</span>${pro ? '<span class="lp-pro t-label-s">Pro</span>' : ''}<b>${t}</b><p>${d}</p></div>`).join('');
}

/* ---------- La nota de ahora ---------- */
function updateNow() {
  const d = new Date(); const n = noteAt(d.getHours(), d.getMinutes());
  $('[data-now-note]').innerHTML = UI.note(n, 'big');
  $('[data-now-hz]').textContent = `${fmtHz(n.hz)} Hz`;
  $('[data-now-time]').textContent = `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')} · ${n.en}${n.oct}`;
}

/* ---------- Tema, barra y apariciones ---------- */
function bindChrome() {
  $('[data-theme-toggle]').addEventListener('click', () => {
    const t = document.documentElement.dataset.theme === 'light' ? 'dark' : 'light';
    document.documentElement.dataset.theme = t;
    try { localStorage.setItem('frecu-tema', t); } catch (e) { /* sin almacenamiento */ }
    $('meta[name="theme-color"]').content = t === 'light' ? '#EEF0EC' : '#060708';
  });
  const top = $('.lp-top');
  const onScroll = () => top.classList.toggle('scrolled', scrollY > 8);
  addEventListener('scroll', onScroll, { passive: true }); onScroll();

  const items = $$('.lp-sec-h, .lp-steps li, .lp-nota-vis, .lp-now, .lp-rules, .lp-feat, .lp-feat-phone, .lp-priv, .lp-end > :not(canvas)');
  if (REDUCED.on || !('IntersectionObserver' in window)) return;
  const ob = new IntersectionObserver((es) => es.forEach((e) => { if (e.isIntersecting) { e.target.classList.add('on'); ob.unobserve(e.target); } }), { rootMargin: '0px 0px -8% 0px' });
  items.forEach((el, i) => { el.classList.add('lp-in'); el.style.transitionDelay = `${(i % 4) * 70}ms`; ob.observe(el); });
}

/* ---------- Intro de arranque ----------
   Como frecu_intro.dart, acortada para web (~3 s): la portadora se pliega en la marca y
   aparece «Frecu» con su lema. Se salta con un clic, una tecla, la rueda o al deslizar. */
const SKIP = ['pointerdown', 'keydown', 'wheel', 'touchmove', 'scroll'];
const Intro = {
  k: 1, t0: 0, el: null, timer: null, done: false,
  start() {
    const html = document.documentElement;
    if (!html.classList.contains('lp-intro')) return; // tema.js decide (una vez por pestaña, sin movimiento reducido)
    try { sessionStorage.setItem('frecu-intro', '1'); } catch (e) { /* sin almacenamiento */ }
    Theme.refresh();
    const el = this.el = document.createElement('div');
    el.className = 'lp-intro-layer'; el.dataset.theme = 'dark'; el.setAttribute('aria-hidden', 'true');
    el.innerHTML = '<canvas data-c="lpsplash"></canvas><div class="lp-intro-mark"><b>Frecu</b><span>Voz de grupo. Sin internet.</span></div>';
    this.k = Math.min(1.4, Math.max(1, Math.min(innerWidth, innerHeight) / 640));
    el.style.setProperty('--k', this.k);
    document.body.appendChild(el);
    this.t0 = performance.now(); hydrate(el);
    this.end = this.end.bind(this);
    SKIP.forEach((ev) => addEventListener(ev, this.end, { passive: true }));
    this.timer = setTimeout(this.end, 2450);
  },
  end() {
    if (this.done) return; this.done = true; clearTimeout(this.timer);
    SKIP.forEach((ev) => removeEventListener(ev, this.end));
    const html = document.documentElement; html.classList.add('lp-intro-out');
    setTimeout(() => { this.el.remove(); html.classList.remove('lp-intro', 'lp-intro-out'); }, 650);
  },
};

/* ---------- Arranque ---------- */
function boot() {
  Intro.start();
  installSprings(); Theme.refresh();
  buildFeats(); updateNow(); setInterval(updateNow, 20000);
  Demo.init();
  $$('[data-screen-k]').forEach((h) => mount(h, h.dataset.screenK));
  hydrate(document);
  bindChrome();
  document.fonts && document.fonts.ready.then(() => $$('.seg').forEach((s) => placeSeg(s)));
}
document.readyState === 'loading' ? document.addEventListener('DOMContentLoaded', boot) : boot();

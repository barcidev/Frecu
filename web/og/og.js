/* FRECU · Imagen para compartir (web/public/og.png)
   Monta en la plantilla la pantalla de la frecu como el héroe de la landing
   (web/public/landing.js): mismo reparto de personas y mismo dial detrás. */

/* Personas de la landing: la frecu es de Jorge, Yiris, Leo, Milagros, Aldair y Sandra. */
const PEOPLE = { 'Ana': 'Yiris', 'Andrés': 'Aldair', 'Sofi': 'Milagros', 'Marta': 'Sandra' };
const _node = node;
node = (name, ck, o) => _node(PEOPLE[name] || name, ck, o);
Object.entries(PEOPLE).forEach(([a, b]) => { GEO[b] = GEO[a]; });
const _meshFor = meshFor;
meshFor = (kind) => { // la frecu va completa: Sandra ocupa el sexto lugar
  const ms = _meshFor(kind);
  if (kind === 'rx' && !ms.nodes[4]) ms.nodes[4] = node('Marta', 'p5');
  return ms;
};
const PEOPLE_RE = new RegExp(`(?<!\\p{L})(${Object.keys(PEOPLE).join('|')})(?!\\p{L})`, 'gu');
const cast = (html) => html.replace(PEOPLE_RE, (m) => PEOPLE[m]);

/* Dial de radio detrás del teléfono (DRAW.lpdial de landing.js, en tema de noche). */
DRAW.lpdial = (cv, t) => {
  const S = surface(cv); if (!S) return; const { c, w, h } = S; const cx = w / 2, cy = h / 2;
  const sig = Theme.c('signal'); const R = w * .47;
  for (let i = 0; i < 144; i++) {
    const a = i / 144 * TAU; const major = i % 12 === 0; const r1 = R + (major ? 14 : i % 3 ? 4 : 8);
    c.strokeStyle = ink(major ? .3 : .1); c.lineWidth = major ? 1.4 : 1;
    c.beginPath(); c.moveTo(cx + Math.cos(a) * R, cy + Math.sin(a) * R); c.lineTo(cx + Math.cos(a) * r1, cy + Math.sin(a) * r1); c.stroke();
  }
  c.strokeStyle = ink(.06); c.beginPath(); c.arc(cx, cy, R * .78, 0, TAU); c.stroke();
  const na = -Math.PI / 2 + Math.sin(t * .17) * .5;
  c.strokeStyle = rgba(sig, .9); c.lineWidth = 2; c.lineCap = 'round'; c.shadowColor = glow(sig); c.shadowBlur = 10;
  c.beginPath(); c.moveTo(cx + Math.cos(na) * (R - 10), cy + Math.sin(na) * (R - 10)); c.lineTo(cx + Math.cos(na) * (R + 22), cy + Math.sin(na) * (R + 22)); c.stroke(); c.shadowBlur = 0;
  for (let k = 0; k < 3; k++) { // portadora: ondas concéntricas
    const f = ((t * .16 + k / 3) % 1);
    c.strokeStyle = rgba(sig, (1 - f) * .14); c.lineWidth = 1.2;
    c.beginPath(); c.arc(cx, cy, R * (.42 + f * .56), 0, TAU); c.stroke();
  }
};

installSprings(); Theme.refresh();
document.querySelector('[data-og-phone]').innerHTML = cast(phone(V.room({ kind: 'rx' })));
hydrate(document);

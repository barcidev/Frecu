// Pruebas de la validación del enlace de invitación de /unirse.
// Uso: node --test web/test/   (sin dependencias)
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { leerInvitacion, UNIRSE_BASE, MENSAJES, MENSAJES_QR, resumenFrecu } from '../public/unirse.js';

const ID = '0123456789abcdef0123456789abcdef';

test('AC1: la base del invitado web es https://join.frecu.app', () => {
  assert.equal(UNIRSE_BASE, 'https://join.frecu.app');
});

test('AC4: un enlace de join.frecu.app lleva a su frecu con el fragmento tal cual', () => {
  const r = leerInvitacion(`https://join.frecu.app/j/${ID}#c=1234&n=Ruta%20del%20domingo`);
  assert.deepEqual(r, { ok: true, destino: `${UNIRSE_BASE}/j/${ID}#c=1234&n=Ruta%20del%20domingo` });
});

test('AC4: un enlace de cualquier host (workers.dev, frecu.app) va a join.frecu.app', () => {
  for (const host of ['https://frecu-cloud.cuenta.workers.dev', 'https://frecu.app', 'http://localhost:8787']) {
    const r = leerInvitacion(`${host}/j/${ID}#c=9876`);
    assert.equal(r.ok, true, host);
    assert.equal(r.destino, `${UNIRSE_BASE}/j/${ID}#c=9876`);
  }
});

test('AC4: acepta espacios alrededor, sin https:// y con / final', () => {
  assert.equal(leerInvitacion(`  join.frecu.app/j/${ID}#c=1  `).destino, `${UNIRSE_BASE}/j/${ID}#c=1`);
  assert.equal(leerInvitacion(`https://join.frecu.app/j/${ID}/#x=2&c=1`).destino, `${UNIRSE_BASE}/j/${ID}#x=2&c=1`);
});

test('AC4: el destino ignora la query del enlace pegado (solo id y fragmento)', () => {
  assert.equal(leerInvitacion(`https://join.frecu.app/j/${ID}?utm=x#c=1`).destino, `${UNIRSE_BASE}/j/${ID}#c=1`);
});

test('AC5: una ruta que no es /j/<32 hex> no es una invitación', () => {
  for (const t of [
    'https://frecu.app/',
    'https://frecu.app/privacidad',
    `https://join.frecu.app/x/${ID}#c=1`,
    `https://join.frecu.app/j/${ID.slice(1)}#c=1`,
    `https://join.frecu.app/j/${ID}0#c=1`,
    `https://join.frecu.app/j/${ID.toUpperCase()}#c=1`,
    `https://join.frecu.app/j/${ID}/extra#c=1`,
    'hola',
    `ftp://join.frecu.app/j/${ID}#c=1`,
    `javascript:alert(1)//j/${ID}#c=1`,
  ]) {
    assert.deepEqual(leerInvitacion(t), { ok: false, error: 'no-es-invitacion' }, t);
  }
});

test('AC5: sin c= en el fragmento le falta el código', () => {
  for (const t of [
    `https://join.frecu.app/j/${ID}`,
    `https://join.frecu.app/j/${ID}#`,
    `https://join.frecu.app/j/${ID}#n=Ruta`,
    `https://join.frecu.app/j/${ID}#c=`,
    `https://join.frecu.app/j/${ID}?c=1234`,
  ]) {
    assert.deepEqual(leerInvitacion(t), { ok: false, error: 'sin-codigo' }, t);
  }
});

test('AC5: vacío pide pegar el enlace', () => {
  assert.deepEqual(leerInvitacion(''), { ok: false, error: 'vacio' });
  assert.deepEqual(leerInvitacion('   '), { ok: false, error: 'vacio' });
  assert.deepEqual(leerInvitacion(undefined), { ok: false, error: 'vacio' });
});

test('AC5: los mensajes de error son los de la app', () => {
  assert.equal(MENSAJES['no-es-invitacion'], 'Ese enlace no es una invitación de Frecu.');
  assert.equal(MENSAJES['sin-codigo'], 'Al enlace le falta el código de la frecu.');
  assert.equal(MENSAJES.vacio, 'Pega primero el enlace de la invitación.');
});

test('AC5: un QR frecu://join con x y c lleva a su frecu por internet con c, n y name', () => {
  const qr = `frecu://join?h=192.168.43.1&p=47800&r=sala-1&c=4821&n=9&name=Ruta%20del%20domingo&ws=Frecu-AB12&wk=clave%20secreta&x=${ID}`;
  assert.deepEqual(leerInvitacion(qr), {
    ok: true,
    destino: `${UNIRSE_BASE}/j/${ID}#c=4821&n=9&name=Ruta%20del%20domingo`,
  });
});

test('AC5: sin n ni name el destino solo lleva el código, y no reenvía h, p, r, ws ni wk', () => {
  const r = leerInvitacion(`frecu://join?r=sala-1&c=1234&x=${ID}&ws=Red&wk=secreta`);
  assert.deepEqual(r, { ok: true, destino: `${UNIRSE_BASE}/j/${ID}#c=1234` });
  for (const k of ['h=', 'p=', 'r=', 'ws=', 'wk=', 'secreta']) assert.ok(!r.destino.includes(k), k);
});

test('AC5: codifica bien los valores (espacios, &, #, tildes y emojis)', () => {
  const nombre = 'Café & ruta #2 🚲';
  const qr = `frecu://join?c=${encodeURIComponent('a&b=c')}&name=${encodeURIComponent(nombre)}&x=${ID}`;
  const r = leerInvitacion(qr);
  assert.equal(r.ok, true);
  const frag = new URLSearchParams(r.destino.split('#')[1]);
  assert.equal(frag.get('c'), 'a&b=c');
  assert.equal(frag.get('name'), nombre);
  assert.equal(r.destino.split('#')[1], `c=a%26b%3Dc&name=${encodeURIComponent(nombre)}`);
});

test('AC5: name con solo espacios no viaja; los espacios del nombre se recortan', () => {
  assert.equal(leerInvitacion(`frecu://join?c=1&name=%20%20&x=${ID}`).destino, `${UNIRSE_BASE}/j/${ID}#c=1`);
  assert.equal(leerInvitacion(`frecu://join?c=1&name=%20Sala%20&x=${ID}`).destino, `${UNIRSE_BASE}/j/${ID}#c=1&name=Sala`);
});

test('AC5: acepta FRECU://JOIN en mayúsculas y espacios alrededor', () => {
  assert.equal(leerInvitacion(`  FRECU://join?c=7&x=${ID}  `).destino, `${UNIRSE_BASE}/j/${ID}#c=7`);
});

test('AC6: frecu://join sin x es una frecu solo de la red local', () => {
  for (const t of [
    'frecu://join?h=192.168.1.20&p=47800&r=sala-1&c=4821',
    'frecu://join?h=192.168.1.20&p=47800&r=sala-1&c=4821&x=',
  ]) {
    assert.deepEqual(leerInvitacion(t), { ok: false, error: 'solo-red-local' }, t);
  }
  assert.equal(MENSAJES['solo-red-local'], 'Esta frecu es solo de la red local: únete desde la app Frecu.');
  assert.equal(MENSAJES_QR['solo-red-local'], 'Esta frecu es solo de la red local: únete desde la app Frecu.');
});

test('AC6: frecu://join con x sin código, o con x que no es un id, no sirve', () => {
  assert.deepEqual(leerInvitacion(`frecu://join?x=${ID}`), { ok: false, error: 'sin-codigo' });
  assert.deepEqual(leerInvitacion(`frecu://join?x=${ID}&c=`), { ok: false, error: 'sin-codigo' });
  for (const x of [ID.toUpperCase(), ID.slice(1), `${ID}0`, 'hola']) {
    assert.deepEqual(leerInvitacion(`frecu://join?c=1&x=${x}`), { ok: false, error: 'no-es-invitacion' }, x);
  }
});

test('AC6: otros QR no son una invitación de Frecu', () => {
  for (const t of [
    `frecu://otra?c=1&x=${ID}`,
    `frecu:join?c=1&x=${ID}`,
    `frecux://join?c=1&x=${ID}`,
    'WIFI:T:WPA;S:Frecu;P:clave;;',
    'https://example.com/menu',
    '12345678',
  ]) {
    assert.deepEqual(leerInvitacion(t), { ok: false, error: 'no-es-invitacion' }, t);
  }
  assert.equal(MENSAJES_QR['no-es-invitacion'], 'Ese QR no es una invitación de Frecu.');
  assert.equal(MENSAJES_QR['sin-codigo'], 'A ese QR le falta el código de la frecu.');
});

test('AC3: resumenFrecu saca el nombre y la nota del destino para la tarjeta', () => {
  assert.deepEqual(resumenFrecu(`${UNIRSE_BASE}/j/${ID}#c=1&n=9&name=Ruta%20del%20domingo`), { nombre: 'Ruta del domingo', nota: 'La4' });
  assert.deepEqual(resumenFrecu(`${UNIRSE_BASE}/j/${ID}#c=1&n=18&name=Sala+2`), { nombre: 'Sala 2', nota: 'Fa♯5' });
  assert.deepEqual(resumenFrecu(`${UNIRSE_BASE}/j/${ID}#c=1&n=24`), { nombre: '', nota: '' });
  assert.deepEqual(resumenFrecu(`${UNIRSE_BASE}/j/${ID}#c=1&n=x`), { nombre: '', nota: '' });
  assert.deepEqual(resumenFrecu(`${UNIRSE_BASE}/j/${ID}`), { nombre: '', nota: '' });
});

test('AC7: el enlace corto join.frecu.app/<alias>#<código> lleva a join.frecu.app/<ALIAS>#<código>', () => {
  for (const t of [
    'https://join.frecu.app/7KQ2X9#4827',
    'join.frecu.app/7KQ2X9#4827',
    'join.frecu.app/7kq2x9#4827',
    'https://join.frecu.app/7KQ2X9/#4827',
    'https://join.frecu.app/7KQ2X9?utm=x#4827',
    '  JOIN.FRECU.APP/7kq2X9#4827  ',
    'https://frecu-cloud.cuenta.workers.dev/7KQ2X9#4827',
    'http://localhost:8787/7kq2x9#4827',
  ]) {
    assert.deepEqual(leerInvitacion(t), { ok: true, destino: `${UNIRSE_BASE}/7KQ2X9#4827` }, t);
  }
});

test('AC7: el alias suelto <alias>#<código> lleva a join.frecu.app/<ALIAS>#<código>', () => {
  for (const t of ['7KQ2X9#4827', '7kq2x9#4827', '  7Kq2x9#4827 ']) {
    assert.deepEqual(leerInvitacion(t), { ok: true, destino: `${UNIRSE_BASE}/7KQ2X9#4827` }, t);
  }
});

test('AC7: acepta el código como #c=<código>', () => {
  assert.equal(leerInvitacion('7KQ2X9#c=4827').destino, `${UNIRSE_BASE}/7KQ2X9#4827`);
  assert.equal(leerInvitacion('join.frecu.app/7kq2x9#c=4827').destino, `${UNIRSE_BASE}/7KQ2X9#4827`);
  assert.equal(leerInvitacion('https://join.frecu.app/7KQ2X9#c=4827&n=9').destino, `${UNIRSE_BASE}/7KQ2X9#4827`);
});

test('AC7: el alias sin código le falta el código de la frecu', () => {
  for (const t of [
    '7KQ2X9',
    '7KQ2X9#',
    '7KQ2X9#c=',
    '7KQ2X9#abcd',
    'join.frecu.app/7KQ2X9',
    'https://join.frecu.app/7KQ2X9#',
    'https://join.frecu.app/7KQ2X9?c=4827',
  ]) {
    assert.deepEqual(leerInvitacion(t), { ok: false, error: 'sin-codigo' }, t);
  }
  assert.equal(MENSAJES['sin-codigo'], 'Al enlace le falta el código de la frecu.');
});

test('AC7: lo que no es un alias de 6 caracteres del alfabeto no es una invitación', () => {
  for (const t of [
    'https://frecu.app/unirse#4827',
    'https://join.frecu.app/unirse#4827',
    'unirse#4827',
    'https://join.frecu.app/7KQ2X#4827',
    'https://join.frecu.app/7KQ2X9A#4827',
    'https://join.frecu.app/7KQ2X0#4827',
    'https://join.frecu.app/7KQ2XO#4827',
    'https://join.frecu.app/7KQ2X1#4827',
    'https://join.frecu.app/7KQ2XI#4827',
    'https://join.frecu.app/7KQ2XL#4827',
    'https://join.frecu.app/a/7KQ2X9#4827',
    'https://join.frecu.app/7KQ2X9/extra#4827',
    'ftp://join.frecu.app/7KQ2X9#4827',
    '7KQ2X#4827',
    '7KQ2X9A#4827',
    '7KQ 2X9#4827',
  ]) {
    assert.deepEqual(leerInvitacion(t), { ok: false, error: 'no-es-invitacion' }, t);
  }
});

test('AC7: /j/<id> sigue siendo el enlace largo y frecu://join sigue sirviendo', () => {
  assert.equal(leerInvitacion(`join.frecu.app/j/${ID}#c=4827`).destino, `${UNIRSE_BASE}/j/${ID}#c=4827`);
  assert.equal(leerInvitacion(`frecu://join?c=4827&x=${ID}`).destino, `${UNIRSE_BASE}/j/${ID}#c=4827`);
});

test('AC7: la tarjeta del escáner no inventa nombre ni nota con el enlace corto', () => {
  assert.deepEqual(resumenFrecu(`${UNIRSE_BASE}/7KQ2X9#4827`), { nombre: '', nota: '' });
});

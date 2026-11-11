// Pruebas de la validación del enlace de invitación de /unirse.
// Uso: node --test web/test/   (sin dependencias)
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { leerInvitacion, UNIRSE_BASE, MENSAJES } from '../public/unirse.js';

const ID = '0123456789abcdef0123456789abcdef';

test('la base del invitado web es https://unirse.frecu.app', () => {
  assert.equal(UNIRSE_BASE, 'https://unirse.frecu.app');
});

test('AC4: un enlace de unirse.frecu.app lleva a su frecu con el fragmento tal cual', () => {
  const r = leerInvitacion(`https://unirse.frecu.app/j/${ID}#c=1234&n=Ruta%20del%20domingo`);
  assert.deepEqual(r, { ok: true, destino: `${UNIRSE_BASE}/j/${ID}#c=1234&n=Ruta%20del%20domingo` });
});

test('AC4: un enlace de cualquier host (workers.dev, frecu.app) va a unirse.frecu.app', () => {
  for (const host of ['https://frecu-cloud.cuenta.workers.dev', 'https://frecu.app', 'http://localhost:8787']) {
    const r = leerInvitacion(`${host}/j/${ID}#c=9876`);
    assert.equal(r.ok, true, host);
    assert.equal(r.destino, `${UNIRSE_BASE}/j/${ID}#c=9876`);
  }
});

test('AC4: acepta espacios alrededor, sin https:// y con / final', () => {
  assert.equal(leerInvitacion(`  unirse.frecu.app/j/${ID}#c=1  `).destino, `${UNIRSE_BASE}/j/${ID}#c=1`);
  assert.equal(leerInvitacion(`https://unirse.frecu.app/j/${ID}/#x=2&c=1`).destino, `${UNIRSE_BASE}/j/${ID}#x=2&c=1`);
});

test('AC4: el destino ignora la query del enlace pegado (solo id y fragmento)', () => {
  assert.equal(leerInvitacion(`https://unirse.frecu.app/j/${ID}?utm=x#c=1`).destino, `${UNIRSE_BASE}/j/${ID}#c=1`);
});

test('AC5: una ruta que no es /j/<32 hex> no es una invitación', () => {
  for (const t of [
    'https://frecu.app/',
    'https://frecu.app/privacidad',
    `https://unirse.frecu.app/x/${ID}#c=1`,
    `https://unirse.frecu.app/j/${ID.slice(1)}#c=1`,
    `https://unirse.frecu.app/j/${ID}0#c=1`,
    `https://unirse.frecu.app/j/${ID.toUpperCase()}#c=1`,
    `https://unirse.frecu.app/j/${ID}/extra#c=1`,
    'hola',
    `ftp://unirse.frecu.app/j/${ID}#c=1`,
    `javascript:alert(1)//j/${ID}#c=1`,
  ]) {
    assert.deepEqual(leerInvitacion(t), { ok: false, error: 'no-es-invitacion' }, t);
  }
});

test('AC5: sin c= en el fragmento le falta el código', () => {
  for (const t of [
    `https://unirse.frecu.app/j/${ID}`,
    `https://unirse.frecu.app/j/${ID}#`,
    `https://unirse.frecu.app/j/${ID}#n=Ruta`,
    `https://unirse.frecu.app/j/${ID}#c=`,
    `https://unirse.frecu.app/j/${ID}?c=1234`,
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

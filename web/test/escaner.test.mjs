// Pruebas del lector de QR de /unirse: jsQR servido desde el propio sitio
// (web/public/vendor-qr/) lee el QR de invitación de la app.
// Uso: node --test web/test/*.test.mjs   (sin dependencias)
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import { leerInvitacion, UNIRSE_BASE } from '../public/unirse.js';

const require = createRequire(import.meta.url);
const ruta = (p) => new URL(p, import.meta.url);
const JSQR = ruta('../public/vendor-qr/jsQR.js');
const ID = '0123456789abcdef0123456789abcdef';

/** sha256 de `dist/jsQR.js` de jsqr@1.4.0 (paquete verificado con `npm view jsqr@1.4.0 dist.integrity`). */
const SHA256_JSQR_1_4_0 = 'bc40c8a15196236b2314db0856f72ca0b49980cd5413b8c852a7349f5fee0859';

/** Lee la matriz del QR de prueba (líneas de 0 y 1) y su texto (comentario «# Texto: …»). */
function qrDePrueba() {
  const lineas = readFileSync(ruta('./qr-invitacion.txt'), 'utf8').split('\n');
  const texto = lineas.find((l) => l.startsWith('# Texto: ')).slice('# Texto: '.length);
  const filas = lineas.filter((l) => /^[01]+$/.test(l));
  return { texto, filas };
}

/** Pinta la matriz en RGBA, `escala` px por módulo y 4 módulos de margen blanco. */
function imagen(filas, escala = 6) {
  const n = filas.length + 8;
  const lado = n * escala;
  const data = new Uint8ClampedArray(lado * lado * 4).fill(255);
  filas.forEach((fila, y) => {
    [...fila].forEach((m, x) => {
      if (m !== '1') return;
      for (let dy = 0; dy < escala; dy++) {
        for (let dx = 0; dx < escala; dx++) {
          const i = (((y + 4) * escala + dy) * lado + (x + 4) * escala + dx) * 4;
          data[i] = data[i + 1] = data[i + 2] = 0;
        }
      }
    });
  });
  return { data, width: lado, height: lado };
}

test('AC7: vendor-qr/jsQR.js es dist/jsQR.js de jsqr@1.4.0, con su licencia Apache-2.0', () => {
  const sha = createHash('sha256').update(readFileSync(JSQR)).digest('hex');
  assert.equal(sha, SHA256_JSQR_1_4_0);
  const licencia = readFileSync(ruta('../public/vendor-qr/LICENSE'), 'utf8');
  assert.match(licencia, /Apache License\s+Version 2\.0/);
});

test('AC7: jsQR lee el QR frecu://join de la app y lleva a su frecu por internet', () => {
  const jsQR = require(fileURLToPath(JSQR));
  const { texto, filas } = qrDePrueba();
  const { data, width, height } = imagen(filas);
  const leido = jsQR(data, width, height, { inversionAttempts: 'dontInvert' });
  assert.ok(leido, 'jsQR no encontró el QR');
  assert.equal(leido.data, texto);
  assert.deepEqual(leerInvitacion(leido.data), {
    ok: true,
    destino: `${UNIRSE_BASE}/j/${ID}#c=4821&n=9&name=Ruta%20del%20domingo`,
  });
});

test('AC7: jsQR no inventa un QR en una imagen sin código', () => {
  const jsQR = require(fileURLToPath(JSQR));
  const lado = 240;
  const data = new Uint8ClampedArray(lado * lado * 4).fill(200);
  assert.equal(jsQR(data, lado, lado), null);
});

test('AC7: con BarcodeDetector (qr_code) el escáner no carga jsQR', async () => {
  const { elegirLector } = await import('../public/escaner.js');
  class BarcodeDetector {
    static async getSupportedFormats() { return ['qr_code', 'ean_13']; }
    constructor(o) { assert.deepEqual(o, { formats: ['qr_code'] }); }
    async detect() { return [{ rawValue: 'frecu://join?c=1' }]; }
  }
  let cargado = false;
  const lector = await elegirLector({ BarcodeDetector, cargarJsQR: async () => { cargado = true; } });
  assert.equal(await lector({}), 'frecu://join?c=1');
  assert.equal(cargado, false);
});

test('AC7: sin BarcodeDetector, o sin qr_code, carga jsQR y lee con él', async () => {
  const { elegirLector } = await import('../public/escaner.js');
  const jsQR = require(fileURLToPath(JSQR));
  const { texto, filas } = qrDePrueba();
  const img = imagen(filas);
  const canvas = { width: img.width, height: img.height };
  const ctx = { getImageData: () => img };
  class SoloEan { static async getSupportedFormats() { return ['ean_13']; } }
  for (const BarcodeDetector of [undefined, SoloEan]) {
    let cargas = 0;
    const lector = await elegirLector({ BarcodeDetector, cargarJsQR: async () => { cargas++; return jsQR; } });
    assert.equal(cargas, 1);
    assert.equal(await lector(canvas, ctx), texto);
  }
});

test('AC8: sin BarcodeDetector ni jsQR no hay lector', async () => {
  const { elegirLector } = await import('../public/escaner.js');
  assert.equal(await elegirLector({ BarcodeDetector: undefined, cargarJsQR: async () => { throw new Error('404'); } }), null);
  assert.equal(await elegirLector({ BarcodeDetector: undefined, cargarJsQR: async () => undefined }), null);
});

test('AC2: el cuadro que se decodifica se reduce a 640 px de lado mayor, sin agrandar', async () => {
  const { medidasReducidas, PAUSA_MS } = await import('../public/escaner.js');
  assert.deepEqual(medidasReducidas(1920, 1080), { ancho: 640, alto: 360 });
  assert.deepEqual(medidasReducidas(720, 1280), { ancho: 360, alto: 640 });
  assert.deepEqual(medidasReducidas(320, 240), { ancho: 320, alto: 240 });
  assert.ok(PAUSA_MS >= 100 && PAUSA_MS <= 125, 'entre 8 y 10 lecturas por segundo');
});

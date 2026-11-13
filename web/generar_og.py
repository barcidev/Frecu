#!/usr/bin/env python3
"""Genera la imagen para compartir de frecu.app y el ícono de iPhone.

Uso, desde la raíz del repositorio (macOS, con Google Chrome instalado):
    python3 web/generar_og.py              # reescribe og.png y apple-touch-icon.png
    python3 web/generar_og.py --comprobar  # sale con 1 si falta alguno o no tiene su tamaño

- `web/public/og.png` (1200 × 630): Chrome sin interfaz captura la plantilla
  `web/og/og.html`, que usa las fuentes, los estilos y el motor del prototipo de
  `web/public/`. Se sirve `web/` en 127.0.0.1 mientras dura la captura, y
  `--virtual-time-budget` deja que carguen las fuentes y corran unos cuadros.
- `web/public/apple-touch-icon.png` (180 × 180): `sips` reduce
  `docs/marca/frecu-icono-512.png` (sin canal alfa, como el de la App Store).
"""
import functools
import http.server
import struct
import subprocess
import sys
import tempfile
import threading
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
WEB = RAIZ / 'web'
PUB = WEB / 'public'
OG = PUB / 'og.png'
TOUCH = PUB / 'apple-touch-icon.png'
ICONO = RAIZ / 'docs' / 'marca' / 'frecu-icono-512.png'
CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
TAMANOS = {OG: (1200, 630), TOUCH: (180, 180)}


def tamano_png(ruta: Path):
    """Ancho y alto de un PNG (cabecera IHDR), o None si no es un PNG."""
    try:
        cab = ruta.read_bytes()[:24]
    except OSError:
        return None
    if cab[:8] != b'\x89PNG\r\n\x1a\n' or cab[12:16] != b'IHDR':
        return None
    return struct.unpack('>II', cab[16:24])


class _Silencioso(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


def capturar_og():
    manejador = functools.partial(_Silencioso, directory=str(WEB))
    servidor = http.server.ThreadingHTTPServer(('127.0.0.1', 0), manejador)
    hilo = threading.Thread(target=servidor.serve_forever, daemon=True)
    hilo.start()
    try:
        url = f'http://127.0.0.1:{servidor.server_address[1]}/og/og.html'
        with tempfile.TemporaryDirectory() as tmp:
            subprocess.run([
                CHROME, '--headless=new', '--disable-gpu', '--hide-scrollbars',
                '--force-device-scale-factor=1', '--window-size=1200,630',
                '--virtual-time-budget=4000', f'--user-data-dir={tmp}',
                f'--screenshot={OG}', url,
            ], check=True, capture_output=True, timeout=120)
    finally:
        servidor.shutdown()
        servidor.server_close()


def icono_iphone():
    subprocess.run(['sips', '-z', '180', '180', str(ICONO), '--out', str(TOUCH)],
                   check=True, capture_output=True)


def comprobar() -> int:
    fallos = 0
    for ruta, esperado in TAMANOS.items():
        real = tamano_png(ruta)
        nombre = ruta.relative_to(RAIZ)
        if real != esperado:
            print(f'{nombre}: se esperaba un PNG de {esperado[0]} × {esperado[1]}, '
                  f'hay {"nada" if real is None else f"{real[0]} × {real[1]}"}: '
                  'ejecuta python3 web/generar_og.py', file=sys.stderr)
            fallos += 1
        else:
            print(f'{nombre}: {real[0]} × {real[1]}')
    return 1 if fallos else 0


def main():
    if '--comprobar' in sys.argv[1:]:
        sys.exit(comprobar())
    capturar_og()
    icono_iphone()
    for ruta in TAMANOS:
        print(f'Escrito {ruta.relative_to(RAIZ)}')
    sys.exit(comprobar())


if __name__ == '__main__':
    main()

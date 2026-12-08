#!/usr/bin/env python3
"""Genera las imágenes de la ficha de Google Play.

Uso, desde la raíz del repositorio (macOS, con Google Chrome instalado):
    python3 web/generar_tienda.py              # reescribe docs/marca/tienda/play/*.png
    python3 web/generar_tienda.py --comprobar  # sale con 1 si falta alguna o no tiene su tamaño

Chrome sin interfaz captura la plantilla `web/tienda/play.html`, que monta las
pantallas del prototipo Portadora (el mismo motor de frecu.app) en láminas con
titular. Se sirve `web/` en 127.0.0.1 mientras dura la captura.

- `01-…08-*.png` (1080 × 1920): capturas de teléfono, en el orden de la ficha.
- `grafico-funciones.png` (1024 × 500): gráfico de funciones.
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
SALIDA = RAIZ / 'docs' / 'marca' / 'tienda' / 'play'
CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
TEL = (1080, 1920)
LAMINAS = {
    '1': ('01-misma-frecu.png', TEL),
    '2': ('02-manten-y-habla.png', TEL),
    '3': ('03-sin-internet.png', TEL),
    '4': ('04-escanea-y-entra.png', TEL),
    '5': ('05-nadie-atras.png', TEL),
    '6': ('06-sos.png', TEL),
    '7': ('07-por-internet.png', TEL),
    '8': ('08-funciones.png', TEL),
    'feature': ('grafico-funciones.png', (1024, 500)),
}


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


def capturar(solo=None):
    SALIDA.mkdir(parents=True, exist_ok=True)
    manejador = functools.partial(_Silencioso, directory=str(WEB))
    servidor = http.server.ThreadingHTTPServer(('127.0.0.1', 0), manejador)
    threading.Thread(target=servidor.serve_forever, daemon=True).start()
    try:
        base = f'http://127.0.0.1:{servidor.server_address[1]}/tienda/play.html'
        for clave, (nombre, (ancho, alto)) in LAMINAS.items():
            if solo and clave not in solo:
                continue
            with tempfile.TemporaryDirectory() as tmp:
                subprocess.run([
                    CHROME, '--headless=new', '--disable-gpu', '--hide-scrollbars',
                    '--force-device-scale-factor=1', f'--window-size={ancho},{alto}',
                    '--virtual-time-budget=5000', f'--user-data-dir={tmp}',
                    f'--screenshot={SALIDA / nombre}', f'{base}?s={clave}',
                ], check=True, capture_output=True, timeout=120)
            print(f'Escrito {(SALIDA / nombre).relative_to(RAIZ)}')
    finally:
        servidor.shutdown()
        servidor.server_close()


def comprobar() -> int:
    fallos = 0
    for nombre, esperado in LAMINAS.values():
        ruta = SALIDA / nombre
        real = tamano_png(ruta)
        if real != esperado:
            print(f'{ruta.relative_to(RAIZ)}: se esperaba un PNG de {esperado[0]} × {esperado[1]}, '
                  f'hay {"nada" if real is None else f"{real[0]} × {real[1]}"}: '
                  'ejecuta python3 web/generar_tienda.py', file=sys.stderr)
            fallos += 1
    return 1 if fallos else 0


def main():
    args = sys.argv[1:]
    if '--comprobar' in args:
        sys.exit(comprobar())
    capturar(set(args) or None)
    sys.exit(comprobar())


if __name__ == '__main__':
    main()

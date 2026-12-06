#!/usr/bin/env python3
"""Genera las páginas legales de web/public desde docs/ con el estilo de la landing:
privacidad.html desde docs/privacidad.md y terminos.html desde docs/terminos.md.

Uso, desde la raíz del repositorio:
    python3 web/generar_privacidad.py              # reescribe las páginas
    python3 web/generar_privacidad.py --comprobar  # sale con 1 si alguna no está al día

Las notas para quien edita (citas «>») no se publican. Los datos por completar
entre corchetes se resaltan para que no se publiquen sin llenar. Los correos del
texto salen como enlaces mailto:.
"""
import html
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]


class Pagina:
    """Una página legal: fuente en docs/, destino en web/public/ y su ficha."""

    def __init__(self, nombre: str, titulo: str, descripcion: str):
        self.ruta = nombre
        self.fuente = RAIZ / 'docs' / f'{nombre}.md'
        self.destino = RAIZ / 'web' / 'public' / f'{nombre}.html'
        self.titulo = titulo
        self.descripcion = descripcion


PAGINAS = [
    Pagina('privacidad', 'Política de privacidad',
           'Cómo trata Frecu tus datos: cuenta opcional, sin analítica propia y sin grabar audio.'),
    Pagina('terminos', 'Términos de uso',
           'Las reglas para usar Frecu y Frecu Pro: suscripción, uso aceptable, SOS y responsabilidad.'),
]

# Títulos con ancla fija: las tiendas enlazan aquí para borrar la cuenta
# (Google Play › Eliminación de cuentas: frecu.app/privacidad#cuenta).
ANCLAS = {'Cuenta (opcional)': 'cuenta', 'Account (optional)': 'account'}


def inline(t: str) -> str:
    t = html.escape(t, quote=False)
    t = re.sub(r'\*\*(.+?)\*\*', r'<strong>\1</strong>', t)
    t = re.sub(r'`(.+?)`', r'<code>\1</code>', t)
    t = re.sub(r'\[([^\]]+)\](?!\()', r'<span class="todo">[\1]</span>', t)
    t = re.sub(r'(?<![\w.@/:-])([\w.+-]+@[\w-]+(?:\.[\w-]+)+)', r'<a href="mailto:\1">\1</a>', t)
    return t


def bloque(md: str) -> str:
    out, lista, tabla = [], False, []

    def cerrar():
        nonlocal lista, tabla
        if lista:
            out.append('</ul>')
            lista = False
        if tabla:
            filas = [f for f in tabla if not re.match(r'^\|[\s:|-]+\|$', f)]
            celdas = [[c.strip() for c in f.strip('|').split('|')] for f in filas]
            cab = ''.join(f'<th>{inline(c)}</th>' for c in celdas[0])
            cuerpo = ''.join('<tr>' + ''.join(f'<td>{inline(c)}</td>' for c in f) + '</tr>' for f in celdas[1:])
            out.append(f'<table><thead><tr>{cab}</tr></thead><tbody>{cuerpo}</tbody></table>')
            tabla = []

    parrafo = []

    def soltar():
        if parrafo:
            out.append('<p>' + '<br>'.join(inline(l) for l in parrafo) + '</p>')
            parrafo.clear()

    for linea in md.splitlines():
        l = linea.rstrip()
        if l.startswith('>'):
            continue
        if not l:
            soltar(); cerrar(); continue
        if l.startswith('|'):
            soltar(); tabla.append(l); continue
        if l.startswith('- '):
            soltar()
            if not lista:
                out.append('<ul>'); lista = True
            out.append(f'<li>{inline(l[2:])}</li>'); continue
        m = re.match(r'^(#{1,3}) (.+)$', l)
        if m:
            soltar(); cerrar()
            n = len(m.group(1))
            ancla = ANCLAS.get(m.group(2))
            id_ = f' id="{ancla}"' if ancla else ''
            out.append(f'<h{n}{id_}>{inline(m.group(2))}</h{n}>'); continue
        cerrar(); parrafo.append(l)
    soltar(); cerrar()
    return '\n'.join(out)


def generar(pagina: Pagina) -> str:
    es, en = pagina.fuente.read_text(encoding='utf-8').split('\n---\n', 1)
    titulo, descripcion, ruta = pagina.titulo, pagina.descripcion, pagina.ruta
    cuerpo = (bloque(es) + '\n<hr id="en">\n<div lang="en">' + bloque(en) + '</div>')
    return f'''<!doctype html>
<html lang="es" data-theme="dark">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>{titulo} · Frecu</title>
<meta name="description" content="{descripcion}">
<link rel="canonical" href="https://frecu.app/{ruta}">
<meta name="theme-color" content="#060708">
<meta property="og:site_name" content="Frecu">
<meta property="og:locale" content="es_CO">
<meta property="og:type" content="website">
<meta property="og:url" content="https://frecu.app/{ruta}">
<meta property="og:title" content="{titulo} · Frecu">
<meta property="og:description" content="{descripcion}">
<meta property="og:image" content="https://frecu.app/og.png">
<link rel="icon" href="favicon.svg" type="image/svg+xml">
<link rel="apple-touch-icon" href="apple-touch-icon.png">
<script src="tema.js"></script>
<link rel="stylesheet" href="fuentes.css">
<link rel="stylesheet" href="vendor/base.css">
<link rel="stylesheet" href="vendor/screens.css">
<link rel="stylesheet" href="landing.css">
</head>
<body>
<header class="lp-top scrolled">
  <div class="lp-wrap lp-top-in">
    <a class="lp-brand" href="./" aria-label="Frecu, inicio"><img src="favicon.svg" alt="" width="30" height="30"><b>Frecu</b></a>
    <div class="lp-top-r"><a class="lp-nav-a" href="#en" lang="en">English</a></div>
  </div>
</header>
<main class="lp-prose">
<span class="kicker t-label"><i></i>Legal</span>
{cuerpo}
</main>
<footer class="lp-foot"><div class="lp-wrap lp-foot-in"><a class="lp-brand" href="./"><b>Frecu</b></a><nav aria-label="Enlaces legales"><a href="/privacidad">Privacidad</a><a href="/terminos">Términos</a></nav><span class="t-label-s c3">Hecho en Colombia&nbsp;· Un producto de <a href="https://palyris.com/">Palyris</a>&nbsp;· ©&nbsp;2026&nbsp;Frecu</span></div></footer>
</body>
</html>
'''


def main():
    comprobar = '--comprobar' in sys.argv[1:]
    desfasadas = 0
    for pagina in PAGINAS:
        html_ = generar(pagina)
        destino = pagina.destino.relative_to(RAIZ)
        if comprobar:
            actual = pagina.destino.read_text(encoding='utf-8') if pagina.destino.exists() else ''
            if actual != html_:
                print(f'{destino} no está al día con {pagina.fuente.relative_to(RAIZ)}: '
                      'ejecuta python3 web/generar_privacidad.py', file=sys.stderr)
                desfasadas += 1
            else:
                print(f'{destino} está al día')
            continue
        pagina.destino.write_text(html_, encoding='utf-8')
        print(f'Escrito {destino}')
    if desfasadas:
        sys.exit(1)


if __name__ == '__main__':
    main()

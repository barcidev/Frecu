#!/usr/bin/env python3
"""Genera privacidad.html desde docs/privacidad.md con el estilo de la landing.

Uso, desde la raíz del repositorio:
    python3 docs/diseno/landing/generar_privacidad.py

Las notas para quien edita (citas «>») no se publican. Los datos por completar
entre corchetes se resaltan para que no se publiquen sin llenar.
"""
import html
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[3]
FUENTE = RAIZ / 'docs' / 'privacidad.md'
DESTINO = Path(__file__).resolve().parent / 'privacidad.html'


def inline(t: str) -> str:
    t = html.escape(t, quote=False)
    t = re.sub(r'\*\*(.+?)\*\*', r'<strong>\1</strong>', t)
    t = re.sub(r'`(.+?)`', r'<code>\1</code>', t)
    t = re.sub(r'\[([^\]]+)\](?!\()', r'<span class="todo">[\1]</span>', t)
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
            out.append(f'<h{n}>{inline(m.group(2))}</h{n}>'); continue
        cerrar(); parrafo.append(l)
    soltar(); cerrar()
    return '\n'.join(out)


def main():
    es, en = FUENTE.read_text(encoding='utf-8').split('\n---\n', 1)
    cuerpo = (bloque(es) + '\n<hr id="en">\n<div lang="en">' + bloque(en) + '</div>')
    plantilla = f'''<!doctype html>
<html lang="es" data-theme="dark">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>Política de privacidad · Frecu</title>
<meta name="description" content="Cómo trata Frecu tus datos: sin cuentas, sin analítica y sin grabar audio.">
<meta name="theme-color" content="#060708">
<link rel="icon" href="favicon.svg" type="image/svg+xml">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Archivo:wdth,wght@62..125,100..900&family=Martian+Mono:wdth,wght@75..112.5,100..800&family=Doto:wght,ROND@100..900,0..100&display=swap">
<link rel="stylesheet" href="../prototipo/base.css">
<link rel="stylesheet" href="landing.css">
<script>
  (() => {{ let t = null; try {{ t = localStorage.getItem('frecu-tema'); }} catch (e) {{}}
    if (!t) t = matchMedia('(prefers-color-scheme: light)').matches ? 'light' : 'dark';
    document.documentElement.dataset.theme = t; }})();
</script>
</head>
<body>
<header class="lp-top scrolled">
  <div class="lp-wrap lp-top-in">
    <a class="lp-brand" href="./" aria-label="Frecu, inicio"><img src="favicon.svg" alt="" width="30" height="30"><b>frecu</b></a>
    <div class="lp-top-r"><a class="lp-nav-a" href="#en" lang="en">English</a></div>
  </div>
</header>
<main class="lp-prose">
<span class="kicker t-label"><i></i>Legal</span>
{cuerpo}
</main>
<footer class="lp-foot"><div class="lp-wrap lp-foot-in"><a class="lp-brand" href="./"><b>frecu</b></a><span class="t-label-s c3">Hecho en Colombia · © 2026 Frecu</span></div></footer>
</body>
</html>
'''
    DESTINO.write_text(plantilla, encoding='utf-8')
    print(f'Escrito {DESTINO.relative_to(RAIZ)}')


if __name__ == '__main__':
    main()

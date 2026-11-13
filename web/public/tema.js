/* FRECU · Tema antes del primer pintado
   Se carga sin `defer` en <head>, antes de los estilos, para que no parpadee.
   Lo elegido por la persona; si no, el del sistema (Auto, como en Ajustes de la app). */
(() => { let t = null; try { t = localStorage.getItem('frecu-tema'); } catch (e) {}
  if (!t) t = matchMedia('(prefers-color-scheme: light)').matches ? 'light' : 'dark';
  document.documentElement.dataset.theme = t; })();

/* Intro de arranque (solo en páginas con data-intro: la landing). Se decide aquí, antes
   del primer pintado, para que el contenido no asome antes de la capa; la capa la crea
   landing.js. Una vez por pestaña y nunca con movimiento reducido. Si landing.js no
   llega en 4 s, el contenido se ve igual. */
(() => { const h = document.documentElement; if (!h.hasAttribute('data-intro')) return;
  let vista = null; try { vista = sessionStorage.getItem('frecu-intro'); } catch (e) {}
  if (vista || matchMedia('(prefers-reduced-motion: reduce)').matches) return;
  h.classList.add('lp-intro');
  setTimeout(() => { if (!document.querySelector('.lp-intro-layer')) h.classList.remove('lp-intro'); }, 4000); })();

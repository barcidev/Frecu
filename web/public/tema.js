/* FRECU · Tema antes del primer pintado
   Se carga sin `defer` en <head>, antes de los estilos, para que no parpadee.
   Lo elegido por la persona; si no, el del sistema (Auto, como en Ajustes de la app). */
(() => { let t = null; try { t = localStorage.getItem('frecu-tema'); } catch (e) {}
  if (!t) t = matchMedia('(prefers-color-scheme: light)').matches ? 'light' : 'dark';
  document.documentElement.dataset.theme = t; })();

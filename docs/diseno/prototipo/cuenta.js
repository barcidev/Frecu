/* ==========================================================================
   Frecu · Cuenta con Google y Apple — prototipo
   Página aparte: reutiliza engine.js, components.js, screens.js,
   compartir-audio.js y pro.js sin tocarlos (su galería se reemplaza aquí).
   ========================================================================== */

const APPLE_LOGO = '<svg class="brand-ic" viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" d="M16.4 12.6c0-2.4 2-3.6 2.1-3.6-1.1-1.7-2.9-1.9-3.5-1.9-1.5-.2-2.9.9-3.7.9-.8 0-1.9-.9-3.2-.8-1.6 0-3.2 1-4 2.4-1.7 3-.4 7.4 1.2 9.8.8 1.2 1.8 2.5 3 2.4 1.2 0 1.7-.8 3.1-.8 1.5 0 1.9.8 3.2.8 1.3 0 2.2-1.2 3-2.4.9-1.4 1.3-2.7 1.3-2.8-.1 0-2.5-1-2.5-4zM14 5.6c.7-.8 1.1-1.9 1-3-1 0-2.1.7-2.8 1.5-.6.7-1.2 1.8-1 2.9 1.1.1 2.1-.6 2.8-1.4z"/></svg>';
const GOOGLE_LOGO = '<svg class="brand-ic" viewBox="0 0 24 24" aria-hidden="true"><path fill="#4285F4" d="M22.5 12.2c0-.8-.1-1.5-.2-2.2H12v4.2h5.9a5 5 0 0 1-2.2 3.3v2.7h3.5c2.1-1.9 3.3-4.7 3.3-8z"/><path fill="#34A853" d="M12 23c3 0 5.4-1 7.2-2.7l-3.5-2.7c-1 .7-2.2 1-3.7 1-2.9 0-5.3-1.9-6.2-4.5H2.2v2.8A11 11 0 0 0 12 23z"/><path fill="#FBBC05" d="M5.8 14.1a6.6 6.6 0 0 1 0-4.2V7.1H2.2a11 11 0 0 0 0 9.8z"/><path fill="#EA4335" d="M12 5.4c1.6 0 3.1.6 4.2 1.7l3.1-3.1A11 11 0 0 0 2.2 7.1l3.6 2.8C6.7 7.3 9.1 5.4 12 5.4z"/></svg>';

ICONS.user = '<circle cx="12" cy="8.5" r="4"/><path d="M4.5 20.5a7.5 7.5 0 0 1 15 0"/>';
ICONS.trash = '<path d="M4.5 7h15M9.5 7V4.5h5V7M6.5 7l1 13h9l1-13M10 11v5.5M14 11v5.5"/>';
ICONS.devices = '<rect x="2.5" y="5" width="12" height="14" rx="2.5"/><rect x="15.5" y="8" width="6" height="11" rx="1.6"/><path d="M7.5 16h2"/>';

const ACC = { name: 'Jorge Palacio', first: 'Jorge', mail: 'jorge.p@gmail.com', relay: 'x7k2m9q4pd@privaterelay.appleid.com' };

/* ---------- Botones de marca (guías de Apple y Google) ---------- */
const appleBtn = (o = {}) => `<button class="sso sso-apple ${o.cls || ''}">${APPLE_LOGO}<span>${o.label || 'Continuar con Apple'}</span></button>`;
const googleBtn = (o = {}) => `<button class="sso sso-google ${o.cls || ''}">${GOOGLE_LOGO}<span>${o.label || 'Continuar con Google'}</span></button>`;
/* En iPhone va primero Apple; en Android, Google. Los dos con el mismo tamaño. */
const ssoPair = (os, o = {}) => (os === 'ios' ? appleBtn(o) + googleBtn(o) : googleBtn(o) + appleBtn(o));

/* ---------- Bienvenida · paso de cuenta (02 / 04) ---------- */
function accountStep(o = {}) {
  const os = o.os || 'android';
  const err = o.state === 'error'
    ? UI.banner('alert', 'alert', '<b>No se pudo entrar.</b> Intenta otra vez o sigue sin cuenta.', { close: false })
    : o.state === 'nonet'
      ? UI.banner('warn', 'globeOff', '<b>Sin internet.</b> Para entrar necesitas conexión. Sigue sin cuenta y entra luego desde Frecu Pro.', { close: false })
      : '';
  return `<section class="view v-account ${err ? 'has-msg' : ''}" data-screen="account">
    <div class="topline" style="padding-left:10px">${UI.ibtn('back', { cls: 'ghost s40', attrs: 'data-back' })}${UI.steps(4, 1)}<span class="t-label-s c3">02 / 04</span></div>
    <div class="acc-hero"><span class="acc-ph">${UI.sig(ACC.first, { size: 64, mode: 'speak', level: 'soft' })}<small>iPhone</small></span><span class="acc-link"></span><span class="acc-ph">${UI.sig(ACC.first, { size: 64, mode: 'speak', level: 'soft' })}<small>Android</small></span></div>
    <div class="pad"><span class="kicker t-label"><i></i>Opcional</span>
      <h1 class="h-screen" style="margin-top:12px">Lleva tu Frecu a cualquier teléfono.</h1>
      <p class="p-screen" style="margin-top:10px">Las frecus cercanas funcionan igual sin cuenta. Con una:</p></div>
    <div class="acc-ben pad">
      <div>${I('devices', 's18')}<span><b>Tu Pro te sigue</b>En iPhone y Android, aunque cambies de teléfono.</span></div>
      <div>${I('globe', 's18')}<span><b>Abre frecus por internet</b>Para hablar con tu grupo aunque estén lejos.</span></div>
    </div>
    <div class="dock">${err}<div class="sso-col">${ssoPair(os)}</div>
      <button class="btn btn-ghost"><span class="lbl">Ahora no</span></button>
      <p class="acc-legal">Solo guardamos tu nombre, tu correo y tu Pro. <u>Privacidad</u></p></div></section>`;
}

/* ---------- Diálogos del sistema ---------- */
function appleSheet() {
  return `<div class="sys-scrim"></div><div class="ap-sheet"><div class="ap-h">${APPLE_LOGO}<b>Iniciar sesión con Apple</b><span class="ap-x">✕</span></div>
    <div class="ap-app"><span class="ap-ic"><canvas data-c="brand"></canvas></span><b>Frecu</b></div>
    <div class="ap-grp"><div class="ap-row"><span class="ap-l">Nombre</span><span>${ACC.name}</span></div></div>
    <div class="ap-grp"><div class="ap-row sel"><span class="ap-rd"></span><span>Compartir mi correo<small>${ACC.mail.replace('gmail.com', 'icloud.com')}</small></span></div>
      <div class="ap-row"><span class="ap-rd off"></span><span>Ocultar mi correo<small>Se reenvía a tu correo</small></span></div></div>
    <div class="ap-go">Continuar con contraseña</div><em>Hoja de iOS · la pone Apple</em></div>`;
}
function googleSheet() {
  return `<div class="sys-scrim"></div><div class="g-sheet"><div class="g-h">${GOOGLE_LOGO}<span>Iniciar sesión en Frecu con Google</span></div>
    <div class="g-acc"><span class="g-av">J</span><span><b>${ACC.name}</b><small>${ACC.mail}</small></span></div>
    <div class="g-acc"><span class="g-av b">P</span><span><b>Jorge · Palyris</b><small>jorge@palyris.com</small></span></div>
    <p>Para continuar, Google compartirá tu nombre, tu correo y tu foto de perfil con Frecu.</p>
    <div class="g-go">Continuar</div><em>Hoja de Google · la pone Android</em></div>`;
}

/* ---------- Bienvenida · nombre con la cuenta ---------- */
function nameFromAccount(provider) {
  return V.name()
    .replace(UI.steps(3, 1), UI.steps(4, 2)).replace('02 / 03', '03 / 04')
    .replace(/value="[^"]*"/, `value="${ACC.first}"`).replace('5/20', '5/20')
    .replace('Puedes cambiarlo cuando quieras en Ajustes.', `Lo tomamos de tu cuenta de ${provider}. Puedes cambiarlo aquí o en Ajustes.`);
}
const welcome4 = () => V.welcome().replace(UI.steps(3, 0), UI.steps(4, 0)).replace('01 / 03', '01 / 04').replace('data-go="name"', 'data-go="account"');

/* ---------- Pantalla Pro con cuenta ---------- */
function accStrip(o = {}) {
  if (!o.signed) {
    return `<div class="acc-chip">${I('devices', 's18')}<span><b>Que tu Pro te siga</b><small>Entra y valdrá en iPhone y Android</small></span><button class="btn btn-secondary btn-s"><span class="lbl">Entrar</span></button></div>`;
  }
  const prov = o.provider === 'apple' ? APPLE_LOGO : GOOGLE_LOGO;
  return `<div class="acc-chip">${prov}<span><b>${o.provider === 'apple' ? ACC.relay.slice(0, 14) + '…@privaterelay' : ACC.mail}</b><small>Pro quedará en esta cuenta</small></span><button class="btn btn-ghost btn-s"><span class="lbl">Cambiar</span></button></div>`;
}
const newPrices = (html) => html.replaceAll('COP 34.900', 'COP 53.000').replaceAll('COP 3.900', 'COP 7.000').replaceAll('Ahorra 25 %', 'El mejor precio');
function proWithAccount(o = {}) {
  let html = newPrices(proView());
  html = html.replace('<div class="pro-plans">', `${accStrip(o)}<div class="pro-plans">`);
  html = html.replace('<b>Pronto · frecus por internet</b>Sin límite de tiempo, hasta 6 personas y con audio compartido.', '<b>Frecus por internet sin límite</b>Hasta 6 personas y con audio compartido.').replace('<div class="soon">', '<div>');
  if (o.os === 'ios') html = html.replace('Se renueva sola hasta que la canceles en Google Play.', 'Se renueva sola hasta que la canceles en los ajustes de tu cuenta de Apple.');
  return html;
}

/* ---------- Ajustes: tarjeta de Pro con la cuenta ---------- */
function settingsAccount(o = {}) {
  let card;
  if (o.pro === 'other') {
    card = `<div class="pro-card"><div class="h"><span class="pro-mark">PRO</span><b>Frecu Pro · Anual</b></div>
      <p>Comprado en el App Store. Vigente hasta el 3 dic 2027. Para cancelarlo o cambiar de plan, entra a tu cuenta de Apple.</p></div>`;
  } else if (o.pro) {
    card = `<div class="pro-card"><div class="h"><span class="pro-mark">PRO</span><b>Frecu Pro · Anual</b></div><p>Vigente hasta el 3 dic 2027. Vale en todos tus teléfonos con esta cuenta.</p>
      <div class="acts">${UI.btn('Gestionar en Google Play', { v: 'secondary', cls: 'btn-s' })}</div></div>`;
  } else {
    card = `<div class="pro-card"><div class="h">${I('star', 's18')}<b>Frecu Pro</b></div><p>Sin anuncios, audio compartido y frecus por internet sin límite. Desde COP 7.000 al mes.</p>
      <div class="acts">${UI.btn('Ver planes', { cls: 'btn-s' })}<button class="btn btn-ghost btn-s"><span class="lbl">Restaurar compras</span></button></div></div>`;
  }
  const account = o.signed
    ? `<div class="set-label t-label-s">Cuenta</div><div class="pad"><div class="group">
        <div class="row"><span class="rt acc-rt">${GOOGLE_LOGO}<span><b>${ACC.name}</b><span>${ACC.mail}</span></span></span><span class="rv"></span></div>
        ${UI.row('Cerrar sesión', 'Tu Pro sigue en la cuenta; vuelve a entrar para usarlo.', I('exit', 's18 c3'))}
        <div class="row danger"><span class="rt"><b>Borrar cuenta</b><span>Borra tu cuenta de Frecu y lo que guardamos de ti.</span></span><span class="rv">${I('trash', 's18')}</span></div></div></div>`
    : `<div class="set-label t-label-s">Cuenta</div><div class="pad"><div class="group">${UI.row('Entrar con tu cuenta', 'Opcional · para Pro en todos tus teléfonos y frecus por internet', `${I('user', 's18 c3')}`)}</div></div>`;
  return V.settings().replace('<div class="set-label t-label-s">Voz</div>', `${card}${account}<div class="set-label t-label-s">Voz</div>`);
}

/* ---------- Hojas ---------- */
const underView = (html) => html.replace(/class="view /, 'class="view under ');
function deleteSheet() {
  return `<div class="sheet"><span class="grab"></span>
    <div class="sh-h"><div><span class="t-label-s c3">Borrar cuenta</span><h3 style="margin-top:8px">¿Borrar tu cuenta de Frecu?</h3>
      <p>Borramos tu nombre, tu correo y el vínculo con tu Pro. No se puede deshacer. Tu suscripción no se cancela sola: cancélala en Google Play para que no se cobre otra vez.</p></div>${UI.ibtn('close', { cls: 's40', label: 'Cerrar' })}</div>
    <button class="btn btn-danger">${I('trash')}<span class="lbl">Borrar mi cuenta</span></button>${UI.btn('Cancelar', { v: 'ghost' })}</div>`;
}
function netSheet(os) {
  return `<div class="sheet"><span class="grab"></span>
    <div class="sh-h"><div><span class="t-label-s c3">Permitir internet</span><h3 style="margin-top:8px">Entra para abrir por internet</h3>
      <p>Las frecus por internet pasan por nuestro servidor y necesitan una cuenta del anfitrión. Quienes se unen no necesitan cuenta.</p></div>${UI.ibtn('close', { cls: 's40', label: 'Cerrar' })}</div>
    <div class="sso-col">${ssoPair(os)}</div>${UI.btn('Ahora no', { v: 'ghost' })}</div>`;
}
function proSignSheet(os) {
  return `<div class="sheet"><span class="grab"></span>
    <div class="sh-h"><div><span class="t-label-s c3">Frecu Pro</span><h3 style="margin-top:8px">Que tu Pro te siga</h3>
      <p>Con tu cuenta, la suscripción vale en iPhone y Android, aunque cambies de teléfono. Sin cuenta, queda solo en ${os === 'ios' ? 'tu cuenta de Apple' : 'Google Play'}.</p></div>${UI.ibtn('close', { cls: 's40', label: 'Cerrar' })}</div>
    <div class="sso-col">${ssoPair(os)}</div>${UI.btn('Ahora no', { v: 'ghost' })}</div>`;
}
function takenSheet() {
  return `<div class="sheet"><span class="grab"></span>
    <div class="sh-h"><div><span class="t-label-s c3">Frecu Pro</span><h3 style="margin-top:8px">Este Pro es de otra cuenta</h3>
      <p>La suscripción de esta cuenta de Google Play ya está en la cuenta de Frecu j•••@icloud.com. Entra con esa cuenta para usarla aquí.</p></div>${UI.ibtn('close', { cls: 's40', label: 'Cerrar' })}</div>
    ${UI.btn('Entrar con otra cuenta', { v: 'secondary', icon: 'user' })}${UI.btn('Entendido', { v: 'ghost' })}</div>`;
}
const toastOver = (html, msg, icon = 'check') => html.replace(/<\/section>$/, `<div class="sa-toast" style="top:96px">${UI.toast(msg, { icon })}</div></section>`);

/* ---------- Galería ---------- */
const ACC_GALLERY = [
  { flow: 'Bienvenida · paso opcional', items: [
    { title: 'Bienvenida', route: 'PermissionsRoute · 01 / 04', desc: 'Igual que hoy; ahora son cuatro pasos.', html: () => welcome4() },
    { title: 'Cuenta · Android', route: 'AccountStep · 02 / 04', desc: 'Google primero y Apple debajo, del mismo tamaño. «Ahora no» sigue sin cuenta y no vuelve a preguntar.', html: () => accountStep() },
    { title: 'Cuenta · iPhone', route: 'AccountStep · iOS', desc: 'En iPhone, Apple va primero (lo pide Apple si se ofrece Google).', html: () => accountStep({ os: 'ios' }) },
    { title: 'Google', route: 'Credential Manager · Android', desc: 'La hoja la pone Android con las cuentas del teléfono. Un toque y listo.', html: () => accountStep() + googleSheet() },
    { title: 'Apple', route: 'ASAuthorization · iOS', desc: 'La pone iOS. Se puede ocultar el correo: entonces guardamos el de relevo de Apple.', html: () => accountStep({ os: 'ios' }) + appleSheet() },
    { title: 'Nombre desde la cuenta', route: 'NameStep · 03 / 04', desc: 'El nombre visible llega lleno con el nombre de pila de la cuenta. Se puede cambiar.', html: () => nameFromAccount('Google') },
    { title: 'Sin internet', route: 'AccountStep · sin red', desc: 'Entrar necesita internet. Se explica y se sigue sin cuenta; luego se puede entrar desde Pro.', html: () => accountStep({ state: 'nonet' }) },
    { title: 'Falló', route: 'AccountStep · error', desc: 'Si se cancela la hoja no pasa nada. Si falla, un aviso y se puede reintentar.', html: () => accountStep({ state: 'error' }) },
  ] },
  { flow: 'Frecu Pro · ligado a la cuenta', items: [
    { title: 'Pro sin cuenta', route: 'ProRoute · sin cuenta', desc: 'Se puede comprar sin cuenta, como hoy. Una fila invita a entrar para que Pro valga en iPhone y Android.', html: () => proWithAccount({ os: 'android' }) },
    { title: 'Entrar desde Pro', route: 'Hoja · cuenta para Pro', desc: '«Entrar» abre los dos botones. Tras entrar, vuelve a los planes con la cuenta puesta.', html: () => underView(proWithAccount({ os: 'android' })) + scrim + proSignSheet('android') },
    { title: 'Pro con cuenta', route: 'ProRoute · con cuenta', desc: 'Con sesión, la compra queda en la cuenta. «Cambiar» deja entrar con otra antes de comprar.', html: () => proWithAccount({ signed: true }) },
    { title: 'Pro con Apple', route: 'ProRoute · iOS', desc: 'Si se ocultó el correo, se muestra el de relevo de Apple.', html: () => proWithAccount({ signed: true, provider: 'apple', os: 'ios' }) },
    { title: 'Pro en otro teléfono', route: 'SettingsRoute · Pro de otra tienda', desc: 'Compró en iPhone y entra en Android: Pro activo, y se explica dónde cancelarlo.', html: () => toastOver(settingsAccount({ signed: true, pro: 'other' }), 'Listo: tu Pro de la cuenta está activo') },
    { title: 'Pro de otra cuenta', route: 'Hoja · recibo ya vinculado', desc: 'Una compra solo puede estar en una cuenta. Si ya está en otra, no se mueve en silencio.', html: () => underView(proWithAccount({ signed: true })) + scrim + takenSheet() },
  ] },
  { flow: 'Por internet · el anfitrión necesita cuenta', items: [
    { title: 'Permitir internet sin cuenta', route: 'CreateRoomRoute · hoja', desc: 'Al encender «Permitir internet» sin sesión se pide entrar. Con «Ahora no» el interruptor vuelve a apagado.', html: () => underView(V.create()) + scrim + netSheet('android') },
    { title: 'Con cuenta', route: 'CreateRoomRoute · internet', desc: 'Con sesión, se abre por internet como hoy. El servidor comprueba la cuenta al abrir la frecu en la nube.', html: () => V.create({ net: true }) },
    { title: 'Quien se une', route: 'Enlace o QR', desc: 'Unirse por internet, por enlace o desde el navegador sigue sin cuenta.', html: () => roomView('net') },
  ] },
  { flow: 'Ajustes · cuenta (propuesto)', items: [
    { title: 'Sin cuenta', route: 'SettingsRoute · Cuenta', desc: 'Una fila para entrar después. Apple pide que cerrar sesión y borrar la cuenta sean fáciles de encontrar.', html: () => settingsAccount({}) },
    { title: 'Con cuenta y Pro', route: 'SettingsRoute · Cuenta', desc: 'Quién eres, cerrar sesión y borrar la cuenta. Pro dice que vale en todos tus teléfonos.', html: () => settingsAccount({ signed: true, pro: true }) },
    { title: 'Borrar cuenta', route: 'Hoja · confirmar', desc: 'Dice qué se borra y que la suscripción se cancela en la tienda. En Apple también se revoca el acceso.', html: () => underView(settingsAccount({ signed: true, pro: true })) + scrim + deleteSheet() },
  ] },
];

function buildAcc() {
  const root = document.getElementById('gallery');
  root.innerHTML = ACC_GALLERY.map((f) => `<div class="flow-label"><b>${f.flow}</b><span>${f.items.length} pantallas</span><i></i></div>
    <div class="gal">${f.items.map((it) => `<div class="gitem"><div class="scaler">${phone(it.html())}</div><div class="cap"><em>${it.route}</em><b>${it.title}</b><span>${it.desc}</span></div></div>`).join('')}</div>`).join('');
}
function bootAcc() {
  buildAcc();
  hydrate(document);
  if (document.fonts) document.fonts.ready.then(() => document.querySelectorAll('.seg').forEach((s) => placeSeg(s)));
}
/* pro.js arranca primero con su galería; esta la reemplaza. */
document.readyState === 'loading' ? document.addEventListener('DOMContentLoaded', bootAcc) : bootAcc();

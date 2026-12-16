# Política de privacidad de Frecu

> Política de privacidad publicada en https://frecu.app/privacidad (regenerar web/public/privacidad.html con `python3 web/generar_privacidad.py`).

**Última actualización:** 6 de diciembre de 2026
**Responsable:** Jorge Palacio Barcinilla · contacto@frecu.app

## Resumen

Frecu funciona sin internet y sin cuenta. La cuenta con Google o Apple es opcional: solo sirve para que Frecu Pro valga en todos tus teléfonos y para abrir frecus por internet (ver «Cuenta»). No vendemos datos personales ni guardamos tu voz, tus mensajes o tu ubicación. La versión gratis muestra anuncios de Google (AdMob), que pueden usar el identificador de publicidad de tu teléfono (ver «Anuncios»); con Frecu Pro no hay anuncios. Solo si abres o te unes a una frecu **por internet**, la señalización y, a veces, la voz o el audio compartido cifrados pasan por Cloudflare, el proveedor de nuestro punto de encuentro (ver «Frecus por internet»).

## Qué usa la app y para qué

| Permiso | Para qué | ¿Sale del teléfono? |
|---|---|---|
| Micrófono | Enviar tu voz a las personas de tu frecu mientras hablas (PTT) o con el micrófono abierto. | Solo en directo y cifrado (WebRTC, DTLS-SRTP), por la red Wi-Fi local o, en una frecu por internet, a través del relé TURN de Cloudflare. No se graba. |
| Audio compartido (Android: `mediaProjection` / `AudioPlaybackCapture`) | Compartir música o audio de otras aplicaciones con las personas de tu frecu, únicamente mientras lo activas. | Solo en directo y cifrado (WebRTC, DTLS-SRTP) hacia los teléfonos o navegadores de tu frecu por la red local o por el relé TURN de Cloudflare. No se graba ni se guarda en ningún servidor. |
| Red local (Wi-Fi, mDNS) | Encontrar frecus cercanas y conectar los teléfonos entre sí. | Solo dentro de la red local. |
| Cámara | Escanear el código QR de invitación a una frecu. | No. Las imágenes no se guardan ni se envían a nuestros servidores. En Android, el lector QR usa `mobile_scanner` con Google ML Kit en el dispositivo (ver «Servicios de terceros en la app»). |
| Notificaciones | Mostrar que la frecu sigue activa con la pantalla apagada y manejarla desde ahí: micrófono, salida de audio, salir y responder a un SOS. | No. |
| Bluetooth | Usar audífonos o intercomunicadores Bluetooth y encontrar frecus cercanas aunque aún no estés en su Wi-Fi. | Quien crea la frecu anuncia por Bluetooth su nombre y su nota; el nombre de la red y su clave solo se entregan a quien escribe el código de la frecu. Nada más sale por Bluetooth. |
| NFC | Leer la invitación del teléfono del anfitrión o de una etiqueta, grabarla en una etiqueta y, en Android, dejar que otro teléfono la lea del tuyo mientras estás en una frecu. | Solo la invitación de la frecu (la misma del QR), y solo al acercar los teléfonos o la etiqueta. |
| Ubicación (solo si activas «Compartir mi ubicación») | Que tu grupo vea a qué distancia y hacia dónde estás, y avisar si alguien se queda atrás. | Solo a los teléfonos de tu frecu, por la red local o, en una frecu por internet, por el punto de encuentro, mientras la compartes. No se guarda. |

## Frecus por internet

Cuando abres o te unes a una frecu por internet:

- **El punto de encuentro** (un Worker de Cloudflare) reenvía entre los teléfonos y navegadores de la frecu tu nombre visible, el código de acceso, los mensajes rápidos, el estado de habla y, si la compartes, tu ubicación. No los guarda: viven solo mientras la frecu está abierta.
- **La voz y el audio compartido** viajan cifrados de extremo a extremo (WebRTC, DTLS-SRTP) solo mientras hablas o compartes. Si los dispositivos no pueden conectarse directo, pasan por un relé TURN de Cloudflare, que no puede oírlos ni los guarda.
- **Cloudflare ve tu dirección IP**, como cualquier servicio de internet. El punto de encuentro solo guarda un resumen de ella mientras la frecu está abierta, para frenar a quien prueba códigos.
- Usa tus datos móviles o tu Wi-Fi con internet.

## Cuenta (opcional)

Puedes entrar con tu cuenta de Google o de Apple al empezar, desde Frecu Pro, en Ajustes o al abrir una frecu por internet. No hace falta para las frecus cercanas, para unirte a una frecu (tampoco por internet) ni para el SOS.

- **Qué guardamos:** el identificador que Google o Apple dan a tu cuenta para Frecu, tu nombre, tu correo (si en Apple eliges «Ocultar mi correo», el de relevo de Apple) y, si tienes Frecu Pro, la tienda, el plan, el identificador de la compra y hasta cuándo vale. Con Apple guardamos además un token de Apple, cifrado (AES-256-GCM), que solo sirve para revocar el acceso de Frecu cuando borras la cuenta.
- **Para qué:** reconocerte al entrar en otro teléfono, que tu Pro valga en iPhone y Android, abrir frecus por internet a tu nombre y, si una compra ya está en otra cuenta, avisarte con su correo enmascarado (p. ej. j•••@icloud.com).
- **Dónde:** en una base de datos de Cloudflare (D1), el mismo proveedor de nuestro punto de encuentro. En tu teléfono, cifrados (Keychain en iPhone, Keystore en Android), quedan la sesión y una copia de la cuenta para funcionar sin internet.
- **Sesión:** vence a los 90 días sin abrir la app; cada vez que la abres con internet se renueva. Si vence, la app te pide entrar de nuevo solo cuando la cuenta hace falta.
- **Google y Apple** procesan el inicio de sesión según sus propias políticas (https://policies.google.com/privacy, https://www.apple.com/legal/privacy/). Frecu no recibe tu contraseña.
- **Para comprobar Frecu Pro**, nuestro servidor consulta la compra a Apple (App Store Server API) o a Google (Google Play Developer API) con su identificador.
- **Nada de la frecu va a la cuenta:** ni tu voz, ni el audio compartido, ni los mensajes, ni tu ubicación, ni los códigos de acceso.
- **Cerrar sesión y borrar la cuenta:** en Ajustes › Cuenta. Borrarla elimina de nuestro servidor todo lo anterior y revoca el acceso de Apple; la suscripción no se cancela sola: cancélala en Google Play o en tu cuenta de Apple. Si ya no tienes la app, escribe a contacto@frecu.app desde el correo de la cuenta y la borramos en 30 días. Si entraste con Apple y elegiste «Ocultar mi correo», indícanos tu correo de relevo (…@privaterelay.appleid.com; en el iPhone, Ajustes › tu nombre › Iniciar sesión con Apple › Frecu): te escribiremos a esa dirección para que confirmes. También puedes reinstalar la app, entrar con Apple y borrarla en Ajustes › Cuenta.

## Anuncios (versión gratis)

Sin Frecu Pro, la app muestra un banner en la pantalla de inicio y un video corto antes de abrir una frecu. Nunca hay anuncios dentro de una frecu, al unirte a una, en las notificaciones ni sin internet.

- **Los sirve Google AdMob.** Para mostrarlos y medirlos, Google puede recoger el identificador de publicidad del teléfono, tu dirección IP (y la ubicación aproximada que se deduce de ella), el modelo del teléfono y cómo interactúas con los anuncios. Ver cómo usa Google los datos de las apps de sus socios: https://policies.google.com/technologies/partner-sites
- **Nada de la frecu va a Google:** ni tu nombre, ni tu voz, ni el audio compartido, ni los mensajes, ni tu ubicación, ni los códigos de acceso.
- **Consentimiento.** En el Espacio Económico Europeo, Reino Unido y Suiza, Google te pide el consentimiento antes del primer anuncio. En iPhone, iOS te pregunta si permites el rastreo; si no, los anuncios siguen, menos personalizados.
- **Cómo limitarlo:** en Android puedes borrar o restablecer el identificador de publicidad en Ajustes › Google › Anuncios; en iPhone, no permitir el rastreo en Ajustes › Privacidad › Rastreo. Con Frecu Pro no hay anuncios.

## Compras (Frecu Pro)

Frecu Pro se paga con una suscripción de Google Play o del App Store. La tienda cobra y guarda tus datos de pago y de cuenta; nosotros no los recibimos. La app solo sabe qué plan tienes y hasta cuándo vale, y lo guarda en tu teléfono para seguir funcionando sin internet. Si entraste con tu cuenta, el identificador de la compra se guarda en ella para que Pro valga en tus otros teléfonos (ver «Cuenta»).

## Servicios de terceros en la app

- **Google ML Kit (lector QR en Android):** el escáner de códigos QR en Android usa el paquete `mobile_scanner` con Google ML Kit. El reconocimiento del código se procesa localmente en tu teléfono y no enviamos imágenes ni el contenido del QR a ningún servidor. Según la documentación oficial de Google ML Kit, la biblioteca puede enviar a Google métricas técnicas y de diagnóstico (como latencia de la API e información básica del dispositivo) cuando el teléfono tiene conexión a internet.
- **Firebase Crashlytics (informes de fallos):** únicamente en compilaciones de producción, si está habilitado, la app puede enviar a Google Firebase informes técnicos de fallos (traza del error, modelo de dispositivo y versión del sistema operativo) para detectar y corregir cierres inesperados y fallos de conexión, con una lista de pasos técnicos de la conexión. Estos informes nunca incluyen tu voz, audio compartido, mensajes, ubicación ni códigos de acceso.

## Datos que se guardan en tu teléfono

- **Tu nombre visible**, el que escribes en la bienvenida. Se guarda solo en tu teléfono y lo ven las personas de cada frecu a la que te unes.
- **Tus preferencias:** modo de habla, idioma, tema, vibración, botón de volumen, auricular al acercar y filtro de viento.
- **El nombre y la clave de tu zona Wi-Fi**, solo si los guardas para invitar por Bluetooth. Se entregan únicamente a quien escribe el código de tu frecu.
- **Frecu Pro:** el plan, hasta cuándo vale y el identificador de la última compra, si te suscribes.
- **Tu cuenta**, si entras con Google o Apple: la sesión y una copia de la cuenta (nombre, correo y Pro), cifradas.
- **Cuándo salió el último video**, para no mostrar más de uno cada 20 minutos.

Puedes borrarlos desinstalando la app o borrando sus datos desde los ajustes del teléfono.

## Lo que no hacemos

- No pedimos cuenta para usar las frecus: la cuenta con Google o Apple es opcional.
- No grabamos voz ni audio compartido.
- No hacemos analítica de comportamiento ni rastreo propio. Los anuncios de la versión gratis los sirve Google AdMob, como se describe en «Anuncios»; aparte de eso, solo están las métricas técnicas de Google ML Kit en Android y los informes técnicos de fallos de Firebase Crashlytics en producción si están habilitados.
- No guardamos contenido en la nube: en la red local la voz y el audio compartido van cifrados (WebRTC, DTLS-SRTP) directo entre dispositivos, y por internet solo pasan por Cloudflare mientras la frecu está abierta.

## Este sitio web y el invitado web

frecu.app no usa cookies, ni scripts de analítica, ni servicios de terceros: las fuentes, los estilos y los scripts salen del propio sitio. Cloudflare, que sirve frecu.app y join.frecu.app, procesa tu dirección IP y datos técnicos de cada visita (como el navegador y la página pedida) para entregar la página y generar estadísticas agregadas de tráfico.

**Uso de `localStorage`:** en `frecu.app` guardamos tu preferencia de tema claro u oscuro (`frecu-tema`) en `localStorage` (y una marca en `sessionStorage` para no repetir la animación inicial dentro de la misma pestaña). En `join.frecu.app` (el invitado web) guardamos en `localStorage` tu nombre visible (`frecu.name`), si ya viste el aviso de mantener la pestaña abierta y, únicamente cuando el modo de depuración está habilitado explícitamente, un registro técnico de diagnóstico local (`frecu.diag` y `frecu.diag.log`). Ninguno de estos valores se usa para rastreo ni sale de tu navegador; puedes borrarlos desde los ajustes de tu navegador.

En frecu.app/unirse puedes usar la cámara para leer el QR de la invitación. El navegador te pide el permiso solo al tocar «Escanear QR»; la imagen se procesa solo en tu navegador y no se guarda ni se envía a nadie, tampoco a nosotros ni a Cloudflare. La cámara se apaga al cerrar el escáner o salir de la página. En el resto del sitio la cámara está bloqueada.

## Menores

Frecu no está dirigida a menores de 13 años, y sus anuncios tampoco.

## Cambios

Si esta política cambia, publicaremos la nueva versión en esta misma página con su fecha.

## Contacto

contacto@frecu.app

---

# Frecu privacy policy

> Published at https://frecu.app/privacidad#en (regenerate web/public/privacidad.html with `python3 web/generar_privacidad.py`).

**Last updated:** December 6, 2026
**Controller:** Jorge Palacio Barcinilla · contacto@frecu.app

## Summary

Frecu works without internet and without an account. Signing in with Google or Apple is optional: it only makes Frecu Pro work on all your phones and lets you open frecus over the internet (see “Account”). We do not sell personal data or store your voice, messages or location. The free version shows ads from Google (AdMob), which may use your phone's advertising ID (see “Ads”); Frecu Pro has no ads. Only if you open or join a frecu **over the internet** do signaling and, sometimes, the encrypted voice or shared audio pass through Cloudflare, the provider of our meeting point (see “Frecus over the internet”).

## What the app uses and why

| Permission | Why | Does it leave the phone? |
|---|---|---|
| Microphone | To send your voice to the people in your frecu while you talk (push-to-talk) or with the open mic. | Only live and encrypted (WebRTC, DTLS-SRTP), over the local Wi-Fi network or, in an internet frecu, through Cloudflare's TURN relay. Nothing is recorded. |
| Shared audio (Android: `mediaProjection` / `AudioPlaybackCapture`) | To share music or audio from other apps with the people in your frecu, only while you have it turned on. | Only live and encrypted (WebRTC, DTLS-SRTP) to the phones or browsers in your frecu over the local network or through Cloudflare's TURN relay. It is never recorded or stored on any server. |
| Local network (Wi-Fi, mDNS) | To find nearby frecus and connect the phones to each other. | Only within the local network. |
| Camera | To scan a frecu's invitation QR code. | No. Images are neither stored nor sent to our servers. On Android, QR scanning uses `mobile_scanner` with on-device Google ML Kit (see “Third-party services in the app”). |
| Notifications | To show that the frecu is still active with the screen off and to let you control mic, audio output, SOS replies and leave. | No. |
| Bluetooth | To use Bluetooth headphones or intercoms, and to find nearby frecus before you are on their Wi-Fi. | Whoever creates the frecu advertises its name and note over Bluetooth; the network name and password are only handed to someone who enters the frecu's code. Nothing else goes out over Bluetooth. |
| NFC | To read the invitation from the host's phone or a tag, write it to a tag and, on Android, let another phone read it from yours while you are in a frecu. | Only the frecu's invitation (the same as the QR), and only when phones or the tag are brought together. |
| Location (only if you turn on “Share my location”) | So your group sees how far away you are and in which direction, and to warn if someone falls behind. | Only to the phones in your frecu, over the local network or, in an internet frecu, through the meeting point, while you share it. Not stored. |

## Frecus over the internet

When you open or join a frecu over the internet:

- **The meeting point** (a Cloudflare Worker) relays between the frecu's phones and browsers your display name, the access code, quick messages, talk state and, if you share it, your location. It does not store them: they live only while the frecu is open.
- **Voice and shared audio** are end-to-end encrypted (WebRTC, DTLS-SRTP) and transmitted only while you speak or share. If devices cannot connect directly, media goes through a Cloudflare TURN relay, which cannot hear or store it.
- **Cloudflare sees your IP address**, like any internet service. The meeting point keeps only a digest of it while the frecu is open, to slow down anyone guessing codes.
- It uses your mobile data or your Wi-Fi with internet.

## Account (optional)

You can sign in with your Google or Apple account when you start, from Frecu Pro, in Settings or when opening a frecu over the internet. You don't need it for nearby frecus, to join a frecu (over the internet too) or for SOS.

- **What we keep:** the identifier Google or Apple gives your account for Frecu, your name, your email (if you choose “Hide My Email” with Apple, Apple's relay address) and, if you have Frecu Pro, the store, the plan, the purchase identifier and until when it is valid. With Apple we also keep an Apple token, encrypted (AES-256-GCM), that is only used to revoke Frecu's access when you delete your account.
- **Why:** to recognize you when you sign in on another phone, to make your Pro work on iPhone and Android, to open internet frecus under your account and, if a purchase already belongs to another account, to tell you with its masked email (e.g. j•••@icloud.com).
- **Where:** in a Cloudflare database (D1), the same provider as our meeting point. On your phone, the session and a copy of the account are kept encrypted (Keychain on iPhone, Keystore on Android) so the app works without internet.
- **Session:** it expires after 90 days without opening the app; each time you open it with internet it is renewed. If it expires, the app asks you to sign in again only when the account is needed.
- **Google and Apple** process the sign-in under their own policies (https://policies.google.com/privacy, https://www.apple.com/legal/privacy/). Frecu never receives your password.
- **To check Frecu Pro**, our server asks Apple (App Store Server API) or Google (Google Play Developer API) about the purchase by its identifier.
- **Nothing from the frecu goes to the account:** not your voice, shared audio, messages, location or access codes.
- **Sign out and delete your account:** in Settings › Account. Deleting it removes all of the above from our server and revokes Apple's access; the subscription isn't cancelled automatically: cancel it in Google Play or your Apple account. If you no longer have the app, email contacto@frecu.app from the account's address and we will delete it within 30 days. If you signed in with Apple and chose “Hide My Email”, tell us your relay address (…@privaterelay.appleid.com; on iPhone, Settings › your name › Sign in with Apple › Frecu): we will write to that address so you can confirm. You can also reinstall the app, sign in with Apple and delete it in Settings › Account.

## Ads (free version)

Without Frecu Pro, the app shows a banner on the home screen and a short video before opening a frecu. There are never ads inside a frecu, when you join one, in notifications or without internet.

- **Google AdMob serves them.** To show and measure them, Google may collect your phone's advertising ID, your IP address (and the approximate location derived from it), the phone model and how you interact with the ads. See how Google uses data from its partners' apps: https://policies.google.com/technologies/partner-sites
- **Nothing from the frecu goes to Google:** not your name, voice, shared audio, messages, location or access codes.
- **Consent.** In the European Economic Area, the UK and Switzerland, Google asks for your consent before the first ad. On iPhone, iOS asks whether you allow tracking; if not, ads continue, less personalized.
- **How to limit it:** on Android you can delete or reset the advertising ID in Settings › Google › Ads; on iPhone, don't allow tracking in Settings › Privacy › Tracking. Frecu Pro has no ads.

## Purchases (Frecu Pro)

Frecu Pro is paid with a Google Play or App Store subscription. The store charges you and keeps your payment and account details; we never receive them. The app only knows which plan you have and until when it is valid, and keeps that on your phone so it keeps working without internet. If you signed in, the purchase identifier is saved to your account so Pro works on your other phones (see “Account”).

## Third-party services in the app

- **Google ML Kit (QR scanner on Android):** QR code scanning on Android uses the `mobile_scanner` package backed by Google ML Kit. Recognition runs on-device and no images or QR payloads are sent to our servers. According to Google ML Kit's official documentation, the library may send technical and diagnostic metrics (such as API latency and basic device details) to Google when an internet connection is available.
- **Firebase Crashlytics (crash reports):** in production builds only, when enabled, the app may send technical crash reports (stack trace, device model and OS version) to Google Firebase to diagnose and fix crashes and connection failures, with a list of technical connection steps. These reports never include your voice, shared audio, messages, location or access codes.

## Data stored on your phone

- **Your display name**, the one you enter on the welcome screen. It is stored only on your phone and is shown to the people in each frecu you join.
- **Your preferences:** talk mode, language, theme, vibration, volume button, earpiece on raise and wind filter.
- **Your hotspot's name and password**, only if you save them to invite via Bluetooth. They are only handed to someone who enters your frecu's code.
- **Frecu Pro:** your plan, until when it is valid and the identifier of the last purchase, if you subscribe.
- **Your account**, if you sign in with Google or Apple: the session and a copy of the account (name, email and Pro), encrypted.
- **When the last video ad played**, so no more than one plays every 20 minutes.

You can delete them by uninstalling the app or clearing its data in your phone's settings.

## What we don't do

- We don't require an account to use frecus: signing in with Google or Apple is optional.
- No recording of voice or shared audio.
- No behavioral analytics or tracking of our own. Ads in the free version are served by Google AdMob, as described in “Ads”; besides that, there are only Google ML Kit's technical metrics on Android and Firebase Crashlytics crash reports in production builds when enabled.
- Nothing stored in the cloud: on a local network, voice and shared audio travel encrypted (WebRTC, DTLS-SRTP) directly between devices, and over the internet they only pass through Cloudflare while the frecu is open.

## This website and the web guest

frecu.app uses no cookies, analytics scripts or third-party services: fonts, styles and scripts are served by the site itself. Cloudflare, which serves frecu.app and join.frecu.app, processes your IP address and technical data from each visit (such as your browser and the page requested) to deliver the page and compile aggregate traffic statistics.

**Use of `localStorage`:** on `frecu.app` we store your light/dark theme preference (`frecu-tema`) in `localStorage` (and a flag in `sessionStorage` so the intro animation plays only once per tab). On `join.frecu.app` (the web guest) we store in `localStorage` your display name (`frecu.name`), whether you dismissed the keep-tab-open tip, and—only when debug mode is explicitly enabled—local technical diagnostic logs (`frecu.diag` and `frecu.diag.log`). None of these values are used for tracking or leave your browser; you can clear them in your browser settings.

On frecu.app/unirse you can use the camera to read the invitation QR code. Your browser asks for permission only when you tap “Escanear QR” (Scan QR); the image is processed only in your browser and is neither stored nor sent to anyone, including us and Cloudflare. The camera turns off when you close the scanner or leave the page. On the rest of the site the camera is blocked.

## Children

Frecu is not directed at children under 13, and neither are its ads.

## Changes

If this policy changes, we will publish the new version on this page with its date.

## Contact

contacto@frecu.app

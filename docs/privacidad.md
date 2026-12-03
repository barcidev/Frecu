# Política de privacidad de Frecu

> Política de privacidad publicada en https://frecu.app/privacidad (regenerar web/public/privacidad.html con `python3 web/generar_privacidad.py`).

**Última actualización:** 3 de diciembre de 2026
**Responsable:** Jorge Palacio Barcinilla · contacto@frecu.app

## Resumen

Frecu funciona sin internet y sin cuentas. No recogemos, guardamos ni vendemos datos personales. Solo si abres o te unes a una frecu **por internet**, la señalización y, a veces, la voz o el audio compartido cifrados pasan por Cloudflare, el proveedor de nuestro punto de encuentro (ver «Frecus por internet»).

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

## Servicios de terceros en la app

- **Google ML Kit (lector QR en Android):** el escáner de códigos QR en Android usa el paquete `mobile_scanner` con Google ML Kit. El reconocimiento del código se procesa localmente en tu teléfono y no enviamos imágenes ni el contenido del QR a ningún servidor. Según la documentación oficial de Google ML Kit, la biblioteca puede enviar a Google métricas técnicas y de diagnóstico (como latencia de la API e información básica del dispositivo) cuando el teléfono tiene conexión a internet.
- **Firebase Crashlytics (informes de fallos):** únicamente en compilaciones de producción, si está habilitado, la app puede enviar a Google Firebase informes técnicos de fallos (traza del error, modelo de dispositivo y versión del sistema operativo) para detectar y corregir cierres inesperados. Estos informes nunca incluyen tu voz, audio compartido, mensajes, ubicación ni códigos de acceso.

## Datos que se guardan en tu teléfono

- **Tu nombre visible**, el que escribes en la bienvenida. Se guarda solo en tu teléfono y lo ven las personas de cada frecu a la que te unes.
- **Tus preferencias:** modo de habla, idioma, tema, vibración, botón de volumen, auricular al acercar y filtro de viento.
- **El nombre y la clave de tu zona Wi-Fi**, solo si los guardas para invitar por Bluetooth. Se entregan únicamente a quien escribe el código de tu frecu.

Puedes borrarlos desinstalando la app o borrando sus datos desde los ajustes del teléfono.

## Lo que no hacemos

- No hay cuentas ni inicio de sesión.
- No grabamos voz ni audio compartido.
- No usamos publicidad, rastreo entre aplicaciones ni analítica de comportamiento (al margen de las métricas técnicas de Google ML Kit en Android y los informes técnicos de fallos de Firebase Crashlytics en producción si están habilitados, descritos arriba).
- No guardamos contenido en la nube: en la red local la voz y el audio compartido van cifrados (WebRTC, DTLS-SRTP) directo entre dispositivos, y por internet solo pasan por Cloudflare mientras la frecu está abierta.

## Este sitio web y el invitado web

frecu.app no usa cookies, ni scripts de analítica, ni servicios de terceros: las fuentes, los estilos y los scripts salen del propio sitio. Cloudflare, que sirve frecu.app y join.frecu.app, procesa tu dirección IP y datos técnicos de cada visita (como el navegador y la página pedida) para entregar la página y generar estadísticas agregadas de tráfico.

**Uso de `localStorage`:** en `frecu.app` guardamos tu preferencia de tema claro u oscuro (`frecu-tema`) en `localStorage` (y una marca en `sessionStorage` para no repetir la animación inicial dentro de la misma pestaña). En `join.frecu.app` (el invitado web) guardamos en `localStorage` tu nombre visible (`frecu.name`), si ya viste el aviso de mantener la pestaña abierta y, únicamente cuando el modo de depuración está habilitado explícitamente, un registro técnico de diagnóstico local (`frecu.diag` y `frecu.diag.log`). Ninguno de estos valores se usa para rastreo ni sale de tu navegador; puedes borrarlos desde los ajustes de tu navegador.

En frecu.app/unirse puedes usar la cámara para leer el QR de la invitación. El navegador te pide el permiso solo al tocar «Escanear QR»; la imagen se procesa solo en tu navegador y no se guarda ni se envía a nadie, tampoco a nosotros ni a Cloudflare. La cámara se apaga al cerrar el escáner o salir de la página. En el resto del sitio la cámara está bloqueada.

## Menores

Frecu no está dirigida a menores de 13 años y no recoge datos de nadie.

## Cambios

Si esta política cambia, publicaremos la nueva versión en esta misma página con su fecha.

## Contacto

contacto@frecu.app

---

# Frecu privacy policy

> Published at https://frecu.app/privacidad#en (regenerate web/public/privacidad.html with `python3 web/generar_privacidad.py`).

**Last updated:** December 3, 2026
**Controller:** Jorge Palacio Barcinilla · contacto@frecu.app

## Summary

Frecu works without internet and without accounts. We do not collect, store or sell personal data. Only if you open or join a frecu **over the internet** do signaling and, sometimes, the encrypted voice or shared audio pass through Cloudflare, the provider of our meeting point (see “Frecus over the internet”).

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

## Third-party services in the app

- **Google ML Kit (QR scanner on Android):** QR code scanning on Android uses the `mobile_scanner` package backed by Google ML Kit. Recognition runs on-device and no images or QR payloads are sent to our servers. According to Google ML Kit's official documentation, the library may send technical and diagnostic metrics (such as API latency and basic device details) to Google when an internet connection is available.
- **Firebase Crashlytics (crash reports):** in production builds only, when enabled, the app may send technical crash reports (stack trace, device model and OS version) to Google Firebase to diagnose and fix crashes. These reports never include your voice, shared audio, messages, location or access codes.

## Data stored on your phone

- **Your display name**, the one you enter on the welcome screen. It is stored only on your phone and is shown to the people in each frecu you join.
- **Your preferences:** talk mode, language, theme, vibration, volume button, earpiece on raise and wind filter.
- **Your hotspot's name and password**, only if you save them to invite via Bluetooth. They are only handed to someone who enters your frecu's code.

You can delete them by uninstalling the app or clearing its data in your phone's settings.

## What we don't do

- No accounts or sign-in.
- No recording of voice or shared audio.
- No advertising, cross-app tracking or behavioral analytics (aside from Google ML Kit's technical metrics on Android and Firebase Crashlytics crash reports in production builds when enabled, described above).
- Nothing stored in the cloud: on a local network, voice and shared audio travel encrypted (WebRTC, DTLS-SRTP) directly between devices, and over the internet they only pass through Cloudflare while the frecu is open.

## This website and the web guest

frecu.app uses no cookies, analytics scripts or third-party services: fonts, styles and scripts are served by the site itself. Cloudflare, which serves frecu.app and join.frecu.app, processes your IP address and technical data from each visit (such as your browser and the page requested) to deliver the page and compile aggregate traffic statistics.

**Use of `localStorage`:** on `frecu.app` we store your light/dark theme preference (`frecu-tema`) in `localStorage` (and a flag in `sessionStorage` so the intro animation plays only once per tab). On `join.frecu.app` (the web guest) we store in `localStorage` your display name (`frecu.name`), whether you dismissed the keep-tab-open tip, and—only when debug mode is explicitly enabled—local technical diagnostic logs (`frecu.diag` and `frecu.diag.log`). None of these values are used for tracking or leave your browser; you can clear them in your browser settings.

On frecu.app/unirse you can use the camera to read the invitation QR code. Your browser asks for permission only when you tap “Escanear QR” (Scan QR); the image is processed only in your browser and is neither stored nor sent to anyone, including us and Cloudflare. The camera turns off when you close the scanner or leave the page. On the rest of the site the camera is blocked.

## Children

Frecu is not directed at children under 13 and collects no data from anyone.

## Changes

If this policy changes, we will publish the new version on this page with its date.

## Contact

contacto@frecu.app

# Declaraciones para las tiendas — Frecu V1

Lista de lo que piden Google Play y App Store por las funciones de la V1, con lo que Frecu hace de verdad. Antes de enviar, compárala con los formularios vigentes de cada tienda: cambian sus definiciones.

## Lo que sale de cada teléfono

Frecu no tiene cuentas. En la red local nada va a internet ni al desarrollador. En una frecu **por internet**, la señalización (nombre, código, mensajes rápidos, estado de habla, ubicación si se comparte) pasa por el punto de encuentro en Cloudflare sin guardarse, y la voz cifrada puede pasar por un relé TURN de Cloudflare. Lo que sale del teléfono va a otros teléfonos de la misma frecu, por la red local, Bluetooth, NFC o el punto de encuentro, y solo por una acción del usuario:

- **Voz:** en directo, cifrada (WebRTC, DTLS-SRTP), sin grabarse.
- **Audio del teléfono** (solo Android, con «Compartir audio» y el permiso de Android cada vez): en directo y cifrado como la voz, sin grabarse.
- **Nombre visible**, mensajes rápidos y SOS: por la señalización local.
- **Ubicación precisa:** solo con «Compartir mi ubicación», a los teléfonos de la frecu, sin guardarse.
- **Invitación** (red, clave y código de la frecu): por el QR, por Bluetooth tras escribir el código, por NFC al acercar los teléfonos, o grabada en una etiqueta.

**Informes de fallos (opcional):** solo si quien publica la app añade la configuración de Firebase (ver «Firebase Crashlytics (opcional)» en `docs/plataforma.md`) y solo en release, Firebase Crashlytics envía a Google, para el desarrollador, cada fallo no atrapado: tipo de error, mensaje sin datos personales y pila, más el modelo, el sistema, la versión de la app y un identificador de instalación de Firebase. Sin nombre, voz, ubicación, registros ni identificador de usuario. Sin esa configuración no se recoge nada y las declaraciones de abajo sobre diagnóstico no aplican.

La política de privacidad está en `docs/privacidad.md` y su versión HTML se genera en `web/public/privacidad.html` con `python3 web/generar_privacidad.py` (incluye audio compartido, Google ML Kit, Crashlytics opcional y `localStorage`): hay que publicarla en una URL antes de enviar.

## Google Play

- **Seguridad de los datos:** Frecu no recoge datos para su desarrollador. Por el modo internet, declarar que **Nombre**, **Ubicación precisa** (opcional) y **Audio (voz y, si se comparte, el audio del teléfono)** se transfieren a un proveedor de servicios (Cloudflare) cifrados en tránsito, sin guardarse, solo para que la frecu funcione. Para el escaneo de QR en Android se usa `mobile_scanner` con **Google ML Kit** (procesamiento local en el dispositivo; verificar en el formulario de Seguridad de los datos si aplica declarar métricas técnicas del SDK según la guía vigente de Google ML Kit). Si el formulario cuenta como «compartir» lo que va de un usuario a otro, declarar **Ubicación precisa** (opcional, la activa el usuario, no se guarda) y **Nombre** (visible para los demás de la frecu).
- **Datos de diagnóstico (solo si se activa Crashlytics):** declarar **Información y rendimiento de la app → Registros de fallos** y **Diagnóstico**, recogidos (no compartidos), cifrados en tránsito, obligatorios mientras la app los envía, para **Análisis** y **Funcionamiento de la app**; si el formulario lo pide por el identificador de instalación de Firebase, **ID de dispositivo u otros**. Con eso deja de valer «no recoge datos para su desarrollador». Comparar con la guía de divulgación de datos de Firebase para Play antes de enviar.
- **Servicio en primer plano** (formulario de permisos, con un video corto por tipo):
  - `microphone`: mantener la voz de la frecu con la pantalla apagada.
  - `location`: solo mientras el usuario comparte su ubicación con la frecu.
  - `mediaProjection`: solo mientras el usuario comparte con la frecu el audio de su teléfono (Android 10+), tras aceptar el diálogo de Android en cada ocasión. Solo se capta audio de medios y juegos, no la pantalla.
  - No se usa `connectedDevice`: anunciar por Bluetooth no lo exige.
- **Ubicación:** solo en primer plano (`ACCESS_FINE_LOCATION`, sin `ACCESS_BACKGROUND_LOCATION`), con el servicio en primer plano de tipo `location` mientras se comparte. No hace falta la declaración de ubicación en segundo plano.
- **Permisos que no piden formulario:** Bluetooth (`BLUETOOTH_SCAN` con `neverForLocation`, `BLUETOOTH_ADVERTISE`, `BLUETOOTH_CONNECT`), `NEARBY_WIFI_DEVICES` (`neverForLocation`), NFC, cámara, notificaciones.
- **Hardware opcional:** Bluetooth LE, NFC y HCE van con `required="false"`: la app se instala en teléfonos sin ellos.
- **Firma:** la clave de subida y `android/key.properties` las crea el titular de la cuenta (ver `android/key.properties.example`). Sin `android/key.properties`, las tareas Gradle de release (`bundleRelease`, `assembleRelease`) fallan explícitamente con `GradleException` para evitar firmar un paquete de publicación con la clave de depuración.
- **Público:** no dirigida a menores; clasificación de contenido sin violencia ni contenido de usuarios fuera de la voz en vivo.

## App Store

- **Etiquetas de privacidad:** igual que en Play. Si Apple cuenta lo que va entre usuarios, declarar **Ubicación precisa** y **Nombre**, «no vinculados a la identidad» y «sin rastreo».
- **Datos de diagnóstico (solo si se activa Crashlytics):** declarar **Diagnóstico → Datos de fallos** y, por el identificador de instalación, **Identificadores → ID de dispositivo**, para **Análisis** y **Funcionalidad de la app**, «no vinculados a la identidad» y «sin rastreo». Comparar con la guía de Firebase para las etiquetas de privacidad de Apple antes de enviar.
- **Textos de permisos** (`Info.plist` e `InfoPlist.strings` en español e inglés): micrófono, red local, cámara, ubicación mientras se usa, Bluetooth y NFC.
- **Modos en segundo plano:** `audio` (la voz de la frecu con la pantalla apagada) y `location` (solo mientras se comparte la ubicación). Revisión pide justificar `location`: explicar «Compartir mi ubicación» con un video.
- **Capacidades del App ID** (las activa la firma automática al compilar para un teléfono):
  - Hotspot Configuration: unirse a la red de la frecu.
  - NFC Tag Reading: leer y grabar invitaciones.
  - Associated Domains (`applinks:join.frecu.app`): abrir la app al tocar el enlace de una frecu.
- **Norma 2.5.9:** el botón de volumen para hablar solo existe en Android; en iPhone no se ofrece.
- **Cifrado (exportación):** la voz y la señalización usan cifrado estándar exento (WebRTC DTLS-SRTP y TLS). `ITSAppUsesNonExemptEncryption` = `false` ya está declarado en `ios/Runner/Info.plist`.
- **Solo iPhone** (`TARGETED_DEVICE_FAMILY = 1`).

## Pendiente antes de enviar

- Publicar la política de privacidad en una URL y ponerla en las dos fichas.
- Decidir si se activa Crashlytics: si sí, crear el proyecto de Firebase, declarar los datos de diagnóstico en las dos fichas y mencionarlos en la política de privacidad.
- Grabar los videos del servicio en primer plano (micrófono, ubicación y `mediaProjection` al compartir el audio) y de la ubicación en segundo plano en iOS.
- Probar con otro teléfono: invitado por Bluetooth, leer un Android que hace de etiqueta (desde Android y desde iPhone) y grabar una etiqueta física.
- Crear la clave de subida de Android y activar las capacidades en el App ID.

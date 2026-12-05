# Declaraciones para las tiendas — Frecu V1

Lista de lo que piden Google Play y App Store por las funciones de la V1, con lo que Frecu hace de verdad. Antes de enviar, compárala con los formularios vigentes de cada tienda: cambian sus definiciones.

## Lo que sale de cada teléfono

La cuenta con Google o Apple es opcional (ver «Cuentas con Google y Apple»). Sin ella, en la red local nada va a internet ni al desarrollador. En una frecu **por internet**, la señalización (nombre, código, mensajes rápidos, estado de habla, ubicación si se comparte) pasa por el punto de encuentro en Cloudflare sin guardarse, y la voz cifrada puede pasar por un relé TURN de Cloudflare. Lo que sale del teléfono va a otros teléfonos de la misma frecu, por la red local, Bluetooth, NFC o el punto de encuentro, y solo por una acción del usuario:

- **Voz:** en directo, cifrada (WebRTC, DTLS-SRTP), sin grabarse.
- **Audio del teléfono** (solo Android, con «Compartir audio» y el permiso de Android cada vez): en directo y cifrado como la voz, sin grabarse.
- **Nombre visible**, mensajes rápidos y SOS: por la señalización local.
- **Ubicación precisa:** solo con «Compartir mi ubicación», a los teléfonos de la frecu, sin guardarse.
- **Invitación** (red, clave y código de la frecu): por el QR, por Bluetooth tras escribir el código, por NFC al acercar los teléfonos, o grabada en una etiqueta.

**Informes de fallos (opcional):** solo si quien publica la app añade la configuración de Firebase (ver «Firebase Crashlytics (opcional)» en `docs/plataforma.md`) y solo en release, Firebase Crashlytics envía a Google, para el desarrollador, cada fallo no atrapado: tipo de error, mensaje sin datos personales y pila, más el modelo, el sistema, la versión de la app y un identificador de instalación de Firebase. Sin nombre, voz, ubicación, registros ni identificador de usuario. Sin esa configuración no se recoge nada y las declaraciones de abajo sobre diagnóstico no aplican.

La política de privacidad está en `docs/privacidad.md` y su versión HTML se genera en `web/public/privacidad.html` con `python3 web/generar_privacidad.py` (incluye audio compartido, Google ML Kit, Crashlytics opcional y `localStorage`): hay que publicarla en una URL antes de enviar.

## Frecu Pro y anuncios

- **Suscripciones:** dos productos de suscripción con el mismo id en las dos tiendas: `frecu_pro_monthly` (mensual) y `frecu_pro_annual` (anual), cada uno con un solo plan base sin prueba gratis. Precio de referencia: COP 3.900 al mes y COP 34.900 al año (por confirmar, P510). Sin servidor propio: la app sabe que es Pro por lo que entrega la tienda (ver `ProRepositoryImpl`).
- **Anuncios:** AdMob con un banner adaptable en el inicio y un intersticial de video antes de abrir una frecu (solo a quien la abre, como mucho uno cada 20 min, nunca sin internet). Los ids reales van en `FRECU_ADMOB_APP_ID` (Android, propiedad de Gradle), `FRECU_ADMOB_APP_ID` en `ios/Flutter/AdMob.xcconfig` (iOS, va a `GADApplicationIdentifier`) y `--dart-define=FRECU_ADMOB_BANNER` / `FRECU_ADMOB_INTERSTITIAL` al compilar en release (ver `docs/plataforma.md`). En release sin ids no hay anuncios.
- **Términos de uso:** el enlace de la pantalla Pro apunta al contrato de licencia estándar de Apple (EULA); si Frecu tiene unos propios, cambiar `ProLinks.terms`.

## Cuentas con Google y Apple

Opcionales (diseño en `docs/cuentas.md`, prototipo en `docs/diseno/prototipo/cuenta.html`): se ofrecen en la bienvenida, en Frecu Pro, en Ajustes › Cuenta y al abrir una frecu por internet, que es lo único que las exige (solo al anfitrión). Frecus cercanas, unirse y SOS siguen sin cuenta.

- **Qué recoge el desarrollador** (Worker de join.frecu.app, Cloudflare D1): id de la cuenta de Google o Apple, nombre, correo (o el de relevo de Apple), y de Frecu Pro la tienda, el plan, el id de la compra y su vencimiento; con Apple, además, un token solo para revocar el acceso al borrar la cuenta. Vinculado a la persona, sin rastreo, sin anuncios, cifrado en tránsito.
- **Para qué:** funcionamiento de la app (Pro en todos los teléfonos, abrir por internet) y gestión de la cuenta.
- **Borrar la cuenta:** Ajustes › Cuenta › Borrar cuenta (borra todo en D1 y revoca el token de Apple). Por correo: contacto@frecu.app, como dice la política (`#cuenta`).
- **Validación de compras:** el Worker consulta App Store Server API y Google Play Developer API con el id de la compra.
- **Botones:** del mismo tamaño; en iOS primero Apple (norma 4.8 de Apple: si hay Google, debe haber Apple).

## Google Play

- **Anuncios (AdMob):** marcar «Contiene anuncios». En Seguridad de los datos declarar lo que recoge el SDK de Google Mobile Ads según su guía vigente: **ID de dispositivo u otros** (identificador de publicidad), **Interacciones con la app**, **Diagnóstico** y **Ubicación aproximada** (por la IP), compartidos con Google para **Publicidad o marketing** y **Análisis**, cifrados en tránsito. El permiso `AD_ID` lo añade el SDK; en el formulario del ID de publicidad responder que sí se usa, para anuncios.
- **Suscripciones:** crear los dos productos en Monetización › Suscripciones y vincular la cuenta de pagos (perfil de comerciante).
- **Seguridad de los datos (resto):** fuera de los anuncios, Frecu no recoge datos para su desarrollador. Por el modo internet, declarar que **Nombre**, **Ubicación precisa** (opcional) y **Audio (voz y, si se comparte, el audio del teléfono)** se transfieren a un proveedor de servicios (Cloudflare) cifrados en tránsito, sin guardarse, solo para que la frecu funcione. Para el escaneo de QR en Android se usa `mobile_scanner` con **Google ML Kit** (procesamiento local en el dispositivo; verificar en el formulario de Seguridad de los datos si aplica declarar métricas técnicas del SDK según la guía vigente de Google ML Kit). Si el formulario cuenta como «compartir» lo que va de un usuario a otro, declarar **Ubicación precisa** (opcional, la activa el usuario, no se guarda) y **Nombre** (visible para los demás de la frecu).
- **Cuentas (Seguridad de los datos):** declarar como **recogidos** (no compartidos), cifrados en tránsito, **opcionales** (la persona elige si entra) y con **borrado a pedido**: **Información personal → Nombre**, **Dirección de correo electrónico** e **IDs de usuario**, para **Funcionamiento de la app** y **Gestión de la cuenta**; e **Información financiera → Historial de compras** (el id y el plan de Pro), para **Funcionamiento de la app**. En «Eliminación de datos» y en Contenido de la app › **Eliminación de cuentas**, la URL `https://frecu.app/privacidad#cuenta`, que explica el borrado en la app y por correo.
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

- **Anuncios y rastreo:** con AdMob, declarar en las etiquetas **Identificadores → ID de dispositivo**, **Datos de uso → Interacción con el producto y Datos de publicidad**, **Diagnóstico** y **Ubicación aproximada**, usados para **Publicidad de terceros** y **Análisis**, y responder que la app **sí rastrea** (por eso pide permiso con ATT, `NSUserTrackingUsageDescription`). Las `SKAdNetworkItems` de `Info.plist` llevan los 50 identificadores que recomienda Google para AdMob (incluye a sus compradores externos); revisar la lista antes de cada envío.
- **Suscripciones:** crear el grupo «Frecu Pro» con los dos productos en App Store Connect, firmar el acuerdo de apps de pago y poner en la ficha los enlaces a los términos (EULA) y a la política de privacidad.
- **Cuentas (etiquetas de privacidad):** agregar, **vinculados a la identidad** y **sin rastreo**, para **Funcionalidad de la app**: **Información de contacto → Nombre** y **Correo electrónico**, **Identificadores → ID de usuario** y **Compras → Historial de compras**. Lo de AdMob no cambia.
- **Cuentas (revisión):** «Iniciar sesión con Apple» está junto a Google con el mismo tamaño (4.8); la cuenta es opcional (5.1.1(v)) y se borra desde la app (Ajustes › Cuenta). En las notas de revisión ya no decir «sin cuentas ni registro»: explicar que la cuenta es opcional y que pueden probarla con su propio Apple ID; no hace falta cuenta de demostración.
- **Etiquetas de privacidad (resto):** igual que en Play. Si Apple cuenta lo que va entre usuarios, declarar **Ubicación precisa** y **Nombre**, «no vinculados a la identidad» y «sin rastreo».
- **Datos de diagnóstico (solo si se activa Crashlytics):** declarar **Diagnóstico → Datos de fallos** y, por el identificador de instalación, **Identificadores → ID de dispositivo**, para **Análisis** y **Funcionalidad de la app**, «no vinculados a la identidad» y «sin rastreo». Comparar con la guía de Firebase para las etiquetas de privacidad de Apple antes de enviar.
- **Textos de permisos** (`Info.plist` e `InfoPlist.strings` en español e inglés): micrófono, red local, cámara, ubicación mientras se usa, Bluetooth y NFC.
- **Modos en segundo plano:** `audio` (la voz de la frecu con la pantalla apagada) y `location` (solo mientras se comparte la ubicación). Revisión pide justificar `location`: explicar «Compartir mi ubicación» con un video.
- **Capacidades del App ID** (las activa la firma automática al compilar para un teléfono):
  - Hotspot Configuration: unirse a la red de la frecu.
  - NFC Tag Reading: leer y grabar invitaciones.
  - Associated Domains (`applinks:join.frecu.app`): abrir la app al tocar el enlace de una frecu.
  - Sign in with Apple (`com.apple.developer.applesignin`): entrar con Apple.
- **Norma 2.5.9:** el botón de volumen para hablar solo existe en Android; en iPhone no se ofrece.
- **Cifrado (exportación):** la voz y la señalización usan cifrado estándar exento (WebRTC DTLS-SRTP y TLS). `ITSAppUsesNonExemptEncryption` = `false` ya está declarado en `ios/Runner/Info.plist`.
- **Solo iPhone** (`TARGETED_DEVICE_FAMILY = 1`).

## Pendiente antes de enviar

- **Cuentas** (pasos en `docs/cuentas.md` y `cloud/README.md`):
  - Google Cloud: clientes OAuth «Web» (es `GOOGLE_SERVER_CLIENT_ID` y va en `GOOGLE_CLIENT_IDS` del Worker), «iOS» (`GOOGLE_IOS_CLIENT_ID`, y su id invertido en `ios/Flutter/GoogleSignIn.xcconfig`) y «Android» con el paquete `app.frecu.movil` y las huellas SHA-1 de la clave de subida y de la firma de Play. Pantalla de consentimiento con la URL de privacidad.
  - Apple Developer: activar Sign in with Apple en el App ID `app.frecu.movil`; crear el Services ID (para Android, con dominio `join.frecu.app` y retorno `https://join.frecu.app/auth/apple/callback`), la clave de Sign in with Apple y la clave de compras dentro de la app (App Store Connect › Integraciones).
  - Google Play Console: cuenta de servicio con acceso a la API de Google Play Developer (ver pedidos y suscripciones).
  - Cloudflare: crear las bases D1, aplicar la migración, poner los secretos y desplegar el Worker **después** de publicar la app con cuentas (o con `REQUIRE_HOST_ACCOUNT = "0"` hasta entonces): la 1.0.0 (3) no manda sesión y no podría abrir frecus nuevas por internet.
  - Compilar con `--dart-define=GOOGLE_SERVER_CLIENT_ID=…`, `GOOGLE_IOS_CLIENT_ID=…` y `APPLE_SERVICE_ID=…` además de `FRECU_CLOUD_URL`.
  - Cambiar en las dos fichas y en las notas de revisión el texto «sin cuentas ni registro».

- Publicar la política de privacidad en una URL y ponerla en las dos fichas.
- Decidir si se activa Crashlytics: si sí, crear el proyecto de Firebase, declarar los datos de diagnóstico en las dos fichas y mencionarlos en la política de privacidad.
- Grabar los videos del servicio en primer plano (micrófono, ubicación y `mediaProjection` al compartir el audio) y de la ubicación en segundo plano en iOS.
- Probar con otro teléfono: invitado por Bluetooth, leer un Android que hace de etiqueta (desde Android y desde iPhone) y grabar una etiqueta física.
- Crear la clave de subida de Android y activar las capacidades en el App ID.
- Crear la cuenta de AdMob, la app en AdMob para cada sistema y sus dos bloques de anuncios (banner adaptable e intersticial), y poner sus ids (ver «Frecu Pro y anuncios»).
- Crear los productos de suscripción en las dos tiendas y probar la compra con cuentas de prueba (licencias de prueba en Play, Sandbox en Apple).

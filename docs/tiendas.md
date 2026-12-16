# Declaraciones para las tiendas — Frecu V1

Lista de lo que piden Google Play y App Store por las funciones de la V1, con lo que Frecu hace de verdad. Antes de enviar, compárala con los formularios vigentes de cada tienda: cambian sus definiciones.

## Lo que sale de cada teléfono

La cuenta con Google o Apple es opcional (ver «Cuentas con Google y Apple»). Sin ella, en la red local nada va a internet ni al desarrollador. En una frecu **por internet**, la señalización (nombre, código, mensajes rápidos, estado de habla, ubicación si se comparte) pasa por el punto de encuentro en Cloudflare sin guardarse, y la voz cifrada puede pasar por un relé TURN de Cloudflare. Lo que sale del teléfono va a otros teléfonos de la misma frecu, por la red local, Bluetooth, NFC o el punto de encuentro, y solo por una acción del usuario:

- **Voz:** en directo, cifrada (WebRTC, DTLS-SRTP), sin grabarse.
- **Audio del teléfono** (solo Android, con «Compartir audio» y el permiso de Android cada vez): en directo y cifrado como la voz, sin grabarse.
- **Nombre visible**, mensajes rápidos y SOS: por la señalización local.
- **Ubicación precisa:** solo con «Compartir mi ubicación», a los teléfonos de la frecu, sin guardarse.
- **Invitación** (red, clave y código de la frecu): por el QR, por Bluetooth tras escribir el código, por NFC al acercar los teléfonos, o grabada en una etiqueta.

**Informes de fallos (opcional):** solo si quien publica la app añade la configuración de Firebase (ver «Firebase Crashlytics (opcional)» en `docs/plataforma.md`) y solo en release, Firebase Crashlytics envía a Google, para el desarrollador, cada fallo no atrapado: tipo de error, mensaje sin datos personales y pila, más el modelo, el sistema, la versión de la app y un identificador de instalación de Firebase; también avisos no fatales de fallos de conexión, con un rastro de pasos técnicos fijos. Sin nombre, voz, ubicación, códigos ni identificador de usuario. Sin esa configuración no se recoge nada y las declaraciones de abajo sobre diagnóstico no aplican.

La política de privacidad está en `docs/privacidad.md` y su versión HTML se genera en `web/public/privacidad.html` con `python3 web/generar_privacidad.py` (incluye audio compartido, Google ML Kit, Crashlytics opcional y `localStorage`): hay que publicarla en una URL antes de enviar.

## Frecu Pro y anuncios

- **Suscripciones:** dos productos de suscripción con el mismo id en las dos tiendas: `frecu_pro_monthly` (mensual) y `frecu_pro_annual` (anual), cada uno con un solo plan base sin prueba gratis. Precio de referencia: COP 3.900 al mes y COP 34.900 al año (por confirmar, P510). Sin servidor propio: la app sabe que es Pro por lo que entrega la tienda (ver `ProRepositoryImpl`).
- **Anuncios:** AdMob con un banner adaptable en el inicio y un intersticial de video antes de abrir una frecu (solo a quien la abre, como mucho uno cada 20 min, nunca sin internet). Los ids reales van en `FRECU_ADMOB_APP_ID` (Android, propiedad de Gradle), `FRECU_ADMOB_APP_ID` en `ios/Flutter/AdMob.xcconfig` (iOS, va a `GADApplicationIdentifier`) y `--dart-define=FRECU_ADMOB_BANNER` / `FRECU_ADMOB_INTERSTITIAL` al compilar en release (ver `docs/plataforma.md`). En release sin ids no hay anuncios.
- **Términos de uso:** Frecu tiene los suyos en `https://frecu.app/terminos` (fuente `docs/terminos.md`, se genera con `python3 web/generar_privacidad.py`; borrador para revisión legal). Decisión: en **Android** la pantalla Pro enlaza esos términos; en **iOS** sigue el contrato de licencia estándar de Apple (EULA), que es lo que se declara en App Store Connect, y los términos de Frecu lo citan como complemento para quien descarga del App Store. Falta cambiar `ProLinks.terms` (`lib/features/pro/presentation/pro_links.dart:12-16`) para que dependa de la plataforma.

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
- **Cifrado (exportación):** ver «Cumplimiento de exportación (cifrado)» más abajo. Hoy `ios/Runner/Info.plist` declara `ITSAppUsesNonExemptEncryption` = `false`, y eso probablemente no refleja lo que hace la app: decisión legal pendiente.
- **Manifiesto de privacidad:** `ios/Runner/PrivacyInfo.xcprivacy` (ver «Manifiesto de privacidad» más abajo).
- **Solo iPhone** (`TARGETED_DEVICE_FAMILY = 1`).

## Respuestas listas para copiar (1.0.0+4, con cuentas)

Resumen de las secciones de arriba para llenar los formularios. Supone Crashlytics **apagado** (sin `GoogleService-Info.plist` ni `google-services.json`); si se activa, sumar lo de «Datos de diagnóstico». Comparar con el formulario vigente antes de enviar.

### Google Play › Contenido de la app › Seguridad de los datos

Preguntas generales:

- ¿Recoge o comparte datos de usuario de los tipos requeridos? **Sí**.
- ¿Todos los datos recogidos se cifran en tránsito? **Sí** (HTTPS/WSS y DTLS-SRTP).
- ¿Ofreces una forma de pedir que se borren los datos? **Sí**: en la app (Ajustes › Cuenta › Borrar cuenta) y por URL `https://frecu.app/privacidad#cuenta`.
- ¿Cuentas creadas en la app? **Sí, con inicio de sesión de terceros (Google / Apple)**; URL de eliminación de cuentas: `https://frecu.app/privacidad#cuenta`.

| Categoría › Tipo | Recogido | Compartido | ¿Efímero? | ¿Obligatorio? | Finalidad |
|---|---|---|---|---|---|
| Información personal › Nombre | Sí | No | No | Opcional | Funcionamiento de la app, Gestión de la cuenta |
| Información personal › Dirección de correo electrónico | Sí | No | No | Opcional | Funcionamiento de la app, Gestión de la cuenta |
| Información personal › IDs de usuario | Sí | No | No | Opcional | Funcionamiento de la app, Gestión de la cuenta |
| Información financiera › Historial de compras | Sí | No | No | Opcional | Funcionamiento de la app |
| Ubicación › Ubicación aproximada (AdMob, por la IP) | Sí | Sí (Google) | No | Obligatorio en la versión gratis | Publicidad o marketing, Análisis |
| Ubicación › Ubicación precisa («Compartir mi ubicación», solo en directo a la frecu) | Sí | No | Sí | Opcional | Funcionamiento de la app |
| Audio › Grabaciones de voz o sonido (voz y audio compartido en directo, relé TURN) | Sí | No | Sí | Opcional | Funcionamiento de la app |
| Actividad en la app › Interacciones con la app (AdMob) | Sí | Sí (Google) | No | Obligatorio en la versión gratis | Publicidad o marketing, Análisis |
| Información y rendimiento de la app › Diagnóstico (AdMob) | Sí | Sí (Google) | No | Obligatorio en la versión gratis | Publicidad o marketing, Análisis |
| ID de dispositivo u otros IDs (ID de publicidad, AdMob) | Sí | Sí (Google) | No | Obligatorio en la versión gratis | Publicidad o marketing, Análisis |

Notas: el nombre visible que ve la frecu y el que guarda la cuenta son el mismo tipo «Nombre» (opcional). Lo que pasa por el punto de encuentro (nombre visible, mensajes rápidos) se trata solo en memoria mientras la frecu está abierta: si el formulario lo pide, marcar **efímero**. Cloudflare es proveedor de servicios (procesa en nombre de Frecu), así que no cuenta como «compartido».

### App Store Connect › Privacidad de la app

¿Recoges datos de esta app? **Sí**. ¿Rastreas? **Sí** (AdMob con ATT).

| Tipo | Uso | ¿Vinculado a la identidad? | ¿Rastreo? |
|---|---|---|---|
| Información de contacto › Nombre | Funcionalidad de la app | Sí | No |
| Información de contacto › Correo electrónico | Funcionalidad de la app | Sí | No |
| Identificadores › ID de usuario | Funcionalidad de la app | Sí | No |
| Compras › Historial de compras | Funcionalidad de la app | Sí | No |
| Identificadores › ID de dispositivo (IDFA, AdMob) | Publicidad de terceros, Análisis | Sí | **Sí** |
| Datos de uso › Datos de publicidad (AdMob) | Publicidad de terceros, Análisis | Sí | No |
| Datos de uso › Interacción con el producto (AdMob) | Publicidad de terceros, Análisis | Sí | No |
| Ubicación › Ubicación aproximada (AdMob) | Publicidad de terceros, Análisis | Sí | No |
| Diagnóstico › Datos de rendimiento y Otros datos de diagnóstico (AdMob) | Publicidad de terceros, Análisis | No | No |
| Diagnóstico › Datos de fallos (AdMob) | Análisis | No | No |

La voz, el audio compartido y la ubicación precisa solo viajan en tiempo real a la frecu y no se guardan: según la definición de Apple («recoger» es guardarlo más tiempo del necesario para atender la petición en tiempo real) no se declaran. Si la revisión lo pide, declarar **Ubicación precisa** y **Audio**, no vinculados y sin rastreo.

### Manifiesto de privacidad (`ios/Runner/PrivacyInfo.xcprivacy`)

Va en los recursos del target Runner. Los plugins con manifiesto propio (shared_preferences, almacenamiento seguro, url_launcher, in_app_purchase, google_sign_in, geolocator, permission_handler y otros) y los SDK nativos que lo traen (WebRTC-SDK, Google-Mobile-Ads-SDK, Firebase) se suman solos en el informe de Xcode. El de la app declara:

- **API con motivo:** `UserDefaults` `CA92.1` (preferencias propias) y `SystemBootTime` `35F9.1` (`mach_absolute_time` en `flutter_webrtc`, que no trae manifiesto). Ningún otro plugin sin manifiesto usa marcas de tiempo de archivos, espacio en disco ni teclados activos.
- **Rastreo:** sin `NSPrivacyTracking` ni `NSPrivacyTrackingDomains`, igual que el manifiesto de Google-Mobile-Ads-SDK. La 1.0.0 (5) se rechazó como binario no válido por llevar `NSPrivacyTracking` = `true` con la lista de dominios vacía (ITMS-91064; Apple lo marca inválido en TN3181). Listar los dominios de anuncios de Google tampoco sirve: iOS los bloquearía cuando la persona no permite el rastreo y no habría anuncios. El rastreo con ATT sigue declarado en el tipo de dato «ID de dispositivo» (rastreo `true`) y en la etiqueta de App Store Connect, que no se lee del manifiesto.
- **Datos:** los de la cuenta (nombre, correo, ID de usuario, historial de compras: vinculados, sin rastreo, funcionalidad) y los de AdMob como su manifiesto 13.13.0.

Antes de enviar: Xcode › Product › Archive › clic derecho en el archivo › **Generate Privacy Report**, y comparar el PDF con las etiquetas de arriba.

### Notas para la revisión

App Store (App Review Information › Notes), en inglés:

> Frecu is a walkie-talkie for groups. Nearby frecus work over local Wi-Fi/Bluetooth without internet and without an account. Signing in (Sign in with Apple or Google) is optional: it is only required to **open** a frecu over the internet as its host, and to make Frecu Pro work across the user's devices. Joining a frecu, SOS and local use never require an account. You can sign in with your own Apple ID; no demo account is needed. Account deletion: Settings › Account › Delete account.
> Frecu Pro (auto-renewable subscriptions frecu_pro_monthly and frecu_pro_annual) can be tested in the sandbox from the Frecu Pro screen; "Restore purchases" is on the same screen. The free version shows a home-screen banner and a short interstitial before opening a frecu (AdMob, with the ATT prompt).
> Voice needs at least two devices in the same frecu: create a frecu on one device and scan its QR (or open its link) from another device or from a browser at https://frecu.app/unirse.

Google Play (Contenido de la app › Acceso a la app): elegir **«Toda la funcionalidad está disponible sin acceso especial»** no es exacto, porque abrir por internet pide entrar; elegir **«Toda o parte de la funcionalidad está restringida»** y poner como instrucción: «Inicio de sesión opcional con Google o Apple usando cualquier cuenta propia; no se necesitan credenciales de prueba. Solo se pide para abrir una frecu por internet. Frecu Pro se prueba con una cuenta de verificador de licencias». Las compras de prueba: Play Console › Configuración › **Pruebas de licencias** (agregar las cuentas de quien prueba); en Apple, App Store Connect › Usuarios y acceso › **Sandbox** › Verificadores. El Worker valida las compras de Apple en producción y, si no las encuentra, en sandbox (las de revisión funcionan).

### Cumplimiento de exportación (cifrado)

Qué cifra la app y con qué:

- **Voz, audio compartido y canal de datos:** WebRTC con **DTLS-SRTP** (DTLS 1.2 con ECDHE y SRTP con AES, RFC 5764 y RFC 3711). Lo implementa `flutter_webrtc` con la librería WebRTC de Google (pod `WebRTC-SDK`), que trae su propia BoringSSL. **No** es el cifrado del sistema operativo de Apple.
- **HTTPS y WebSocket seguro** (Worker, cuentas, `/turn`): `dart:io` usa la BoringSSL del motor de Flutter, tampoco la del sistema.
- **Almacén cifrado** (sesión, zona Wi-Fi): Keychain / Keystore del sistema.
- Todo son algoritmos estándar (IETF/NIST); nada propietario.

Lo que dicen las fuentes oficiales:

- Apple: «Set the value to `NO` if your app—including any third-party libraries it links against—doesn't use encryption, or if it only uses forms of encryption that are exempt from export compliance documentation requirements. Otherwise, set it to `YES`.» ([Complying with Encryption Export Regulations](https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations), [ITSAppUsesNonExemptEncryption](https://developer.apple.com/documentation/bundleresources/information-property-list/itsappusesnonexemptencryption)).
- Apple, tabla de documentación ([Export compliance documentation for encryption](https://developer.apple.com/help/app-store-connect/reference/export-compliance-documentation-for-encryption)): cifrado limitado al del sistema de Apple → no se sube nada; **algoritmo estándar no provisto por el sistema de Apple → subir la declaración de cifrado de Francia, solo si se distribuye en Francia**; algoritmos propietarios → CCATS de EE. UU. y declaración de Francia.
- Apple también avisa que, con cifrado exento, puede tocar el informe anual de autoclasificación (misma página de «Complying…») y que el desarrollador responde por interpretar mal la regulación o reclamar una exención sin razón ([Overview of export compliance](https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance)).
- EAR, [15 CFR 740.17(b)(1)](https://www.law.cornell.edu/cfr/text/15/740.17): autoriza exportar lo autoclasificado como 5A002/5D002 sujeto al informe de autoclasificación de 740.17(e)(3); lo que cumple la nota de mercado masivo (Nota 3 de la Categoría 5, Parte 2) queda como **5D992.c** tras la autoclasificación. El texto vigente de **740.17(e)(3)** limita el informe a componentes y «executable software» de mercado masivo (definido como software ejecutable de un componente de hardware, que «no incluye imágenes binarias completas del software de un producto final») y a productos que no son de mercado masivo. El informe, si toca, vence el **1 de febrero** del año siguiente, en CSV según el Suplemento 8 de la parte 742.
- BIS: [Mass market](https://www.bis.gov/learn-support/encryption-controls/mass-market) y [Annual self-classification](https://www.bis.gov/learn-support/encryption-controls/annual-self-classification) siguen describiendo el informe anual para lo autoclasificado bajo 740.17(b)(1), sin distinguir productos finales.

Análisis (no es asesoría legal):

1. Frecu **sí usa cifrado no provisto por el sistema** (WebRTC/BoringSSL), estándar y no propietario. No le sirve la Nota 4 (su función principal es enviar y recibir información, voz), así que no queda fuera de la Categoría 5 por esa vía.
2. Es un producto de **mercado masivo** (app gratuita o por suscripción en tiendas, la persona no cambia el cifrado, se instala sola): por 740.17(b)(1) se autoclasifica como **5D992.c**. No necesita CCATS (eso es para algoritmos propietarios o lo de 740.17(b)(2)/(b)(3)).
3. **Informe anual de autoclasificación:** según el texto vigente de 740.17(e)(3), una app de consumo completa (producto final, no componente ni librería) parece **no** tener que reportarse; las páginas de BIS aún hablan del informe para todo (b)(1). Como es gratis y simple (una fila en CSV por correo a BIS y al coordinador ENC antes del 1 de febrero), la opción conservadora es presentarlo. Vale igual para Android: Google Play también exporta desde EE. UU.
4. **Cuestionario de App Store Connect:** responder que **sí** usa cifrado y, en el tipo, **«Standard encryption algorithms instead of, or in addition to, using or accessing the encryption within Apple's operating system»**. Luego preguntará por **Francia**: si Frecu se distribuye allí, hay que subir la declaración de cifrado francesa (ANSSI) y, cuando Apple la apruebe, poner su código en `ITSEncryptionExportComplianceCode`.
5. **`ITSAppUsesNonExemptEncryption`:** el `false` actual afirma que solo hay cifrado exento de documentación. Es defendible únicamente si Frecu **no** se ofrece en Francia (para Apple, el estándar no provisto por el sistema solo pide documentación francesa). Si se ofrece en Francia, corresponde `true` más `ITSEncryptionExportComplianceCode`. **Recomendación:** quitar la clave en el próximo envío para que App Store Connect haga el cuestionario, responder como en el punto 4 y fijar la clave según el resultado. No se cambió el `Info.plist`: lo decide la persona con asesoría legal.

## Pendiente antes de enviar

- **Cuentas** (pasos en `docs/cuentas.md` y `cloud/README.md`):
  - Google Cloud: clientes OAuth «Web» (es `GOOGLE_SERVER_CLIENT_ID` y va en `GOOGLE_CLIENT_IDS` del Worker), «iOS» (`GOOGLE_IOS_CLIENT_ID`, y su id invertido en `ios/Flutter/GoogleSignIn.xcconfig`) y «Android» con el paquete `app.frecu.movil` y las huellas SHA-1 de la clave de subida y de la firma de Play. Pantalla de consentimiento con la URL de privacidad.
  - Apple Developer: activar Sign in with Apple en el App ID `app.frecu.movil`; crear el Services ID (para Android, con dominio `join.frecu.app` y retorno `https://join.frecu.app/auth/apple/callback`), la clave de Sign in with Apple y la clave de compras dentro de la app (App Store Connect › Integraciones).
  - Google Play Console: cuenta de servicio con acceso a la API de Google Play Developer (ver pedidos y suscripciones).
  - Cloudflare: crear las bases D1, aplicar la migración, poner los secretos y desplegar el Worker **después** de publicar la app con cuentas (o con `REQUIRE_HOST_ACCOUNT = "0"` hasta entonces): la 1.0.0 (3) no manda sesión y no podría abrir frecus nuevas por internet.
  - Compilar con `--dart-define=GOOGLE_SERVER_CLIENT_ID=…`, `GOOGLE_IOS_CLIENT_ID=…` y `APPLE_SERVICE_ID=…` además de `FRECU_CLOUD_URL`.
  - Cambiar en las dos fichas y en las notas de revisión el texto «sin cuentas ni registro».

- Publicar la política de privacidad en una URL y ponerla en las dos fichas.
- Revisar con un abogado `docs/terminos.md`, desplegar `web/` (publica `/terminos` y la sección `#cuenta` al día) y cambiar `ProLinks.terms` para que Android enlace `https://frecu.app/terminos`.
- Decidir la exportación (ver «Cumplimiento de exportación»): respuesta del cuestionario de Apple, Francia sí o no, `ITSAppUsesNonExemptEncryption` y, si se opta por lo conservador, el informe anual de autoclasificación a BIS antes del 1 de febrero.
- Generar el Privacy Report de Xcode con el archivo de release y compararlo con las etiquetas.
- Crashlytics activado desde la 1.0.3 (proyecto `frecu-ffa92`, 2026-12-15). Hecho el mismo día: política publicada en frecu.app/privacidad; App Store con «Datos de errores» y «Otros datos de diagnóstico» también para «Funcionalidad de la app» (sin vínculo ni rastreo, publicado); Play con «Registros de fallas» (recopilados, no efímeros, obligatorios, para funciones de la app y estadísticas), guardado pero pendiente de enviar a revisión desde «Descripción general de la publicación».
- Grabar los videos del servicio en primer plano (micrófono, ubicación y `mediaProjection` al compartir el audio) y de la ubicación en segundo plano en iOS.
- Probar con otro teléfono: invitado por Bluetooth, leer un Android que hace de etiqueta (desde Android y desde iPhone) y grabar una etiqueta física.
- Crear la clave de subida de Android y activar las capacidades en el App ID.
- Crear la cuenta de AdMob, la app en AdMob para cada sistema y sus dos bloques de anuncios (banner adaptable e intersticial), y poner sus ids (ver «Frecu Pro y anuncios»).
- Crear los productos de suscripción en las dos tiendas y probar la compra con cuentas de prueba (licencias de prueba en Play, Sandbox en Apple).

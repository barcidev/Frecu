# Configuración de plataforma — Frecu

## Android (`AndroidManifest.xml`)

Permisos:
- `RECORD_AUDIO`, `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE`
- `CHANGE_WIFI_MULTICAST_STATE` (adquirir `MulticastLock` para mDNS)
- `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MICROPHONE`
- `POST_NOTIFICATIONS` (Android 13+): sin él no se ve la tarjeta de la frecu, aunque el servicio corra. Se pide en la bienvenida y, si falta, al abrir o entrar a una frecu (una vez por frecu, `AskRoomNotifications`), después de que la voz se une y pide el micrófono (Android muestra un permiso a la vez) y sin retrasar la entrada. Así se recupera si se negó en la bienvenida o si Android restauró la copia de seguridad al reinstalar (vuelve la bienvenida hecha, no los permisos). Negado para siempre o restringido no se pide ni se avisa. Si se concede, la app manda `refresh` por `frecu/room_service` y el servicio vuelve a publicar la tarjeta, que no se había visto.
- `BLUETOOTH_CONNECT` (Android 12+)
- Invitar por NFC: `NFC` (normal); `android.hardware.nfc` y `android.hardware.nfc.hce` no obligatorios. Servicio `FrecuNfcHostService` (`BIND_NFC_SERVICE`, `res/xml/frecu_apdu_service.xml` con la aplicación NDEF `D2760000850101` en la categoría `other` y `android:requireDeviceUnlock="true"`), canal `frecu/nfc_host`; al soltar el motor de Flutter (`MainActivity.cleanUpFlutterEngine`) se llama `FrecuNfcHostService.uninstall()`. `intent-filter` `VIEW` y `NDEF_DISCOVERED` para `frecu://join` y `flutter_deeplinking_enabled` apagado (los enlaces los lee `app_links`).
- Enlaces de la frecu por internet (App Links): otro `intent-filter` `VIEW` en `MainActivity`, con `android:autoVerify="true"`, `DEFAULT`, `BROWSABLE`, `https`, `join.frecu.app`, `pathPrefix="/j/"` (enlace largo) y `pathPattern="/......"` (alias de 6 caracteres; `pathAdvancedPattern` exige API 31). Va aparte del de `frecu://join` porque `autoVerify` solo admite `http`/`https`. Android 12+ lo verifica con `/.well-known/assetlinks.json` del Worker: sin el Worker desplegado, el enlace abre el navegador. Tras desplegarlo, reinstalar o `adb shell pm verify-app-links --re-verify app.frecu.movil`; el estado se ve con `adb shell pm get-app-links app.frecu.movil`.
- Invitar por Bluetooth: `BLUETOOTH_SCAN` con `neverForLocation` y `BLUETOOTH_ADVERTISE` (Android 12+), y `BLUETOOTH` y `BLUETOOTH_ADMIN` con `maxSdkVersion="30"`. `android.hardware.bluetooth_le` no es obligatorio. No hace falta el tipo de servicio `connectedDevice`: anunciar por BLE no lo exige.
- `WAKE_LOCK`
- `VIBRATE` (avisos de la frecu con la pantalla apagada)
- `FOREGROUND_SERVICE_MEDIA_PROJECTION` (compartir el audio del teléfono, Android 10+, solo mientras se comparte).
- `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` y `FOREGROUND_SERVICE_LOCATION` (ubicación compartida, solo si se activa). Sin `maxSdkVersion`: en Android 12 o anterior, crear la red de la frecu también exige la ubicación precisa (y la ubicación encendida).
- Red de la frecu:
  - `NEARBY_WIFI_DEVICES` con `neverForLocation` (Android 13+), para crear la red con `LocalOnlyHotspot`; se pide al tocar «Crear la red».
  - `CHANGE_WIFI_STATE` y `CHANGE_NETWORK_STATE` (normales), para conectar al invitado con `WifiNetworkSpecifier` y atar la app a la red.
- Almacenamiento y copias de seguridad: `android:allowBackup="false"` en `AndroidManifest.xml`. Las credenciales de la zona Wi-Fi guardada (`settings.hotspot`) se guardan cifradas mediante `flutter_secure_storage` (`SecureKeyValueStore`), migrando y eliminando cualquier valor previo en `SharedPreferencesAsync`.

Mientras la frecu esté activa, corre un servicio en primer plano propio, `FrecuRoomService.kt` (canal `frecu/room_service`), de tipo `microphone`, con un bloqueo parcial de CPU para que la voz siga con la pantalla apagada y un WifiLock `WIFI_MODE_FULL_HIGH_PERF` (permiso `WAKE_LOCK`) para que el Wi-Fi no entre en ahorro de energía; si Android no lo da, la frecu sigue sin él. Ojo: desde Android 14 ese bloqueo se convierte en `WIFI_MODE_FULL_LOW_LATENCY`, que solo rige con la pantalla encendida y la app al frente, así que con la pantalla apagada solo ayuda en Android 13 o anterior. Para cuando el sistema deja al teléfono sin red un rato, el invitado no se rinde mientras la app no está a la vista (ver «Reconexión fuera de la vista» en `docs/protocolo.md`). Al activar «Compartir mi ubicación» vuelve a pasar a primer plano con los tipos `microphone|location`: sin `location`, Android no da la ubicación con la pantalla apagada. Si Android no deja sumar la ubicación, sigue solo con el micrófono. Mientras se comparte el audio del teléfono suma también `mediaProjection` (manifiesto: `microphone|location|mediaProjection`); si Android no lo deja, no se comparte. Volver a pasar a primer plano (al sumar o quitar la ubicación o `mediaProjection`) puede fallar en Android 14+ desde segundo plano, por ejemplo al detener compartir con la pantalla bloqueada: entonces el servicio sigue como estaba (primer plano, wake lock, WifiLock y voz) y el fallo queda en el registro; solo si falla el primer arranque se detiene. Android 14+ tampoco deja arrancarlo desde segundo plano (p. ej. al unirse con la app `inactive`): si `start` devuelve `false`, o si el primer paso a primer plano falla o el servicio se destruye sin que la app lo pida, lo nativo avisa `stopped` (motivo `promote` o `destroyed`) por `frecu/room_service`, la app deja de darlo por activo y lo reintenta una vez cada vez que vuelve al frente mientras haya frecu, con la tarjeta más reciente. Si la app pide `stop` antes de que el servicio atienda su arranque, no lo para con `stopService` (Android cerraría la app por no llamar a `startForeground` tras `startForegroundService`): ese arranque, ya sin frecu, pasa a primer plano con una tarjeta vacía y se detiene solo. La tarjeta solo se vuelve a publicar si cambió (o si la app manda `refresh`, al conceder el permiso de notificaciones): con el mismo contenido no se rehacen la notificación, sus `PendingIntent` ni los datos de la sesión de medios, y una carátula nueva se decodifica fuera del hilo principal. Cada arranque, rechazo y reintento queda en `frecu-diagnostico.log` como `event fg_service state=started|refused|retry reason=…`. Google Play pide declarar los tres tipos con un video. La red de Frecu vive en el proceso: sigue al aire mientras corre ese servicio. Cerrar la app desde recientes, o que se suelte el motor de Flutter, termina la frecu y el servicio; no se reinicia solo. Al soltar el motor también se apaga el sensor de proximidad y su bloqueo de pantalla; si el proceso murió compartiendo con el multimedia silenciado, se devuelve en el primer arranque de la app.

La notificación es de medios, como la de una app de música: Android la muestra como una tarjeta de reproductor en la cortina y en la pantalla bloqueada (en Android 12 o anterior, compacta en la lista). Su contenido lo arma la pantalla de la frecu (`RoomNotification`, en `room_notification.dart`) a partir de los providers, no de la pantalla, porque con la pantalla apagada Flutter no dibuja:

- **Título:** el nombre de la frecu. **Subtítulo:** lo mismo que la isla de estado. **Álbum:** la nota («Sol4»).
- **Carátula:** un PNG de 512 px que dibuja la app (`room_notification_art.dart`): la malla de 6 lugares, la firma de Frecu y la nota, con el brillo del estado o del color de quien habla. Android tiñe la tarjeta con sus colores. Cada carátula se dibuja una vez y se guarda.
- **Botones** (acciones propias de la sesión, con dibujables `ic_nt_*` copiados de `FrIcons`): micrófono (hablar y cortar en PTT, silenciarse y activarlo en micrófono abierto), salida de audio y salir (cerrar, para el anfitrión). Con un SOS sin atender: «Voy en camino», «Entendido» y salir. Mientras se conecta o reconecta, solo salir. El botón `stopShare` («Detener» el audio compartido) lo atiende lo nativo, sin pasar por Dart: detiene la captura y avisa con `stopped` por `frecu/share_audio/events`.
- **Tocarla** abre la frecu; si el anfitrión está solo, con el QR para invitar.
- La sesión está siempre «sonando» y sin play/pausa: así no aparece el botón de reproducir, que Android no deja cambiar de ícono, y Android no esconde la tarjeta por llevar minutos en pausa. El play/pausa de unos audífonos hace de botón del micrófono.
- Se actualiza como mucho una vez por segundo, sin sonido ni vibración (canal `frecu_foreground_service`, importancia baja).
- **Pantalla bloqueada:** `Preferences.lockScreenControls` (`settings.lock_screen_controls`, activo por defecto para uso en ruta) controla si la tarjeta muestra controles (`VISIBILITY_PUBLIC`) o se oculta con `VISIBILITY_PRIVATE` y una `publicVersion` sin botones de accion. El valor se envia en `start` y `update` de `frecu/room_service` y se actualiza en vivo desde Ajustes.

Es la misma sesión de medios del botón de volumen (`FrecuMediaSession.kt`): con dos, una le quitaría las teclas a la otra.

Canales nativos de la red (en `MainActivity`): `frecu/hotspot` (`LocalHotspot.kt`: crea y apaga la red; avisa con `stopped` si Android la apaga) y `frecu/wifi` (`FrecuWifi.kt`: `route`, `join` y `release`).

### Audio compartido (`frecu/share_audio`)

Contrato del canal, el mismo en Android (`FrecuShareAudio.kt`, `ShareAudioReceiver.kt`, `ShareAudioLinks.kt`) y en iOS (solo recepción). Los SDP van y vuelven sin ajustar: Dart les aplica `tuneOpusMusic` antes de `setLocalOffer` y `setLocalAnswer`.

- MethodChannel `frecu/share_audio`; EventChannel `frecu/share_audio/events`, cada evento es un mapa con `type`.
- `supported` → bool (Android: `SDK_INT >= 29`).
- Envío (solo Android):
  - `start` → bool: `true` si se concedió el permiso y arrancó la captura; `false` si se canceló o no se pudo (sin servicio de la frecu, sin el tipo `mediaProjection` o sin permiso de micrófono, que Android exige para captar).
  - `createOffer {peerId, iceServers}` → String, la oferta sin ajustar (enlace de solo envío).
  - `setLocalOffer {peerId, sdp}` (ya ajustada); `setRemoteAnswer {peerId, sdp}`.
  - `setSending {enabled}`: habilita o deshabilita la pista (sin pista se envía silencio, p. ej. mientras se reconecta).
  - `stop`: cierra los enlaces de envío, la captura y la proyección, y el servicio deja `mediaProjection`. No emite `stopped`.
- Recepción (Android e iOS): `createAnswer {peerId, sdp, iceServers}` (sdp = oferta remota) → String, la respuesta sin ajustar; `setLocalAnswer {peerId, sdp}` (ya ajustada); `setVolume {volume}` (0..1, volumen del audio compartido; las voces no cambian); `setTone {builtIn, headphones}` (las curvas de ecualización, contrato en `docs/audio.md`) → `null`.
- Comunes: `addIce {peerId, candidate, sdpMid, sdpMLineIndex}`; `closePeer {peerId}`.
- `iceServers`: lista de mapas `{urls, username?, credential?}` (`urls` lista o texto), la misma forma que la voz (`PeerConnectionDataSource.iceServers`).
- Eventos: `{type: ice, peerId, candidate, sdpMid, sdpMLineIndex}`; `{type: level, value}` (0..1, nivel RMS de la captura de −60 a 0 dBFS, unos 10 por segundo); `{type: stopped}` (Android detuvo la proyección, se tocó `stopShare` en la tarjeta o se paró el servicio de la frecu).

En Android:

- **Permiso:** `start` abre el diálogo de grabación o transmisión de Android (`createScreenCaptureIntent`; en Android 14+ con `MediaProjectionConfig.createConfigForDefaultDisplay()`), una vez por cada vez que se comparte. Con el permiso, el servicio pasa a `mediaProjection` antes de `getMediaProjection` (Android 14 cierra la app si no) y después empieza la captura.
- **Captura:** `AudioRecord` con `AudioPlaybackCaptureConfiguration` (`USAGE_MEDIA`, `USAGE_GAME`, `USAGE_UNKNOWN`, sin el uid de Frecu), PCM 16 bits estéreo a 48 kHz. Las apps que no permiten la captura (DRM) llegan en silencio.
- **Envío sin micrófono:** una `PeerConnectionFactory` propia, aparte de la de flutter_webrtc. Su `JavaAudioDeviceModule` lleva entrada estéreo a 48 kHz, sin AEC ni NS por hardware y `setAudioRecordEnabled(false)`: no abre el micrófono, y su hilo de captura llama a `AudioBufferCallback.onBuffer` con el búfer en ceros, donde se escriben 10 ms de la captura con una lectura bloqueante que marca el ritmo (sin captura, espera 10 ms). La fuente lleva `googEchoCancellation`, `googAutoGainControl`, `googNoiseSuppression` y `googHighpassFilter` en `false` y la pista `AudioProcessingOptions.raw()`; no pasa por la cadena del viento, la ecualización ni el limitador.
- **Recepción en estéreo:** otra fábrica de solo recepción, creada con el primer enlace y soltada con el último: salida estéreo a 48 kHz con `AudioAttributes` `USAGE_MEDIA` / `CONTENT_TYPE_MUSIC` y sin micrófono. La fábrica suena en silencio (`setSpeakerMute(true)`): un `AudioTrackSink` en cada pista recibida (`ShareAudioPlayer.kt`) ecualiza los tramos (`ShareAudioEq.kt`) y los reproduce por un `AudioTrack` propio de música en coma flotante estéreo; el volumen es el `setVolume` de ese `AudioTrack` y la pista recibida se queda en 1 (detalle en `docs/audio.md`). Sigue el volumen de multimedia del teléfono, no el de llamada.
- Las dos fábricas usan el detector de redes global (`HotspotNetworkDetector`): también salen por la zona Wi-Fi.
- Falta verificar en teléfonos reales: que la voz de quien comparte se sigue oyendo, el ritmo y la CPU durante 10 minutos, el estéreo y el bitrate con `getStats`, y que la música sale por la misma salida que la voz (altavoz, auricular y Bluetooth).

## iOS (`Info.plist`)

- `NSMicrophoneUsageDescription`
- `NSLocalNetworkUsageDescription`
- `NSBonjourServices`: `_frecu._tcp`
- `NSCameraUsageDescription` (escáner QR)
- `NFCReaderUsageDescription` y `com.apple.developer.nfc.readersession.iso7816.select-identifiers` con `D2760000850101` (leer el teléfono Android del anfitrión, que hace de etiqueta tipo 4). Capacidad **NFC Tag Reading** (`com.apple.developer.nfc.readersession.formats`: solo `TAG` en `Runner.entitlements`; App Store rechaza `NDEF` y `NFCTagReaderSession` lee NDEF con `TAG`): hay que activarla en el App ID; no funciona en el simulador.
- `CFBundleURLTypes` con el esquema `frecu` y `FlutterDeepLinkingEnabled` en falso (los enlaces los lee `app_links`).
- Capacidad **Associated Domains** (Universal Links): `com.apple.developer.associated-domains` con `applinks:join.frecu.app` en `Runner.entitlements` (Debug, Release y Profile). iOS lee `/.well-known/apple-app-site-association` del Worker por la CDN de Apple (`44YB79XJL7.app.frecu.movil`, rutas `/j/*` y `/??????`), así que sin el Worker desplegado no asocia el dominio. `app_links` recibe el enlace por `continueUserActivity` (también con `FlutterSceneDelegate`). Hay que activarla en el App ID (la firma automática de Xcode lo hace al compilar para un teléfono); un perfil sin ella no firma. Tocar el enlace dentro de la propia página de `join.frecu.app` o escribirlo en Safari no abre la app (regla de Apple).
- `NSBluetoothAlwaysUsageDescription` (invitar por Bluetooth: buscar frecus cercanas). CoreBluetooth lo pide la primera vez que se busca; `ios/Podfile` habilita `PERMISSION_BLUETOOTH=1` para `permission_handler`.
- `UIBackgroundModes`: `audio` y `location`
- `NSLocationWhenInUseUsageDescription` (solo «mientras se usa»; geolocator con `BYPASS_PERMISSION_LOCATION_ALWAYS=1` en el Podfile)

En iOS no hay notificación de la frecu: la voz sigue por `UIBackgroundModes` `audio` y el sistema muestra su indicador de micrófono. Por eso al abrir o entrar a una frecu no se pide el permiso de notificaciones (solo en la bienvenida). (Antes, el plugin del servicio en primer plano lanzaba un banner nuevo en cada cambio de estado.)

En iOS el anfitrión solo es viable con Personal Hotspot activado manualmente: iOS no deja que una app cree la red. Prioriza Android como anfitrión en la UI y en las guías.

Capacidad **Hotspot Configuration** (`Runner.entitlements`, `com.apple.developer.networking.HotspotConfiguration`, en Debug, Release y Profile): el invitado iPhone entra a la red de la frecu con `NEHotspotConfiguration` (canal `frecu/wifi` en `AppDelegate.swift`). Hay que activarla en el App ID de la cuenta de Apple (la firma automática de Xcode lo hace al compilar para un teléfono). No funciona en el simulador.

Textos de permisos en español e inglés, explicando para qué se usa cada uno.

## Anuncios (AdMob) y compras (Frecu Pro)

- **AdMob en Android:** `com.google.android.gms.ads.APPLICATION_ID` en `AndroidManifest.xml` toma el placeholder `admobAppId` de `android/app/build.gradle.kts`: el id de Frecu (Android) en AdMob, `ca-app-pub-1509452689868973~8047461965`; `-PFRECU_ADMOB_APP_ID=ca-app-pub-…~…` lo reemplaza. El SDK añade el permiso `AD_ID`.
- **AdMob en iOS:** `GADApplicationIdentifier` en `Info.plist` toma `$(FRECU_ADMOB_APP_ID)` de `ios/Flutter/AdMob.xcconfig` (incluido en Debug y Release), con el id de Frecu (iOS) en AdMob, `ca-app-pub-1509452689868973~8666234058`. `NSUserTrackingUsageDescription` (es y en, en `InfoPlist.strings`) para el permiso de rastreo (ATT, `app_tracking_transparency`), y `SKAdNetworkItems` con los 50 identificadores que recomienda Google (lista de su página «3p-skadnetworks», actualizada el 30 de enero de 2026; revisarla antes de cada envío).
- **Bloques de anuncios:** en debug y profile siempre los de prueba de Google (`AdsConfig`). En release, los reales de Frecu en AdMob de cada sistema (`AdsConfig.releaseAndroid` y `releaseIos`: «Banner inicio» y «Video al abrir frecu»); `--dart-define=FRECU_ADMOB_BANNER=…` y `--dart-define=FRECU_ADMOB_INTERSTITIAL=…` los reemplazan. Cuenta de AdMob: jorge.palacio@palyris.com, editor `pub-1509452689868973` (para `app-ads.txt`).
- **Consentimiento:** antes del primer anuncio, `ConsentInformation` y `ConsentForm` (UMP de Google) y, en iOS, ATT. Si algo falla o no hay internet, no hay anuncios y la app sigue igual.
- **Compras:** `in_app_purchase` (Google Play Billing y StoreKit) con los productos `frecu_pro_monthly` y `frecu_pro_annual`. Sin servidor: en Android se restauran en silencio al abrir la app (Play solo devuelve suscripciones activas; si no hay ninguna, se borra el derecho guardado); en iOS cada compra o renovación vale su periodo más 3 días desde su fecha. El derecho queda en `shared_preferences` para funcionar sin internet.
- **Límite del audio compartido:** lo cuenta el servidor de señalización del anfitrión (`SignalingServerDataSource`, `unlimitedShare` = el anfitrión tiene Pro); ver `docs/protocolo.md`.

## Firebase Crashlytics (opcional)

Frecu informa los fallos no atrapados con Firebase Crashlytics solo si encuentra la configuración de Firebase de quien publica la app. Sin ella compila y arranca igual, con Crashlytics apagado. Los archivos de configuración no van al repositorio: `.gitignore` ignora `google-services.json` y `GoogleService-Info.plist`.

Paso a paso:

1. En la consola de Firebase, crea un proyecto (sin Google Analytics: Frecu no lo usa).
2. Registra la app de Android con el paquete `app.frecu.movil` y descarga `google-services.json` en `android/app/google-services.json`.
3. Registra la app de iOS con el bundle ID `app.frecu.movil` y descarga `GoogleService-Info.plist` en `ios/Runner/GoogleService-Info.plist`. No hace falta añadirlo al proyecto de Xcode: la fase «Copiar GoogleService-Info.plist» del destino `Runner` lo copia al paquete si existe.
4. En el proyecto de Firebase, abre Crashlytics y actívalo.
5. Compila en release (`flutter build appbundle` o `flutter build ipa`) e instala en un teléfono.
6. Comprueba el primer informe: provoca un fallo en una compilación release de prueba, vuelve a abrir la app (el informe se envía al siguiente arranque) y míralo en Crashlytics a los pocos minutos.

Cómo se enciende:

- **Android:** con `android/app/google-services.json`, `android/app/build.gradle.kts` aplica los plugins `com.google.gms.google-services` y `com.google.firebase.crashlytics` (declarados con `apply false` en `android/settings.gradle.kts`); sin el archivo no se aplican. El manifiesto declara `firebase_crashlytics_collection_enabled` en `false`.
- **iOS:** `Info.plist` declara `FirebaseCrashlyticsCollectionEnabled` en `false`.
- **Dart:** `bootstrap.dart` arranca `CrashReporter` (`lib/core/logging/`), que llama a `Firebase.initializeApp()`; si falla por falta de configuración, queda apagado. Si arranca, enciende la recolección solo en release (`kReleaseMode`, evaluado con `shouldCollectCrashReports()`): en debug y profile no se envía nada.
- **Qué se envía:** solo los errores no atrapados (`FlutterError.onError` y `PlatformDispatcher.onError`) como fatales, con el tipo del error, el mensaje limpio de datos personales (sin texto entre comillas, URL, IP, correos, UUID, ids hex ni números de 4 o más cifras) y la pila. Sin claves ni identificador de usuario. Crashlytics añade por su cuenta el modelo, el sistema, la versión de la app y un identificador de instalación.
- **Avisos sin cierre (`AppLogger.issue`):** algo que salió mal sin cerrar la app se envía como no fatal, de tipo `FrecuIssue`. Hoy uno: `InternetRoomWatch` avisa al terminar una frecu por internet en la que nunca se vio a nadie más aunque la nube los unía (anfitrión con invitados abiertos tras 10 s, o invitado sin el anfitrión), con el papel, cuántos invitados abrió la nube, los segundos y cómo terminó.
- **Rastro de pasos (`AppLogger.step`):** cada informe lleva los últimos pasos de la conexión como texto fijo (`relay: connected`, `relay: guest open`, `server: join admitted remote=true`, `client: welcome others=1`, `client: peer joined`, `client: room closed …`): nunca nombres, códigos ni direcciones. El resto de `AppLogger` no se envía, porque algunos mensajes llevan nombres sin comillas.
- **Proyecto de Palyris:** `frecu-ffa92` (cuenta jorge.palacio@palyris.com), sin Google Analytics ni Gemini. Copia de los dos archivos en `~/.frecu/firebase/`.

Notas:

- Si quitas el plist tras compilar con él, una compilación incremental de iOS conserva la copia en `Runner.app` hasta borrar `build/` (`flutter clean`).
- Las pilas nativas de iOS sin dSYM y las de Android ofuscadas salen sin símbolos: Frecu no sube símbolos todavía.
- Firebase deja de publicar versiones en CocoaPods tras octubre de 2026: habrá que pasar a Swift Package Manager.
- Al activarlo, actualiza las declaraciones de las tiendas (`docs/tiendas.md`) y la política de privacidad.

## Registro de diagnóstico

En compilaciones **debug y profile** (nunca en release ni en `flutter test`) la app escribe un registro de texto local para las pruebas en teléfonos reales. No se sube a ningún lado y no lleva datos personales: los mensajes pasan por la misma limpieza que Crashlytics (sin IPs, nombres entre comillas, códigos ni URL), los ids de par van recortados a 4 caracteres y no se escribe el nombre del Bluetooth ni ubicaciones.

- **Archivo:** `frecu-diagnostico.log` en el directorio de soporte de la app (`getApplicationSupportDirectory`). Rota a ~5 MB: el anterior queda como `frecu-diagnostico.log.1`. Se escribe en búfer cada 2 s y al pasar la app a segundo plano.
- **Android:** `/data/user/0/app.frecu.movil/files/frecu-diagnostico.log`.
  - `adb shell run-as app.frecu.movil cat files/frecu-diagnostico.log > diag.log`
  - En vivo: `adb shell run-as app.frecu.movil tail -f files/frecu-diagnostico.log`
- **iOS simulador:** `"$(xcrun simctl get_app_container booted app.frecu.movil data)/Library/Application Support/frecu-diagnostico.log"`.
  - `cat "$(xcrun simctl get_app_container booted app.frecu.movil data)/Library/Application Support/frecu-diagnostico.log"`
- **iPhone real:** Xcode › Window › Devices and Simulators › Frecu › Download Container…, y dentro `AppData/Library/Application Support/frecu-diagnostico.log`.

Formato: `2026-11-17 14:03:05.123 <nivel> <texto>`, una línea por entrada. Niveles `D/I/W/E` (mensajes de `AppLogger`: reconexiones e intentos, traspaso y toma de la frecu, rechazos de TURN, relé con el Worker, errores atrapados), `V` (eventos) y `S` (muestras).

- **Eventos** (`event <nombre> k=v`): `room_start` (modo, rol), `mic_constraints` (supresión de ruido, AGC y eco pedidos), `status`, `participants`, `role`, `ptt`, `vad` (abre/cierra el micrófono abierto, con `micDb`), `talk_mode`, `audio_route`, `audio_devices` (`micDev`/`outDev` cuando cambian: se leen en cada lectura y 1 s después de cada `audio_route`), `share_audio`, `network` (de/a), `lifecycle`, `room_end`.
- **Muestras** (`sample k=v | <par> k=v | …`): cada 2 s mientras transmite (PTT pulsado o micrófono abierto) y cada 10 s el resto. Campos de la frecu: `st`, `mode`, `role`, `n`, `tm`, `ptt`, `vad`, `spk` (pares hablando), `micDb` (RMS del micrófono en dBFS), `floorDb` (piso de ruido: mínimo de ~30 s sin voz), `route` (la ruta elegida), `micDev` y `outDev` (el micrófono y la salida que se usan de verdad, de `devices` de `frecu/audio_route`, como `tipo` o `tipo:nombre`, p. ej. `usb_headset:USB-C_to_3.5mm_Headphone_Jack_Adapter`; de los Bluetooth solo el tipo: en Android el micrófono de la grabación activa y el dispositivo de comunicación, en iOS las entradas y salidas de `currentRoute`), `life`, `net` (`wifi`/`cel`/`ap`/`none`), `relay`, `sig`, `hbAgoS` (segundos desde el último mensaje del anfitrión). Por enlace: `pc`, `ice`, `lc`/`rc` (tipo/protocolo del candidato local y remoto: `host`, `srflx`, `relay`), `rtt` (ms); salida `txKbps`, `txB`, `txP`, `txRtx`, `txNack`, `txTgtKbps`, `txQl`; lo que reporta el otro lado `rLoss%`, `rRtt`, `rJit`, `rLost`; entrada `rxKbps`, `rxLvl`, `rxJit`, `rxJbMs` (retardo medio del jitter buffer), `rxLost`, `rxConc%` (muestras ocultadas sin contar los silencios por DTX: `(rxConc − rxSil) / (rxTot − rxSil)`, los cortes reales del audio que llegó; con PTT suelto da 0), `rxConcAll%` (con los silencios, que con PTT suelto da 100), `rxSil` (muestras ocultadas silenciosas), `rxCev` (cortes audibles), `rxIns`/`rxRem` (muestras insertadas/quitadas).
- No incluye nivel de batería (sin `battery_plus`) ni tipo de red celular o intensidad de señal (piden código nativo).

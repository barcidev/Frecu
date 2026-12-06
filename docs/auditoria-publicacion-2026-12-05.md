# Auditoría antes de publicar (2026-12-05)

Rama `feat/cuentas-google-apple` (1.0.0+4). Cinco revisiones independientes (seguridad del Worker, seguridad de la app, funcionamiento de cuentas y Pro, rendimiento, tiendas) más chequeos automáticos. Cada hallazgo se comprobó en el código; los marcados ✔ se verificaron además a mano.

## Chequeos automáticos

| Chequeo | Resultado |
| --- | --- |
| `flutter analyze` | Sin avisos |
| `flutter test` | 1.914 en verde |
| `npx vitest run` (Worker) | 371 en verde |
| `npm audit` (Worker) | 0 vulnerabilidades |
| Secretos en git (archivos e historial) | Ninguno |
| AAB release firmado con la clave de subida | Compila (96,3 MB); `.so` arm64 alineadas a 16 KB |
| Política publicada en frecu.app/privacidad | ✔ Desactualizada: sin la sección de cuentas |

## A. Antes de enviar: código

| # | Severidad | Hallazgo | Dónde | Arreglo |
| --- | --- | --- | --- | --- |
| A1 | Alta | ✔ Credenciales TURN para cualquiera: abrir una sala propia y pedir `/turn`; el límite usa la IP exacta (IPv6 rota dentro del /64). Gasto en Cloudflare a cuenta de Frecu | `cloud/src/index.ts:133`, `room.ts` | Límite por red (`ipNetwork`), cuota por sala, TTL 10–15 min; alerta de gasto en Cloudflare; `REQUIRE_HOST_ACCOUNT=1` al publicar |
| A2 | Alta | Falta el acceso para cambiar el consentimiento de anuncios (UMP, GDPR) | `lib/features/ads/data/repositories/ads_repository_impl.dart:66-80` | Fila «Privacidad de anuncios» en Ajustes con `showPrivacyOptionsForm` |
| A3 | Media | ✔ El método HTTP `constructor` se busca en el prototipo y devuelve la propia petición con 200 | `cloud/src/accounts/routes.ts:75` | `Object.hasOwn` |
| A4 | Media | Con la sesión inválida, abrir por internet dice «Error de red local» (bloquea `REQUIRE_HOST_ACCOUNT=1`) | `room_repository_impl.dart:319-327, 369-374` | Detectar 401 `no_session`, olvidar la sesión y pedir entrar |
| A5 | Media | La hoja «Este Pro es de otra cuenta» casi nunca aparece | `pro_page.dart:75`, `account_provider.dart:161` | Escuchar `takenBy` a nivel de la app y limpiarlo antes de cada vínculo |
| A6 | Media | El anfitrión sondea cada 3 s, sin fin, las IPs de quienes salieron (batería) | ✔ `host_probe.dart:132-158, 268` | Backoff, olvidar la IP a los ~2 min, `connectTimeout` |
| A7 | Media | WebSocket local sin `allowedOrigins`; el tope de 64 KB se mira después de recibir todo | ✔ `signaling_server_datasource.dart:262` | `allowedOrigins: const []`; limitar por bytes |
| A8 | Media | Un intruso pausa la frecu por internet para todos, incluidos quienes vuelven | `cloud/src/room_auth.ts:13-19`, `room.ts:292` | No pausar a quien vuelve con `sessionToken`; contar por red |
| A9 | Baja | Cerrar el aviso de Apple «Inicia sesión en Configuración» muestra «No se pudo entrar» | `social_sign_in_datasource.dart:111-112` | `unknown` en iOS = cancelación |
| A10 | Baja | ✔ Un `no_session` tardío borra una sesión nueva | `account_repository_impl.dart:107-110, 150` | `_forget()` solo si la sesión no cambió |
| A11 | Baja | ✔ Si `initialize()` de Google falla una vez, Google no vuelve a funcionar hasta reiniciar | `social_sign_in_datasource.dart:119` | Volver `_googleReady` a nulo al fallar |
| A12 | Baja | ✔ Sin `dataExtractionRules`: la transferencia entre dispositivos copia preferencias (caché de Pro) | `AndroidManifest.xml:56` | Reglas que excluyan todo |
| A13 | Baja | Cámara sin `uses-feature required=false`: Play excluye teléfonos sin cámara | `AndroidManifest.xml` | Agregarlo |
| A14 | Baja | Pro anuncia «Pronto · frecus por internet» (Apple 2.1 / 3.1.2) | `pro.internetTitle` | Quitar o reescribir sin «pronto» |
| A15 | Baja | Textos de permiso de iOS dicen «red local» / «no sale de tu grupo» (también hay internet) | `Info.plist:244`, `InfoPlist.strings` | Actualizar es/en |
| A16 | Baja | «Cambiar» cuenta cierra sesión antes de entrar con la otra | `pro_account_strip.dart:77-80` | Cerrar solo al entrar con la otra |
| A17 | Baja | Errores del servidor (`store_unavailable`, 5xx, `rate_limited`) se muestran como «Sin internet» | `account_api_datasource.dart:210-213` | Motivo `unavailable` |
| A18 | Baja | El interstitial puede colgar «Abrir frecu» y no caduca a la hora | `ads_repository_impl.dart:142-150` | Plazo y caducidad |
| A19 | Baja | Pantalla de arranque de iOS con el marcador de Flutter | `LaunchImage.imageset` | Logo o quitar la imagen |

### Estado del bloque A (2026-12-06)

Corregido en la rama, con pruebas, salvo lo que se anota:

- A1: límite de `/turn` por red (IPv4 o /64) y cuota por sala de (miembros + 1) × 12 credenciales por hora. TTL de 15 min (`TURN_TTL_SECONDS = 900`); la app y el invitado web renuevan cada 10 min. Contra muchas salas propias solo protegen los límites por red y `REQUIRE_HOST_ACCOUNT=1`.
- A7: `allowedOrigins` listo; el tope de 64 KB por mensaje se mide en bytes al recibir, por la cabecera de cada trama, y cierra el socket sin juntar el mensaje.
- A8: la pausa ahora se aplica en el `join` (cierre `4029`) y no con 429 en el upgrade. Quien vuelve con el `peerId` y `sessionToken` de un `welcome` anterior la salta.
- A19: se quitó la imagen de arranque vacía (era transparente); la pantalla de arranque queda en el fondo oscuro.
- Los arreglos del Worker (A1, A3, A8) no están desplegados.

## B. Antes de enviar: consolas, web y legal

- Desplegar `web/` (política con la sección `#cuenta`).
- Seguridad de los datos (Play) y etiquetas de privacidad (Apple): nombre, correo, ID de usuario, historial de compras.
- Cumplimiento de exportación: WebRTC trae su propio cifrado; responder el cuestionario de Apple con honestidad (puede implicar `ITSAppUsesNonExemptEncryption = true` y la autoclasificación anual del BIS).
- Términos propios en `frecu.app/terminos` (hoy Android enlaza el EULA de Apple).
- Alerta o tope de gasto de Cloudflare Realtime (TURN).
- Notas de revisión: la cuenta es opcional; solo se exige al anfitrión por internet.
- Descripción del Services ID de Apple como «Frecu» (P528).

### Avance de B y C (2026-12-06)

- Términos propios en `docs/terminos.md` → `web/public/terminos.html` (`/terminos`, es y en, en el sitemap); falta revisión legal, desplegar y cambiar `ProLinks.terms` en Android.
- Política: la sección `#cuenta` ya dice el cifrado del token de Apple y el plazo de 90 días de la sesión.
- `docs/tiendas.md`: respuestas de Seguridad de los datos y etiquetas de Apple con cuentas, notas de revisión y análisis de exportación (WebRTC trae su propio cifrado: `ITSAppUsesNonExemptEncryption` queda como decisión legal).
- `ios/Runner/PrivacyInfo.xcprivacy` propio, en los recursos de Runner.
- Arranque: preferencias en una sola ida y en paralelo con el almacén cifrado y Firebase (`docs/rendimiento.md`).
- Banner bajo la sala: sin teléfono no se pudo medir; el método está en `docs/rendimiento.md`.

## C. Primera actualización

- Código de 4 cifras: ✔ tope global por frecu (15 rechazos en 60 s pausan 30 s) y en BLE sin olvido LRU de bloqueados (2026-12-06). Quedan 6 cifras o alfanumérico y PAKE para PIN.
- ✔ Señalización local por TLS con certificado por frecu y huella en la invitación (TOFU por mDNS e IP); protocolo 2 (2026-12-06).
- Reembolsos: Pro sigue activo hasta vencer; App Store Server Notifications v2 y Google RTDN, o reconsulta cada 24 h.
- Vincular compras con `appAccountToken` / `obfuscatedAccountId`.
- Revocar sesiones (`session_epoch`) y `nonce`/`state` en Apple (y Google).
- Compras de sandbox aceptadas en producción: guardar el entorno.
- Sesión que sobrevive a desinstalar en iOS (Keychain).
- ✔ HCE solo con la hoja de invitar abierta, `FLAG_SECURE` en Android y QR oculto al grabar en iOS; `h` solo privada o de enlace local (2026-12-06).
- Arranque: ~10 lecturas de preferencias en serie y Keystore antes del primer cuadro.
- Doble `POST /pro/link` en cada arranque; reconsulta sin fin de un Pro vencido; consultas D1 encadenadas.
- Banner vivo debajo de la sala (medir fps).
- Pro de iOS de versiones anteriores no se liga a la cuenta sin «Restaurar»; nombre de Apple perdido si falla la primera llamada; textos `account.proLinked`/`signedIn` sin usar.
- `PrivacyInfo.xcprivacy` propio; borrado por correo con «Ocultar mi correo»; notificaciones servidor a servidor de Sign in with Apple.

## Revisado y correcto (resumen)

JWT (algoritmos fijos, `kid`, `iss`, `aud`, `exp`), sesiones HMAC en tiempo constante, AES-GCM, consultas D1 con parámetros, tope de cuerpos, cabeceras de seguridad y CSP, IP desde `CF-Connecting-IP`, topes del Durable Object, logs sin datos sensibles; servidor local (join obligatorio, topes, remitente fijado por el servidor), almacenamiento cifrado, sin excepciones TLS/ATS, componentes no exportados, firma release obligatoria; `targetSdk` 36, Play Billing 9.1.0, 16 KB, permisos y Foreground Service coherentes, `NS*UsageDescription` es/en, Sign in with Apple y borrado de cuenta (4.8, 5.1.1(v)), textos de suscripción; cachés de JWKS, índices D1, relé O(n), backoff del relé, mDNS pausado en la sala.

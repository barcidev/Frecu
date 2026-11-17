---
kind: standard
epic: 20261117-abrir-la-app-al-tocar-el-enlace-de-la-frecu-si
slice: C5
---

# Probar en teléfonos reales con el Worker desplegado

## Objetivo

Comprobar en teléfonos reales, con el Worker ya desplegado en `join.frecu.app`, que tocar el enlace de una frecu abre la app en la tarjeta «Frecu encontrada» si está instalada y el invitado web si no (AC7 de la épica). Si las pruebas muestran un fallo, se corrige aquí con su prueba automática.

## Fuera de alcance

- Volver a desplegar el Worker o cambiar DNS: ya está desplegado y lo decide el usuario.
- La huella de Play App Signing y la clave de subida (P336): la app aún no está en Play.
- Cambiar ajustes del sistema de los teléfonos (navegador por defecto, «Abrir enlaces compatibles»).
- Publicar compilaciones en tiendas o repartirlas fuera de este Mac.

## Supuestos

- A1: El Worker desplegado (versión `f10c04d9`) ya sirve `/.well-known/assetlinks.json` y `/.well-known/apple-app-site-association` con `200` y `application/json`, y la API de Digital Asset Links de Google devuelve la declaración de `com.frecu.frecu` con la huella de depuración.
  - impacto: alto
- A2: Una compilación debug de `develop` con `--dart-define=FRECU_CLOUD_URL=https://join.frecu.app` se firma con la misma clave de depuración que la instalada en el Samsung, así que se actualiza sin borrar datos y su huella coincide con la de `assetlinks.json`.
  - impacto: alto
- A3: `adb shell am start -a android.intent.action.VIEW -c android.intent.category.BROWSABLE -d <enlace>` resuelve el intent igual que un toque en un chat cuando el dominio está verificado; tocarlo en WhatsApp y probar en iPhone lo hace la persona.
- A4: El iPhone 15 Pro sale «unavailable» en `xcrun devicectl`; la prueba en iOS depende de que la persona lo conecte y de que la firma automática active Associated Domains (P338).

## Criterios de aceptación

- AC1: CUANDO se instala en el Samsung (Android 12+) la compilación debug con el punto de encuentro `https://join.frecu.app` y se vuelve a verificar ENTONCES `pm get-app-links com.frecu.frecu` muestra `join.frecu.app: verified`.
  - test: manual
- AC2: CUANDO en el Samsung se abre con un intent `VIEW` `BROWSABLE` el enlace largo `https://join.frecu.app/j/<id>#c=…&n=…&name=…` o el corto `https://join.frecu.app/<alias>#<código>` de una frecu al aire ENTONCES se abre Frecu (no el navegador) en la tarjeta «Frecu encontrada» de esa frecu; y con el enlace de una frecu que no existe, Frecu avisa «Esa frecu ya no está al aire.».
  - test: manual
- AC3: CUANDO la persona toca el enlace de una frecu en un chat (WhatsApp) en Android con Frecu instalada y en un iPhone con Frecu instalada ENTONCES se abre la app en la tarjeta de esa frecu; y en un teléfono sin la app, se abre el invitado web como hoy.
  - test: manual
- AC4: CUANDO las pruebas en teléfonos muestran un fallo de la épica ENTONCES se corrige con su prueba automática pasando, o queda anotado en la memoria de Specty si no es de este corte.
  - test: manual

## Archivos

- modificar android/app/src/main/AndroidManifest.xml — solo si la verificación de App Links o la resolución del intent en el Samsung muestra un fallo del `intent-filter`.
- modificar lib/features/lobby/presentation/pages/lobby_page.dart — solo si al abrir el enlace en el teléfono la tarjeta o el aviso no salen como dice la épica.

## Tareas

- [x] T1: Instalar en el Samsung la compilación debug con `join.frecu.app`, verificar los App Links y abrir los enlaces largo, corto y de una frecu inexistente por `adb`
  - files: android/app/src/main/AndroidManifest.xml, lib/features/lobby/presentation/pages/lobby_page.dart
  - ac: AC1, AC2, AC4
  - verify: flutter test test/platform test/features/lobby/presentation/invite_https_link_test.dart test/features/lobby/data/invite_links_datasource_test.dart
- [ ] T2: Tocar el enlace en un chat con y sin la app en Android, y en iPhone, con la persona, y corregir o anotar lo que falle
  - files: android/app/src/main/AndroidManifest.xml, lib/features/lobby/presentation/pages/lobby_page.dart
  - ac: AC3, AC4
  - verify: flutter test test/platform test/features/lobby/presentation/invite_https_link_test.dart test/features/lobby/data/invite_links_datasource_test.dart

## Riesgos

- R1: El enlace corto y el largo necesitan una frecu por internet al aire; sin otro teléfono como anfitrión no hay frecu real. Mitigación: abrir la frecu por internet desde el propio Samsung no sirve (con una frecu activa la app ignora el enlace); se prueba la tarjeta con un id y alias inexistentes (aviso) y el enlace largo, que no consulta la red, y el resto con la persona.
- R2: iOS lee `apple-app-site-association` por la CDN de Apple, que puede tardar en actualizarse, y el iPhone no está conectado. Mitigación: queda en T2 con la persona y anotado si no se puede.
- R3: Si la persona eligió antes «Abrir en el navegador» para `join.frecu.app`, Android o iOS lo recuerdan. Mitigación: no se cambian ajustes del sistema; se le indica a la persona cómo comprobarlo.

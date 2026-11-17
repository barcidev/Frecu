---
kind: standard
epic: 20261117-abrir-la-app-al-tocar-el-enlace-de-la-frecu-si
slice: C2
---

# Android e iOS asocian `join.frecu.app` a la app (`intent-filter` con `autoVerify` y Associated Domains)

## Objetivo

Android e iOS reconocen como de Frecu los enlaces `https://join.frecu.app/j/…` y `https://join.frecu.app/<alias>`: Android con un `intent-filter` verificable (`autoVerify`) y iOS con la capacidad Associated Domains. Así, cuando el Worker publique los archivos de asociación (C1), tocar el enlace abre la app y no el navegador.

## Fuera de alcance

- Los archivos `assetlinks.json` y `apple-app-site-association` del Worker y su despliegue (C1).
- Leer el enlace https en la app y abrir la tarjeta «Frecu encontrada» (C3 y C4).
- Activar Associated Domains en el App ID del portal de Apple: lo hace la firma automática al compilar para un teléfono; queda anotado.
- Asociar `http`, `workers.dev` o `frecu.app/unirse`.
- Probar en teléfonos reales e instalar compilaciones (C5).

## Supuestos

- A1: Team ID `6C8T355C66` y bundle `com.frecu.frecu`, con firma automática; Debug, Release y Profile usan `Runner/Runner.entitlements` (`project.pbxproj`). Basta con declarar el derecho en ese archivo.
- A2: `app_links` 7.2.2 ya atiende el `Intent` `VIEW` de `MainActivity` en Android y `continueUserActivity` en iOS, también con `FlutterSceneDelegate`. No hace falta tocar `MainActivity.kt`, `AppDelegate.swift` ni `SceneDelegate.swift`.
  - impacto: alto
- A3: Ningún asset de la raíz de `join.frecu.app` (`invitado.html`, `invitado.css`, `invitado.js`, `favicon.svg`, `fuentes.css`, `_headers`, `fonts/`, `vendor/`) tiene un nombre de 6 caracteres, así que `pathPattern="/......"` solo atrapa alias.
- A4: Sin el Worker desplegado, Android 12+ no verifica el dominio y el enlace sigue abriendo el navegador; Android 11 o anterior puede mostrar el selector de apps. iOS sin el archivo tampoco asocia el dominio.

## Criterios de aceptación

- AC1: CUANDO se compila la app para Android ENTONCES `MainActivity` declara un `intent-filter` aparte con `android:autoVerify="true"`, acción `VIEW`, categorías `DEFAULT` y `BROWSABLE`, `scheme="https"`, `host="join.frecu.app"`, `pathPrefix="/j/"` y `pathPattern="/......"`, sin el esquema `frecu`; y los de `frecu://join` (`VIEW` y `NDEF_DISCOVERED`) siguen igual.
- AC2: CUANDO se compila la app para iOS ENTONCES `Runner.entitlements`, que usan Debug, Release y Profile, declara `com.apple.developer.associated-domains` con `applinks:join.frecu.app`, junto a Hotspot Configuration y NFC.

## Diseño

- **Android:** un `intent-filter` nuevo en `MainActivity`, después del de `frecu://join`: `<data android:scheme="https" android:host="join.frecu.app" />`, `<data android:pathPrefix="/j/" />` y `<data android:pathPattern="/......" />` (6 caracteres cualesquiera; `pathAdvancedPattern` exige API 31). Va aparte porque `autoVerify` solo admite `http`/`https`.
- **iOS:** `<key>com.apple.developer.associated-domains</key>` con `<array><string>applinks:join.frecu.app</string></array>` en `Runner.entitlements`, sin `?mode=developer`: iOS lee el archivo por la CDN de Apple.
- **Prueba:** `test/platform/app_links_platform_test.dart` lee el manifiesto y los derechos como texto, igual que `nfc_platform_test.dart`.

## Archivos

- modificar android/app/src/main/AndroidManifest.xml — `intent-filter` https de `join.frecu.app` con `autoVerify` en `MainActivity`
- modificar ios/Runner/Runner.entitlements — Associated Domains con `applinks:join.frecu.app`
- crear test/platform/app_links_platform_test.dart — comprueba el `intent-filter` verificable, que siguen los de `frecu://join` y el derecho de Associated Domains
- modificar docs/plataforma.md — App Links en Android y Associated Domains en iOS
- modificar docs/tiendas.md — capacidad Associated Domains del App ID

## Tareas

- [x] T1: Android e iOS declaran `join.frecu.app` (App Links verificados y Associated Domains)
  - files: android/app/src/main/AndroidManifest.xml, ios/Runner/Runner.entitlements, test/platform/app_links_platform_test.dart, docs/plataforma.md, docs/tiendas.md
  - ac: AC1, AC2
  - verify: flutter test test/platform && plutil -lint ios/Runner/Runner.entitlements && xmllint --noout android/app/src/main/AndroidManifest.xml

## Riesgos

- R1: Compilar para un iPhone con un perfil sin Associated Domains falla al firmar. Mitigación: la firma automática de Xcode la activa en el App ID; si no, activarla a mano en el portal de Apple. Queda anotado.
- R2: Hay otros cambios en paralelo que pueden tocar `AndroidManifest.xml`. Mitigación: el cambio es un bloque nuevo, sin tocar lo demás.

## Cierre

### Resumen

`MainActivity` suma un `intent-filter` `VIEW` con `android:autoVerify="true"` para `https://join.frecu.app` (`pathPrefix="/j/"` y `pathPattern="/......"`), aparte de los de `frecu://join`, y `Runner.entitlements` declara Associated Domains con `applinks:join.frecu.app`. Prueba en `test/platform/app_links_platform_test.dart`; `docs/plataforma.md` y `docs/tiendas.md` lo cuentan.

### Desviaciones (respecto al plan)

- Ninguna.

### Decisiones

- Sin `?mode=developer` en `applinks:`: iOS lee el archivo por la CDN de Apple, como en producción.
- No se tocaron `MainActivity.kt`, `AppDelegate.swift` ni `SceneDelegate.swift`: `app_links` ya recibe el `Intent` y `continueUserActivity`.

### Pendientes

- P338: activar Associated Domains en el App ID `6C8T355C66.com.frecu.frecu` si la firma automática no lo hace al compilar para un iPhone.
- Desplegar el Worker con los archivos de asociación (C1) y probar en teléfonos reales (C5).

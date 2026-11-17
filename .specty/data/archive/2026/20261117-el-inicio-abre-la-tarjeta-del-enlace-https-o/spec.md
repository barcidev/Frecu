---
kind: standard
epic: 20261117-abrir-la-app-al-tocar-el-enlace-de-la-frecu-si
slice: C4
---

# El inicio abre la tarjeta del enlace https o avisa por qué no

## Objetivo

Cuando el enlace https de una frecu (`join.frecu.app/j/<id>#c=…` o el corto `join.frecu.app/7KQ2X9#4827`) abre la app, el inicio lo convierte con `ResolveInviteLink` (C3) y abre la tarjeta «Frecu encontrada» como un QR leído. Si no puede, avisa con un toast por qué: la frecu ya no está al aire, no hay internet o al enlace le falta el código. Los enlaces de otro host y los de una app sin punto de encuentro se siguen ignorando.

## Fuera de alcance

- Cambiar `ResolveInviteLink`, `InviteAliasLookup`, `InviteAliasDataSource` o `CloudConfig`: son de C3 y ya están en develop.
- El Worker, el manifiesto de Android y los entitlements de iOS (C1 y C2), y probar en teléfonos reales (C5).
- Que el escáner QR de la app lea enlaces https: sigue leyendo `frecu://join`.
- Mostrar una espera mientras se resuelve el alias.
- Todo `lib/features/room/`: hay otro cambio en paralelo.

## Supuestos

- A1: Los fallos de `ResolveInviteLink` son los de C3: `Failure.hostUnreachable()` (alias libre o respuesta que no es una frecu), `Failure.network()` (sin conexión, otro estado, sin respuesta en 5 s o sin punto de encuentro) y `Failure.invalidAccessCode()` (sin código, id o alias inválidos u otra ruta). El inicio los traduce por su tipo, sin mirar el mensaje.
  - impacto: alto
- A2: El aviso es `FrToast.drawn(icon: FrIcons.alert, …)` con `showFrToast` y su duración de siempre, como el de Ajustes cuando no se puede guardar.
- A3: `inviteLinksProvider` pasa a `@Riverpod(keepAlive: true)` con el mismo nombre, así `nfc_join_test.dart` lo sigue reemplazando con `overrideWithValue`.
- A4: Como `InviteAliasDataSource`, `InviteLinksDataSource` toma por defecto `CloudConfig.fromEnvironment`, que en las pruebas está vacío; el provider le pasa `cloudConfigProvider`.
- A5: Si llegan dos enlaces seguidos mientras se resuelve un alias, cada uno se resuelve por su cuenta, como hoy con dos `frecu://join` seguidos.

## Criterios de aceptación

- AC1: CUANDO llega a la app el enlace largo `https://<host del punto de encuentro>/j/<id>#c=<código>&n=<semitono>&name=<nombre>` sin frecu activa ENTONCES el inicio abre la tarjeta «Frecu encontrada» con ese nombre y esa nota, como un QR leído y sin consultar la red, y Unirme entra por internet con ese id y ese código.
- AC2: CUANDO llega el enlace corto `https://<host>/<alias>#<código>` (también con `#c=<código>` o el alias en minúsculas) ENTONCES el inicio pide al punto de encuentro la frecu del alias en mayúsculas, sin el código, y abre la tarjeta con el id, el nombre y la nota que le da, y el código del fragmento; Unirme entra por internet con ese id y ese código.
- AC3: CUANDO el enlace https no se puede abrir ENTONCES el inicio no abre la tarjeta y avisa con un toast: «Esa frecu ya no está al aire.» si el punto de encuentro dice que el alias no es de una frecu al aire; «No se pudo abrir el enlace. Revisa que tengas internet.» sin conexión, con otro estado o sin respuesta a tiempo; y «Al enlace le falta el código de la frecu.» si le falta el código o su id o su alias no son válidos. En inglés: «That frecu is no longer on the air.», «Couldn't open the link. Check that you have internet.» y «The link is missing the frecu's code.».
- AC4: CUANDO llega un enlace https de otro host, o la app no tiene punto de encuentro ENTONCES no abre nada y no consulta la red. `frecu://join?…` sigue abriendo su tarjeta como hoy, y con una frecu activa todo enlace se ignora como hoy, también si la frecu empezó mientras se resolvía el alias.

## Diseño

- **`InviteLinksDataSource`** (`lib/features/lobby/data/datasources/invite_links_datasource.dart`):
  - Constructor `({Stream<Uri>? links, CloudConfig config = CloudConfig.fromEnvironment})`.
  - `watch()` deja pasar `frecu://join` como hoy o `config.isOwnLink(uri)`.
- **Providers** (`@riverpod`):
  - `invite_links_provider.dart`: `@Riverpod(keepAlive: true) InviteLinksDataSource inviteLinks(Ref ref)` con `config: ref.watch(cloudConfigProvider)`; el nombre sigue siendo `inviteLinksProvider`.
  - `resolve_invite_link_provider.dart` (nuevo):
    - `@Riverpod(keepAlive: true) InviteAliasLookup inviteAliasLookup(Ref ref)` → `InviteAliasDataSource(config: ref.watch(cloudConfigProvider))`, como `turnCredentials`.
    - `@riverpod ResolveInviteLink resolveInviteLink(Ref ref)` → `ResolveInviteLink(ref.watch(inviteAliasLookupProvider))`, como `stopPublishingRoom`.
- **`LobbyPage`** (`lib/features/lobby/presentation/pages/lobby_page.dart`):
  - Escucha los enlaces con `(link) => unawaited(_onLink(link))`.
  - `_onLink` sale si no está montado o hay frecu activa; espera `ref.read(resolveInviteLinkProvider)(link)`; vuelve a comprobar `mounted` y que no haya frecu activa.
  - Si sale bien, `context.router.push(ScanQrRoute(invite: data))`. Si falla, `showFrToast(context, FrToast.drawn(icon: FrIcons.alert, message: …))` con `failure.maybeWhen`:
    - `hostUnreachable` → `t.lobby.join.link.offAir`.
    - `network` → `t.lobby.join.link.unreachable`.
    - Lo demás → `t.lobby.join.link.missingCode`.
- **Textos** (slang): `lobby.join.link.{offAir, unreachable, missingCode}` en `strings.i18n.json` y `strings_en.i18n.json`; se regenera con `dart run slang`.
- **Pruebas:**
  - `invite_links_datasource_test.dart`: el filtro con un `CloudConfig` de prueba, con `links`.
  - `invite_link_strings_test.dart`: los tres textos en `es` y en `en`, como `share_audio_strings_test.dart`.
  - `invite_https_link_test.dart`: como `nfc_join_test.dart` (mismo `_TestRouter`, `pumpLobby` y repositorios simulados), con `cloudConfigProvider` en `https://join.frecu.app`, `inviteLinksProvider` con un `StreamController` y `inviteAliasLookupProvider` con un falso que anota alias y código y puede esperar un `Completer`. La tarjeta se comprueba leyendo `ScanQrPage.invite` con `ParseInviteFromQr`, y Unirme con `verify` sobre `RoomRepository.joinInternetRoom`.

## Archivos

- modificar lib/features/lobby/data/datasources/invite_links_datasource.dart — deja pasar también los enlaces `http(s)` del punto de encuentro (`config.isOwnLink`)
- modificar lib/features/lobby/presentation/providers/invite_links_provider.dart — `@Riverpod(keepAlive: true)` que pasa `cloudConfigProvider`
- crear lib/features/lobby/presentation/providers/invite_links_provider.g.dart — generado por `build_runner`
- crear lib/features/lobby/presentation/providers/resolve_invite_link_provider.dart — providers `inviteAliasLookup` y `resolveInviteLink`
- crear lib/features/lobby/presentation/providers/resolve_invite_link_provider.g.dart — generado por `build_runner`
- modificar lib/features/lobby/presentation/pages/lobby_page.dart — `_onLink` resuelve el enlace, abre la tarjeta o avisa con un toast
- modificar lib/i18n/strings.i18n.json — textos `lobby.join.link` en español
- modificar lib/i18n/strings_en.i18n.json — textos `lobby.join.link` en inglés
- modificar lib/i18n/strings.g.dart — generado por slang
- modificar lib/i18n/strings_es.g.dart — generado por slang
- modificar lib/i18n/strings_en.g.dart — generado por slang
- crear test/features/lobby/data/invite_links_datasource_test.dart — pruebas del filtro de enlaces
- crear test/features/lobby/presentation/invite_https_link_test.dart — pruebas del inicio con enlaces https: tarjeta, alias, toasts y enlaces ignorados
- crear test/i18n/invite_link_strings_test.dart — los textos del aviso en español y en inglés

## Tareas

- [x] T1: `InviteLinksDataSource` deja pasar los enlaces del punto de encuentro, y `inviteLinksProvider` le pasa `cloudConfigProvider`
  - files: lib/features/lobby/data/datasources/invite_links_datasource.dart, lib/features/lobby/presentation/providers/invite_links_provider.dart, lib/features/lobby/presentation/providers/invite_links_provider.g.dart, test/features/lobby/data/invite_links_datasource_test.dart
  - ac: AC4
  - verify: flutter test test/features/lobby/data/invite_links_datasource_test.dart test/features/nfc_invite/presentation/nfc_join_test.dart
- [x] T2: Textos `lobby.join.link` en es y en (slang)
  - files: lib/i18n/strings.i18n.json, lib/i18n/strings_en.i18n.json, lib/i18n/strings.g.dart, lib/i18n/strings_es.g.dart, lib/i18n/strings_en.g.dart, test/i18n/invite_link_strings_test.dart
  - ac: AC3
  - verify: flutter test test/i18n/invite_link_strings_test.dart
- [x] T3: Providers `inviteAliasLookup` y `resolveInviteLink`; el inicio resuelve el enlace https y abre la tarjeta o avisa con un toast
  - files: lib/features/lobby/presentation/providers/resolve_invite_link_provider.dart, lib/features/lobby/presentation/providers/resolve_invite_link_provider.g.dart, lib/features/lobby/presentation/pages/lobby_page.dart, test/features/lobby/presentation/invite_https_link_test.dart
  - ac: AC1, AC2, AC3, AC4
  - verify: flutter test test/features/lobby/presentation/invite_https_link_test.dart test/features/nfc_invite/presentation/nfc_join_test.dart test/features/lobby/presentation/lobby_page_test.dart && flutter analyze

## Riesgos

- R1: Un alias que tarda deja el inicio sin respuesta hasta 5 s. Mitigación: al terminar se vuelve a comprobar que siga montado y sin frecu activa; si falla, el toast dice que revise el internet.
- R2: El inicio pasa de 300 líneas. Mitigación: el cambio es corto (un método y la traducción del fallo); si la revisión de tamaño avisa, se anota.

## Cierre

### Resumen

El inicio abre la tarjeta «Frecu encontrada» con el enlace https de una frecu: `InviteLinksDataSource` deja pasar los enlaces del punto de encuentro (`isOwnLink`) y `LobbyPage._onLink` los convierte con `ResolveInviteLink` (el corto, preguntando su alias). Si no puede, avisa con un toast por qué: la frecu ya no está al aire, no hay internet o al enlace le falta el código. Los textos están en español e inglés.

### Desviaciones

- `InviteLinksDataSource` recibe `CloudConfig? config` y usa `CloudConfig.fromEnvironment` si falta, en vez de `CloudConfig config = CloudConfig.fromEnvironment`. Con el valor por defecto en la firma, la prueba de T1 que pasa `CloudConfig.disabled` disparaba `avoid_redundant_argument_values` (en el análisis los dos valen `''`), y esa prueba ya estaba bloqueada. Se pidió el archivo al alcance de T3.

### Decisiones

- `inviteLinksProvider` pasó a `@Riverpod(keepAlive: true)` con el mismo nombre; `nfc_join_test.dart` lo sigue reemplazando sin cambios.
- `inviteAliasLookup` es `keepAlive` como `turnCredentials`; `resolveInviteLink` es `@riverpod` como `stopPublishingRoom`.
- El fallo se traduce con `failure.maybeWhen`: `hostUnreachable` → `offAir`, `network` → `unreachable` y lo demás → `missingCode`.
- `invite_https_link_test.dart` pasa de 400 líneas porque repite el andamiaje de `nfc_join_test.dart` (router de prueba y repositorios simulados); es una sola responsabilidad y no se parte.

### Pendientes

- Ninguno de este corte; probar en teléfonos reales con el Worker desplegado es C5.

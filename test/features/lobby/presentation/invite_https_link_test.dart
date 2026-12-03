// AC1: CUANDO llega a la app el enlace largo `https://<host del punto de encuentro>/j/<id>#c=<código>&n=<semitono>&name=<nombre>` sin frecu activa ENTONCES el inicio abre la tarjeta «Frecu encontrada» con ese nombre y esa nota, como un QR leído y sin consultar la red, y Unirme entra por internet con ese id y ese código.
// AC2: CUANDO llega el enlace corto `https://<host>/<alias>#<código>` (también con `#c=<código>` o el alias en minúsculas) ENTONCES el inicio pide al punto de encuentro la frecu del alias en mayúsculas, sin el código, y abre la tarjeta con el id, el nombre y la nota que le da, y el código del fragmento; Unirme entra por internet con ese id y ese código.
// AC3: CUANDO el enlace https no se puede abrir ENTONCES el inicio no abre la tarjeta y avisa con un toast: «Esa frecu ya no está al aire.» si el punto de encuentro dice que el alias no es de una frecu al aire; «No se pudo abrir el enlace. Revisa que tengas internet.» sin conexión, con otro estado o sin respuesta a tiempo; y «Al enlace le falta el código de la frecu.» si le falta el código o su id o su alias no son válidos. En inglés: «That frecu is no longer on the air.», «Couldn't open the link. Check that you have internet.» y «The link is missing the frecu's code.».
// AC4: CUANDO llega un enlace https de otro host, o la app no tiene punto de encuentro ENTONCES no abre nada y no consulta la red. `frecu://join?…` sigue abriendo su tarjeta como hoy, y con una frecu activa todo enlace se ignora como hoy, también si la frecu empezó mientras se resolvía el alias.
import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/app.dart';
import 'package:frecu/app/router/app_router.dart';
import 'package:frecu/app/router/app_router.gr.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_button.dart';
import 'package:frecu/core/design/widgets/fr_toast.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/lobby/data/datasources/invite_links_datasource.dart';
import 'package:frecu/features/lobby/domain/entities/nearby_room.dart';
import 'package:frecu/features/lobby/domain/repositories/discovery_repository.dart';
import 'package:frecu/features/lobby/domain/repositories/invite_alias_lookup.dart';
import 'package:frecu/features/lobby/domain/usecases/parse_invite_from_qr.dart';
import 'package:frecu/features/lobby/presentation/pages/scan_qr_page.dart';
import 'package:frecu/features/lobby/presentation/providers/discovery_provider.dart';
import 'package:frecu/features/lobby/presentation/providers/invite_links_provider.dart';
import 'package:frecu/features/lobby/presentation/providers/resolve_invite_link_provider.dart';
import 'package:frecu/features/network/domain/entities/network_state.dart';
import 'package:frecu/features/network/domain/repositories/network_repository.dart';
import 'package:frecu/features/network/presentation/providers/network_provider.dart';
import 'package:frecu/features/room/domain/entities/room.dart';
import 'package:frecu/features/room/domain/entities/room_invite.dart';
import 'package:frecu/features/room/domain/entities/room_note.dart';
import 'package:frecu/features/room/domain/repositories/room_repository.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/settings/data/repositories/preferences_repository_impl.dart';
import 'package:frecu/features/settings/presentation/providers/preferences_provider.dart';
import 'package:frecu/i18n/strings.g.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _MockDiscoveryRepository extends Mock implements DiscoveryRepository {}

class _MockNetworkRepository extends Mock implements NetworkRepository {}

class _MockRoomRepository extends Mock implements RoomRepository {}

const _cloud = CloudConfig('https://join.frecu.app');

const _id = '0123456789abcdef0123456789abcdef';

const _aliasId = 'fedcba9876543210fedcba9876543210';

/// Punto de encuentro falso: anota cada alias y código que le piden y
/// responde con la frecu [_aliasId] «Ruta» en Mi₅, con [failure] o, si hay
/// [pending], cuando la prueba lo completa.
class _Lookup implements InviteAliasLookup {
  Failure? failure;
  Completer<void>? pending;
  final List<(String, String)> calls = [];

  @override
  bool get isAvailable => true;

  @override
  Future<Result<RoomInvite>> resolve({
    required String alias,
    required String accessCode,
  }) async {
    calls.add((alias, accessCode));
    if (pending case final pending?) await pending.future;
    if (failure case final failure?) return Result.failure(failure);
    return Result.success(
      RoomInvite(
        host: '',
        port: 0,
        roomId: _aliasId,
        accessCode: accessCode,
        note: RoomNote.tryFromSemitone(16),
        name: 'Ruta',
        internetId: _aliasId,
      ),
    );
  }
}

const _scannerStub = Key('scanner_stub');

/// El escáner no enciende la cámara; la frecu activa se sustituye.
class _TestRouter extends AppRouter {
  @override
  List<AutoRoute> get routes => [
    for (final route in super.routes)
      if (route.name == ScanQrRoute.name)
        AutoRoute(
          page: PageInfo(
            ScanQrRoute.name,
            builder: (data) => ScanQrPage(
              invite: data
                  .argsAs<ScanQrRouteArgs>(orElse: ScanQrRouteArgs.new)
                  .invite,
              scannerBuilder: (_, _, _) =>
                  const ColoredBox(color: Colors.black, key: _scannerStub),
            ),
          ),
          path: '/scan-qr',
        )
      else if (route.name == RoomRoute.name)
        AutoRoute(
          page: PageInfo(RoomRoute.name, builder: (_) => const SizedBox()),
          path: '/room/:roomId',
        )
      else
        route,
  ];
}

const _invite =
    'frecu://join?h=192.168.49.1&p=47800&r=room-nfc&c=4827&n=9&name=Caravana';

const _long = 'https://join.frecu.app/j/$_id#c=4827&n=9&name=Caravana';

const _short = 'https://join.frecu.app/7KQ2X9#4827';

Finder _button(String label) => find.byWidgetPredicate(
  (widget) => widget is FrButton && widget.label == label,
);

Finder _toast(String message) => find.byWidgetPredicate(
  (widget) =>
      widget is FrToast &&
      widget.message == message &&
      widget.drawnIcon == FrIcons.alert,
);

/// La invitación con la que se abrió la tarjeta «Frecu encontrada».
RoomInvite _openedInvite(WidgetTester tester) {
  final page = tester.widget<ScanQrPage>(find.byType(ScanQrPage));
  return const ParseInviteFromQr().parse(page.invite!).dataOrNull!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockDiscoveryRepository discovery;
  late _MockNetworkRepository network;
  late _MockRoomRepository rooms;
  late StreamController<Uri> links;
  late _Lookup lookup;

  setUpAll(() => LocaleSettings.setLocale(AppLocale.en));

  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.es);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          PreferencesRepositoryImpl.displayNameKey: 'Ana',
        });
    discovery = _MockDiscoveryRepository();
    network = _MockNetworkRepository();
    rooms = _MockRoomRepository();
    links = StreamController<Uri>.broadcast();
    lookup = _Lookup();
    when(() => discovery.watchNearbyRooms())
        .thenAnswer((_) => Stream.value(const <NearbyRoom>[]));
    when(() => discovery.dispose()).thenAnswer((_) async {});
    when(() => network.watchNetworkState()).thenAnswer(
      (_) => Stream.value(
        const NetworkState.connected(
          ipAddress: '192.168.49.20',
          interfaceName: 'wlan0',
          isHotspot: false,
        ),
      ),
    );
    when(() => rooms.getLocalIpAddress()).thenAnswer((_) async => null);
    when(
      () => rooms.joinInternetRoom(
        internetId: any(named: 'internetId'),
        accessCode: any(named: 'accessCode'),
        displayName: any(named: 'displayName'),
      ),
    ).thenAnswer((_) async => const Result.failure(Failure.hostUnreachable()));
  });

  tearDown(() {
    LocaleSettings.setLocaleSync(AppLocale.es);
    return links.close();
  });

  Future<(AppRouter, ProviderContainer)> pumpLobby(
    WidgetTester tester, {
    CloudConfig cloud = _cloud,
  }) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final container = ProviderContainer(
      overrides: [
        discoveryRepositoryProvider.overrideWithValue(discovery),
        networkRepositoryProvider.overrideWithValue(network),
        roomRepositoryProvider.overrideWithValue(rooms),
        cloudConfigProvider.overrideWithValue(cloud),
        inviteLinksProvider.overrideWithValue(
          InviteLinksDataSource(links: links.stream, config: cloud),
        ),
        inviteAliasLookupProvider.overrideWithValue(lookup),
      ],
    );
    addTearDown(container.dispose);
    await container.read(preferencesProvider.future);
    final router = _TestRouter();
    await tester.pumpWidget(
      TranslationProvider(
        child: UncontrolledProviderScope(
          container: container,
          child: FrecuApp(appRouter: router),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (router, container);
  }

  /// Deja pasar el toast hasta que se va.
  Future<void> letToastGo(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  }

  /// Entra a otra frecu, como si se hubiera unido desde otro lado.
  Future<void> joinAnotherRoom(
    WidgetTester tester,
    ProviderContainer container,
  ) async {
    when(
      () => rooms.joinRoom(
        hostAddress: any(named: 'hostAddress'),
        port: any(named: 'port'),
        accessCode: any(named: 'accessCode'),
        displayName: any(named: 'displayName'),
      ),
    ).thenAnswer(
      (_) async => Result.success(
        Room(
          id: 'room-1',
          name: 'Otra',
          hostAddress: '192.168.49.1',
          port: 47800,
          accessCode: '1111',
          createdAt: DateTime(2026, 11, 10),
        ),
      ),
    );
    await container
        .read(roomNotifierProvider.notifier)
        .joinRoom(
          hostAddress: '192.168.49.1',
          port: 47800,
          accessCode: '1111',
          displayName: 'Ana',
        );
    await tester.pumpAndSettle();
  }

  group('AC1: el enlace largo', () {
    testWidgets('AC1: abre la tarjeta con su nombre y su nota, sin consultar '
        'la red, y Unirme entra por internet con su id y su código', (
      tester,
    ) async {
      await pumpLobby(tester);

      links.add(Uri.parse(_long));
      await tester.pumpAndSettle();

      expect(find.byType(ScanQrPage), findsOneWidget);
      expect(find.text('FRECU ENCONTRADA · POR INTERNET'), findsOneWidget);
      expect(find.text('Caravana'), findsOneWidget);
      expect(lookup.calls, isEmpty);
      final invite = _openedInvite(tester);
      expect(invite.internetId, _id);
      expect(invite.roomId, _id);
      expect(invite.host, isEmpty);
      expect(invite.accessCode, '4827');
      expect(invite.note, RoomNote.tryFromSemitone(9));
      expect(invite.name, 'Caravana');

      await tester.tap(_button('Unirme'));
      await tester.pumpAndSettle();

      verify(
        () => rooms.joinInternetRoom(
          internetId: _id,
          accessCode: '4827',
          displayName: any(named: 'displayName'),
        ),
      ).called(1);
      verifyNever(
        () => rooms.joinRoom(
          hostAddress: any(named: 'hostAddress'),
          port: any(named: 'port'),
          accessCode: any(named: 'accessCode'),
          displayName: any(named: 'displayName'),
        ),
      );
    });
  });

  group('AC2: el enlace corto', () {
    testWidgets('AC2: pide el alias sin el código y abre la tarjeta con la '
        'frecu que da el punto de encuentro; Unirme entra por internet', (
      tester,
    ) async {
      await pumpLobby(tester);

      links.add(Uri.parse(_short));
      await tester.pumpAndSettle();

      expect(lookup.calls, [('7KQ2X9', '4827')]);
      expect(find.byType(ScanQrPage), findsOneWidget);
      expect(find.text('Ruta'), findsOneWidget);
      final invite = _openedInvite(tester);
      expect(invite.internetId, _aliasId);
      expect(invite.roomId, _aliasId);
      expect(invite.accessCode, '4827');
      expect(invite.note, RoomNote.tryFromSemitone(16));
      expect(invite.name, 'Ruta');

      await tester.tap(_button('Unirme'));
      await tester.pumpAndSettle();

      verify(
        () => rooms.joinInternetRoom(
          internetId: _aliasId,
          accessCode: '4827',
          displayName: any(named: 'displayName'),
        ),
      ).called(1);
    });

    testWidgets('AC2: con `#c=<código>` o el alias en minúsculas pide el '
        'alias en mayúsculas', (tester) async {
      final (router, _) = await pumpLobby(tester);

      for (final link in [
        'https://join.frecu.app/7kq2x9#4827',
        'https://join.frecu.app/7KQ2X9#c=4827',
      ]) {
        links.add(Uri.parse(link));
        await tester.pumpAndSettle();
        expect(find.byType(ScanQrPage), findsOneWidget, reason: link);
        expect(_openedInvite(tester).accessCode, '4827', reason: link);
        router.popUntilRoot();
        await tester.pumpAndSettle();
      }

      expect(lookup.calls, [('7KQ2X9', '4827'), ('7KQ2X9', '4827')]);
    });
  });

  group('AC3: el enlace que no se puede abrir', () {
    testWidgets('AC3: si la frecu ya no está al aire, no abre la tarjeta y '
        'lo avisa', (tester) async {
      await pumpLobby(tester);
      lookup.failure = const Failure.hostUnreachable();

      links.add(Uri.parse(_short));
      await tester.pumpAndSettle();

      expect(find.byType(ScanQrPage), findsNothing);
      expect(_toast('Esa frecu ya no está al aire.'), findsOneWidget);
      await letToastGo(tester);
    });

    testWidgets('AC3: sin internet o sin respuesta del punto de encuentro, '
        'no abre la tarjeta y pide revisar el internet', (tester) async {
      await pumpLobby(tester);
      lookup.failure = const Failure.network();

      links.add(Uri.parse(_short));
      await tester.pumpAndSettle();

      expect(find.byType(ScanQrPage), findsNothing);
      expect(
        _toast('No se pudo abrir el enlace. Revisa que tengas internet.'),
        findsOneWidget,
      );
      await letToastGo(tester);
    });

    testWidgets('AC3: sin código o con un id o un alias inválidos, avisa que '
        'le falta el código, sin consultar la red', (tester) async {
      await pumpLobby(tester);

      for (final link in [
        'https://join.frecu.app/j/$_id#n=9&name=Caravana',
        'https://join.frecu.app/j/not-a-room#c=4827',
        'https://join.frecu.app/7KQ2X0#4827',
        'https://join.frecu.app/7KQ2X9',
      ]) {
        links.add(Uri.parse(link));
        await tester.pumpAndSettle();

        expect(find.byType(ScanQrPage), findsNothing, reason: link);
        expect(
          _toast('Al enlace le falta el código de la frecu.'),
          findsOneWidget,
          reason: link,
        );
        await letToastGo(tester);
      }

      expect(lookup.calls, isEmpty);
    });

    testWidgets('AC3: en inglés, el aviso sale en inglés', (tester) async {
      LocaleSettings.setLocaleSync(AppLocale.en);
      await pumpLobby(tester);
      lookup.failure = const Failure.hostUnreachable();

      links.add(Uri.parse(_short));
      await tester.pumpAndSettle();

      expect(_toast('That frecu is no longer on the air.'), findsOneWidget);
      await letToastGo(tester);
    });

    testWidgets('AC4: si el punto de encuentro responde versionMismatch, no '
        'abre la tarjeta y muestra el aviso de versión', (tester) async {
      await pumpLobby(tester);
      lookup.failure = const Failure.versionMismatch();

      links.add(Uri.parse(_short));
      await tester.pumpAndSettle();

      expect(find.byType(ScanQrPage), findsNothing);
      expect(
        _toast('Esta frecu usa otra versión de Frecu.'),
        findsOneWidget,
      );
      await letToastGo(tester);
    });
  });

  group('AC4: los enlaces que se ignoran', () {
    testWidgets('AC4: un enlace https de otro host no abre nada ni consulta '
        'la red', (tester) async {
      await pumpLobby(tester);

      links
        ..add(Uri.parse('https://otro.app/7KQ2X9#4827'))
        ..add(Uri.parse('https://otro.app/j/$_id#c=4827'));
      await tester.pumpAndSettle();

      expect(find.byType(ScanQrPage), findsNothing);
      expect(find.byType(FrToast), findsNothing);
      expect(lookup.calls, isEmpty);
    });

    testWidgets('AC4: sin punto de encuentro, el enlace https no abre nada '
        'ni consulta la red', (tester) async {
      await pumpLobby(tester, cloud: CloudConfig.disabled);

      links
        ..add(Uri.parse(_short))
        ..add(Uri.parse(_long));
      await tester.pumpAndSettle();

      expect(find.byType(ScanQrPage), findsNothing);
      expect(find.byType(FrToast), findsNothing);
      expect(lookup.calls, isEmpty);
    });

    testWidgets('AC4: frecu://join sigue abriendo su tarjeta', (tester) async {
      await pumpLobby(tester);

      links.add(Uri.parse(_invite));
      await tester.pumpAndSettle();

      expect(find.byType(ScanQrPage), findsOneWidget);
      expect(find.text('Caravana'), findsOneWidget);
      expect(lookup.calls, isEmpty);
    });

    testWidgets('AC4: con una frecu activa, el enlace https se ignora', (
      tester,
    ) async {
      final (_, container) = await pumpLobby(tester);
      await joinAnotherRoom(tester, container);

      links
        ..add(Uri.parse(_short))
        ..add(Uri.parse(_long));
      await tester.pumpAndSettle();

      expect(find.byType(ScanQrPage), findsNothing);
      expect(find.byType(FrToast), findsNothing);
      expect(lookup.calls, isEmpty);
    });

    testWidgets('AC4: si la frecu empieza mientras se resuelve el alias, el '
        'enlace se ignora', (tester) async {
      final (_, container) = await pumpLobby(tester);
      final pending = lookup.pending = Completer<void>();

      links.add(Uri.parse(_short));
      await tester.pumpAndSettle();
      expect(lookup.calls, [('7KQ2X9', '4827')]);

      await joinAnotherRoom(tester, container);
      pending.complete();
      await tester.pumpAndSettle();

      expect(find.byType(ScanQrPage), findsNothing);
      expect(find.byType(FrToast), findsNothing);
    });
  });
}

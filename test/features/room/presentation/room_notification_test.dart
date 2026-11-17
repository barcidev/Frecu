import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/design/tokens/fr_colors.dart';
import 'package:frecu/features/room/data/datasources/foreground_service_datasource.dart';
import 'package:frecu/features/room/domain/entities/audio_route.dart';
import 'package:frecu/features/room/domain/entities/room_note.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/presentation/pages/room_notification.dart';
import 'package:frecu/features/room/presentation/widgets/host_silence.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh_scene.dart';
import 'package:frecu/features/room/presentation/widgets/room_notification_art.dart';
import 'package:frecu/features/room/presentation/widgets/room_talk.dart';
import 'package:frecu/i18n/strings.g.dart';

const _me = MeshNode(id: 'me', name: 'Ana', slot: 0, isMe: true);
const _andres = MeshNode(id: 'a', name: 'Andrés', slot: 3, isHost: true);
const _beto = MeshNode(id: 'b', name: 'Beto', slot: 1);

List<MeshNode?> _nodes(List<MeshNode> present) {
  final nodes = List<MeshNode?>.filled(meshSlotCount, null);
  for (final node in present) {
    nodes[node.slot] = node;
  }
  return nodes;
}

RoomNotificationScene _scene({
  RoomTalk? talk,
  List<MeshNode> present = const [_me, _andres, _beto],
  AudioRoute route = AudioRoute.speaker,
  bool host = false,
  Duration? onAirFor,
  int? retryIn,
  int? silentFor,
  RoomIslandEvent? event,
  RoomNotificationSos? sos,
  String? bluetoothName,
  RoomIslandShare? share,
}) {
  final nodes = _nodes(present);
  return roomNotificationScene(
    roomName: 'Ruta 40',
    note: const RoomNote(semitone: 7),
    talk:
        talk ??
        RoomTalk.from(
          status: null,
          mode: TalkMode.pushToTalk,
          talking: false,
          nodes: nodes,
        ),
    nodes: nodes,
    route: route,
    host: host,
    onAirFor: onAirFor,
    retryIn: retryIn,
    silentFor: silentFor,
    event: event,
    sos: sos,
    bluetoothName: bluetoothName,
    share: share,
  );
}

List<(RoomNotificationAction, RoomNotificationIcon, String)> _buttons(
  RoomNotificationScene scene,
) => [
  for (final button in scene.buttons)
    (button.action, button.icon, button.label),
];

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.es));
  const c = FrColors.dark;

  group('roomNotificationScene', () {
    test(
      'en línea: la frecu, su nota, «En línea · n/6» y los tres botones',
      () {
        final scene = _scene();
        expect(scene.title, 'Ruta 40');
        expect(scene.note, 'Sol4');
        expect(scene.subtitle, 'En línea · 3/6');
        expect(scene.accent, c.signal);
        expect(scene.tapInvites, isFalse);
        expect(_buttons(scene), [
          (RoomNotificationAction.mic, RoomNotificationIcon.mic, 'Hablar'),
          (
            RoomNotificationAction.route,
            RoomNotificationIcon.speaker,
            'Salida de audio: Altavoz',
          ),
          (
            RoomNotificationAction.leave,
            RoomNotificationIcon.exit,
            'Salir de la frecu',
          ),
        ]);
        expect(scene.art.note, 'Sol4');
        expect(scene.art.nodes.nonNulls, hasLength(3));
      },
    );

    test('alguien habla: su nombre y el color de su canal, encendido en la '
        'malla', () {
      const speaking = MeshNode(id: 'b', name: 'Beto', slot: 1, speaking: true);
      final scene = _scene(present: const [_me, _andres, speaking]);
      expect(scene.subtitle, 'Beto · hablando');
      expect(scene.accent, c.p2);
      expect(scene.art.nodes[1], RoomArtNode(c.p2, RoomArtNodeState.hot));
    });

    test('al aire en PTT: tiempo al aire y «Cortar»', () {
      final scene = _scene(
        talk: RoomTalk.from(
          status: null,
          mode: TalkMode.pushToTalk,
          talking: true,
          nodes: _nodes(const [_me, _andres]),
        ),
        present: const [_me, _andres],
        onAirFor: const Duration(seconds: 4),
      );
      expect(scene.subtitle, 'Al aire · 00:04');
      expect(_buttons(scene).first, (
        RoomNotificationAction.mic,
        RoomNotificationIcon.stop,
        'Cortar',
      ));
    });

    test('micrófono abierto: silenciarse y volver a activarlo', () {
      final nodes = _nodes(const [_me, _andres]);
      final open = _scene(
        talk: RoomTalk.from(
          status: null,
          mode: TalkMode.openMic,
          talking: true,
          nodes: nodes,
        ),
        present: const [_me, _andres],
      );
      expect(open.subtitle, 'Micrófono abierto · 2/6');
      expect(_buttons(open).first, (
        RoomNotificationAction.mic,
        RoomNotificationIcon.mic,
        'Silenciarme',
      ));

      final muted = _scene(
        talk: RoomTalk.from(
          status: null,
          mode: TalkMode.openMic,
          talking: false,
          nodes: nodes,
        ),
        present: const [_me, _andres],
      );
      expect(muted.subtitle, 'Silenciado · 2/6');
      expect(muted.accent, c.tx3);
      expect(_buttons(muted).first, (
        RoomNotificationAction.mic,
        RoomNotificationIcon.micOff,
        'Activar micrófono',
      ));
    });

    test('reconectando: ámbar, cuenta atrás y solo salir', () {
      final scene = _scene(
        talk: const RoomTalk(
          link: TalkLink.reconnecting,
          mode: TalkMode.pushToTalk,
          talking: false,
          count: 3,
        ),
        retryIn: 4,
      );
      expect(scene.subtitle, 'Reconectando · 4 s');
      expect(scene.accent, c.warn);
      expect(_buttons(scene).map((b) => b.$1), [RoomNotificationAction.leave]);
    });

    group('el anfitrión no responde', () {
      const silence = HostSilence(
        hostId: 'a',
        hostName: 'Andrés',
        successor: 'Beto',
      );
      const talk = RoomTalk(
        link: TalkLink.ready,
        mode: TalkMode.pushToTalk,
        talking: false,
        count: 3,
        silence: silence,
      );

      test('AC1: el micrófono, la salida de audio y salir siguen', () {
        expect(_buttons(_scene(talk: talk)), [
          (RoomNotificationAction.mic, RoomNotificationIcon.mic, 'Hablar'),
          (
            RoomNotificationAction.route,
            RoomNotificationIcon.speaker,
            'Salida de audio: Altavoz',
          ),
          (
            RoomNotificationAction.leave,
            RoomNotificationIcon.exit,
            'Salir de la frecu',
          ),
        ]);
      });

      test('AC2: dice quién no responde y desde hace cuánto, en ámbar', () {
        final scene = _scene(talk: talk, silentFor: 3, retryIn: 4);
        expect(scene.subtitle, 'Andrés no responde · 3 s');
        expect(scene.accent, c.warn);
        expect(_scene(talk: talk).subtitle, 'Andrés no responde');
      });
    });

    test('AC3: reconectando sin espera del anfitrión: «Reconectando» y solo '
        'salir', () {
      final scene = _scene(
        talk: const RoomTalk(
          link: TalkLink.reconnecting,
          mode: TalkMode.pushToTalk,
          talking: false,
          count: 3,
        ),
        silentFor: 3,
      );
      expect(scene.subtitle, 'Reconectando…');
      expect(_buttons(scene).map((b) => b.$1), [RoomNotificationAction.leave]);
    });

    test('un SOS manda: quién pide ayuda, hacia dónde y cómo atenderlo', () {
      final scene = _scene(
        sos: const RoomNotificationSos(
          id: 'a',
          name: 'Andrés',
          where: '120 m hacia el noreste',
        ),
      );
      expect(scene.title, 'Andrés necesita ayuda');
      expect(scene.subtitle, 'SOS · 120 m hacia el noreste');
      expect(scene.accent, c.alert);
      expect(_buttons(scene).map((b) => b.$1), [
        RoomNotificationAction.sosGo,
        RoomNotificationAction.sosAck,
        RoomNotificationAction.leave,
      ]);
      expect(scene.art.nodes[3]?.state, RoomArtNodeState.alert);

      // Sin ubicaciones compartidas dice la frecu.
      expect(
        _scene(
          sos: const RoomNotificationSos(id: 'a', name: 'Andrés'),
        ).subtitle,
        'SOS · Ruta 40',
      );
    });

    test('el anfitrión solo: tocar la tarjeta invita y salir la cierra', () {
      const me = MeshNode(
        id: 'me',
        name: 'Ana',
        slot: 0,
        isMe: true,
        isHost: true,
      );
      final scene = _scene(present: const [me], host: true);
      expect(scene.subtitle, 'Al aire · esperando a tu grupo');
      expect(scene.tapInvites, isTrue);
      expect(_buttons(scene).last.$3, 'Cerrar la frecu');
    });

    test('un evento pasajero se dice como en la isla, con su color', () {
      final scene = _scene(
        event: RoomIslandEvent.message(
          name: 'Beto',
          color: c.p2,
          text: 'Parada en la próxima',
        ),
      );
      expect(scene.subtitle, 'Beto · Parada en la próxima');
      expect(scene.accent, c.p2);
    });

    test('la salida de audio dice cuál suena, con el nombre del Bluetooth', () {
      final scene = _scene(
        route: AudioRoute.bluetooth,
        bluetoothName: 'Sena 50S',
      );
      expect(_buttons(scene)[1], (
        RoomNotificationAction.route,
        RoomNotificationIcon.headset,
        'Salida de audio: Sena 50S',
      ));
    });
  });

  group('AC16: audio compartido', () {
    const mine = RoomIslandShare.mine(time: '01:12');
    final theirs = RoomIslandShare.theirs(name: 'Beto', color: c.p2);
    const stop = (
      RoomNotificationAction.stopShare,
      RoomNotificationIcon.stop,
      'Detener',
    );

    test('AC16: si este teléfono comparte, el subtítulo dice lo de la isla y '
        '«Detener» va antes de salir', () {
      final scene = _scene(share: mine);
      expect(scene.subtitle, 'Compartes audio · 01:12');
      expect(scene.accent, c.signal);
      expect(_buttons(scene), [
        (RoomNotificationAction.mic, RoomNotificationIcon.mic, 'Hablar'),
        (
          RoomNotificationAction.route,
          RoomNotificationIcon.speaker,
          'Salida de audio: Altavoz',
        ),
        stop,
        (
          RoomNotificationAction.leave,
          RoomNotificationIcon.exit,
          'Salir de la frecu',
        ),
      ]);
    });

    test('AC16: si comparte otra persona, «Beto comparte audio» en su color '
        'y sin «Detener»', () {
      final scene = _scene(share: theirs);
      expect(scene.subtitle, 'Beto comparte audio');
      expect(scene.accent, c.p2);
      expect(
        _buttons(scene).map((b) => b.$1),
        isNot(contains(RoomNotificationAction.stopShare)),
      );
    });

    test('AC16: al aire, quien habla y la reconexión siguen mandando en el '
        'subtítulo, y «Detener» sigue', () {
      final onAir = _scene(
        talk: RoomTalk.from(
          status: null,
          mode: TalkMode.pushToTalk,
          talking: true,
          nodes: _nodes(const [_me, _andres]),
        ),
        present: const [_me, _andres],
        onAirFor: const Duration(seconds: 4),
        share: mine,
      );
      expect(onAir.subtitle, 'Al aire · 00:04');
      expect(_buttons(onAir), contains(stop));

      const speaking = MeshNode(id: 'b', name: 'Beto', slot: 1, speaking: true);
      final receiving = _scene(
        present: const [_me, _andres, speaking],
        share: theirs,
      );
      expect(receiving.subtitle, 'Beto · hablando');

      final reconnecting = _scene(
        talk: const RoomTalk(
          link: TalkLink.reconnecting,
          mode: TalkMode.pushToTalk,
          talking: false,
          count: 3,
        ),
        retryIn: 4,
        share: mine,
      );
      expect(reconnecting.subtitle, 'Reconectando · 4 s');
      expect(_buttons(reconnecting).map((b) => b.$1), [
        RoomNotificationAction.stopShare,
        RoomNotificationAction.leave,
      ]);
    });

    test('AC16: con un SOS, «Detener» va al final', () {
      final scene = _scene(
        sos: const RoomNotificationSos(id: 'a', name: 'Andrés'),
        share: mine,
      );
      expect(_buttons(scene).map((b) => b.$1), [
        RoomNotificationAction.sosGo,
        RoomNotificationAction.sosAck,
        RoomNotificationAction.leave,
        RoomNotificationAction.stopShare,
      ]);
    });

    test('AC16: sin audio compartido la tarjeta no cambia', () {
      expect(
        _buttons(_scene()).map((b) => b.$1),
        isNot(contains(RoomNotificationAction.stopShare)),
      );
    });

    test('AC17: en inglés el subtítulo y «Detener» salen en inglés', () async {
      await LocaleSettings.setLocale(AppLocale.en);
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.es));
      final scene = _scene(share: mine);
      expect(scene.subtitle, 'Sharing audio · 01:12');
      expect(
        _buttons(scene),
        contains((
          RoomNotificationAction.stopShare,
          RoomNotificationIcon.stop,
          'Stop',
        )),
      );
    });
  });

  group('carátula en la tarjeta', () {
    final calls = <(String, Map<String, Object?>)>[];
    late ForegroundServiceDataSource service;

    RoomNotificationContent card(String subtitle, Uint8List? art) =>
        RoomNotificationContent(
          title: 'Ruta 40',
          subtitle: subtitle,
          accent: 0xFFC4E05C,
          art: art,
          buttons: const [],
        );
    Map<String, Object?> last(String method) =>
        calls.lastWhere((call) => call.$1 == method).$2;

    setUp(() {
      calls.clear();
      service = ForegroundServiceDataSource(
        invoke: (method, args) async {
          if (args is Map) {
            calls.add((method, Map<String, Object?>.from(args)));
          } else {
            calls.add((method, const {}));
          }
          return null;
        },
      );
    });

    test(
      'AC1: la misma carátula no se reenvía; Android la reutiliza',
      () async {
        final art = Uint8List.fromList([1, 2, 3]);
        await service.startService(
          roomName: 'Ruta 40',
          status: ForegroundStatus.connected,
        );
        await service.show(card('En línea · 2/6', art));
        expect(last('update')['art'], [1, 2, 3]);
        expect(last('update')['keepArt'], isNot(true));

        await service.show(card('Compartes audio · 00:01', art));
        expect(last('update').containsKey('art'), isFalse);
        expect(last('update')['keepArt'], isTrue);
        expect(last('update')['subtitle'], 'Compartes audio · 00:01');
      },
    );

    test(
      'AC1: si la carátula cambia o deja de haber, viaja la nueva',
      () async {
        final first = Uint8List.fromList([1, 2, 3]);
        final second = Uint8List.fromList([4, 5, 6]);
        await service.startService(
          roomName: 'Ruta 40',
          status: ForegroundStatus.connected,
        );
        await service.show(card('En línea · 2/6', first));
        await service.show(card('Beto · hablando', second));
        expect(last('update')['art'], [4, 5, 6]);
        expect(last('update')['keepArt'], isNot(true));

        await service.show(card('En línea · 2/6', null));
        expect(last('update').containsKey('art'), isTrue);
        expect(last('update')['art'], isNull);
        expect(last('update')['keepArt'], isNot(true));

        await service.show(card('En línea · 2/6', first));
        expect(last('update')['art'], [1, 2, 3]);
      },
    );

    test('AC2: al arrancar, también tras parar y volver, la carátula va '
        'completa', () async {
      final art = Uint8List.fromList([1, 2, 3]);
      await service.startService(
        roomName: 'Ruta 40',
        status: ForegroundStatus.connected,
      );
      await service.show(card('En línea · 2/6', art));
      await service.stopService();

      await service.startService(
        roomName: 'Ruta 40',
        status: ForegroundStatus.connected,
      );
      expect(last('start'), isNotEmpty);
      await service.show(card('En línea · 2/6', art));
      expect(last('update')['art'], [1, 2, 3]);
      expect(last('update')['keepArt'], isNot(true));
    });
  });

  testWidgets('la carátula es un PNG del tamaño pedido', (tester) async {
    final png = await tester.runAsync(
      () => paintRoomNotificationArt(
        RoomNotificationArt(
          nodes: [
            RoomArtNode(c.signal, RoomArtNodeState.hot),
            RoomArtNode(c.p2, RoomArtNodeState.muted),
            null,
            RoomArtNode(c.p1, RoomArtNodeState.weak),
            null,
            null,
          ],
          glow: c.signal,
          background: c.bg1,
          note: 'Sol4',
        ),
        size: 64,
      ),
    );
    expect(png, isNotNull);
    // Firma PNG y ancho de 64 px en la cabecera IHDR.
    expect(png!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    expect(png.sublist(16, 20), [0, 0, 0, 64]);
  });
}

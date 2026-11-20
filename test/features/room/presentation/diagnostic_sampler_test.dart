// AC4: CUANDO hay una frecu activa ENTONCES la muestra es una línea clave=valor con los campos de la frecu y de cada enlace, y el tipo de red.
// AC2 (viento): CUANDO el supresor da `stats` ENTONCES la muestra lleva `wind` y `windAttDb`.
// AC3 (rasgos): CUANDO `stats` trae rasgos ENTONCES la muestra los lleva junto al viento.
// AC5: CUANDO cambia RoomStatus ENTONCES el evento lleva su nombre corto, sin el motivo de cierre.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/presentation/providers/diagnostic_sampler_provider.dart';

void main() {
  test('AC4: el tipo de red sale de los nombres de las interfaces', () {
    expect(networkKindOf(['lo0', 'en0']), 'wifi');
    expect(networkKindOf(['wlan0', 'rmnet_data0']), 'cel+wifi');
    expect(networkKindOf(['pdp_ip0']), 'cel');
    expect(networkKindOf(['swlan0']), 'ap');
    expect(networkKindOf(['lo', 'tun0']), 'none');
  });

  test('AC4: la muestra es una línea con un tramo por enlace', () {
    final line = formatSampleLine(
      {'st': 'connected', 'n': 3, 'micDb': -32.04},
      {
        'a1b2c3d4-0000': {'pc': 'connected', 'lc': 'relay/udp', 'rtt': 85.0},
        'ff': {'pc': 'connecting'},
      },
    );
    expect(
      line,
      'sample st=connected n=3 micDb=-32.0 | a1b2 pc=connected '
      'lc=relay/udp rtt=85.0 | ff pc=connecting',
    );
    expect(line, isNot(contains('\n')));
  });

  test('AC5: el estado lleva su nombre corto', () {
    expect(roomStatusName(const RoomStatus.connected()), 'connected');
    expect(
      roomStatusName(const RoomStatus.reconnecting(attempt: 3)),
      'reconnecting#3',
    );
    expect(roomStatusName(const RoomStatus.closed(reason: 'Ana')), 'closed');
  });

  test('AC2: la muestra lleva el viento del supresor', () {
    final line = formatSampleLine({
      'micDb': -12.0,
      'wind': 25,
      'windAttDb': 20.0,
    }, const {});

    expect(line, 'sample micDb=-12.0 wind=25 windAttDb=20.0');
  });

  test('AC3: la muestra lleva los rasgos junto al viento', () {
    final line = formatSampleLine({
      'wind': 0,
      'lowMed': 40,
      'lowP90': 80,
      'pitchMed': 10,
      'pitchP90': 70,
      'voiced': 25,
      'inDbMed': -60,
      'inDbMax': -18.3,
      'hfMed': 5,
      'hfP90': 60,
      'zcrMed': 2,
      'zcrP90': 30,
    }, const {});

    expect(
      line,
      'sample wind=0 lowMed=40 lowP90=80 pitchMed=10 pitchP90=70 voiced=25 '
      'inDbMed=-60 inDbMax=-18.3 hfMed=5 hfP90=60 zcrMed=2 zcrP90=30',
    );
  });
}

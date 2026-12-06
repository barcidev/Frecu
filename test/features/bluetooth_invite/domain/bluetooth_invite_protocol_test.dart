// Invitar por Bluetooth (corte 8 de la épica de hardware V1): los datos
// públicos de la frecu van y vuelven sin perder nada; lo que no se entiende
// se ignora; y el anfitrión limita los códigos equivocados.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/bluetooth_invite/domain/entities/bluetooth_invite_protocol.dart';
import 'package:frecu/features/lobby/domain/entities/nearby_room.dart';
import 'package:frecu/features/lobby/domain/usecases/merge_nearby_rooms.dart';
import 'package:frecu/features/room/domain/entities/room_note.dart';

void main() {
  group('BluetoothInviteProtocol', () {
    test('la frecu va y vuelve con su id, nombre y nota, sin dirección', () {
      final bytes = BluetoothInviteProtocol.encodeInfo(
        roomId: 'room-1',
        name: 'Ruta 40',
        note: const RoomNote(semitone: 9),
      );

      final room = BluetoothInviteProtocol.decodeInfo(bytes, bluetoothId: 'b1');

      expect(
        room,
        const NearbyRoom(
          roomId: 'room-1',
          name: 'Ruta 40',
          hostAddress: '',
          port: 0,
          note: RoomNote(semitone: 9),
          bluetoothId: 'b1',
        ),
      );
      expect(room!.viaBluetooth, isTrue);
      // Lo público no lleva el código ni la red.
      expect(utf8.decode(bytes), isNot(contains('4827')));
    });

    test('otra versión, JSON roto o sin id no se listan', () {
      List<int> json(Object value) => utf8.encode(jsonEncode(value));

      for (final bytes in [
        json({'v': 2, 'r': 'room-1', 'name': 'x'}),
        json({'v': 1, 'name': 'x'}),
        json([1, 2]),
        utf8.encode('{no es json'),
        [0xff, 0xfe],
      ]) {
        expect(
          BluetoothInviteProtocol.decodeInfo(bytes, bluetoothId: 'b1'),
          isNull,
        );
      }
    });

    test('AC1: encodeInfo y decodeNonce conservan el nonce efímero y cifran '
        'la invitación sin exponer el PIN ni la clave Wi-Fi', () {
      final nonce = BluetoothInviteProtocol.generateNonce();
      expect(nonce, matches(RegExp(r'^[0-9a-f]{32}$')));

      final infoBytes = BluetoothInviteProtocol.encodeInfo(
        roomId: 'room-1',
        name: 'Ruta 40',
        note: const RoomNote(semitone: 9),
        nonce: nonce,
      );
      expect(BluetoothInviteProtocol.decodeNonce(infoBytes), nonce);
      expect(
        BluetoothInviteProtocol.decodeInfo(
          infoBytes,
          bluetoothId: 'b1',
        )?.roomId,
        'room-1',
      );

      final keys = BluetoothInviteProtocol.deriveKeys(
        accessCode: '4827',
        nonce: nonce,
      );
      expect(keys.unlockProof.length, 32);
      expect(
        utf8.decode(keys.unlockProof, allowMalformed: true),
        isNot(contains('4827')),
      );

      const uri =
          'frecu://join?h=192.168.49.1&p=47800&r=room-1&c=4827'
          '&ws=DIRECT-frecu&wk=clave-secreta-wifi';
      final encrypted1 = BluetoothInviteProtocol.encryptInvite(
        plaintext: utf8.encode(uri),
        keys: keys,
      );
      final encrypted2 = BluetoothInviteProtocol.encryptInvite(
        plaintext: utf8.encode(uri),
        keys: keys,
      );

      expect(encrypted1, isNot(equals(encrypted2)));
      final asText = utf8.decode(encrypted1, allowMalformed: true);
      expect(asText, isNot(contains('4827')));
      expect(asText, isNot(contains('clave-secreta-wifi')));
      expect(asText, isNot(contains('wk=')));

      final decrypted = BluetoothInviteProtocol.decryptInvite(
        encrypted1,
        keys: keys,
      );
      expect(decrypted, isNotNull);
      expect(utf8.decode(decrypted!), uri);
    });

    test('AC2: alterar el ciphertext, el tag, el nonce o el PIN rechaza la '
        'carga cifrada', () {
      final nonce = BluetoothInviteProtocol.generateNonce();
      final keys = BluetoothInviteProtocol.deriveKeys(
        accessCode: '4827',
        nonce: nonce,
      );
      final encrypted = BluetoothInviteProtocol.encryptInvite(
        plaintext: utf8.encode('frecu://join?c=4827&wk=secreto'),
        keys: keys,
      );

      // Manipular un byte del texto cifrado.
      final tamperedCipher = List<int>.of(encrypted);
      tamperedCipher[20] ^= 0x01;
      expect(
        BluetoothInviteProtocol.decryptInvite(tamperedCipher, keys: keys),
        isNull,
      );

      // Manipular un byte del tag HMAC.
      final tamperedTag = List<int>.of(encrypted);
      tamperedTag[tamperedTag.length - 1] ^= 0x80;
      expect(
        BluetoothInviteProtocol.decryptInvite(tamperedTag, keys: keys),
        isNull,
      );

      // PIN distinto.
      final wrongKeys = BluetoothInviteProtocol.deriveKeys(
        accessCode: '0000',
        nonce: nonce,
      );
      expect(
        BluetoothInviteProtocol.decryptInvite(encrypted, keys: wrongKeys),
        isNull,
      );
      expect(
        BluetoothInviteProtocol.constantTimeEquals(
          keys.unlockProof,
          wrongKeys.unlockProof,
        ),
        isFalse,
      );
    });
  });

  group('BluetoothUnlockGate', () {
    test('el código correcto abre; tras 5 equivocados en 30 s rechaza todo '
        '30 s, también el correcto', () {
      var now = DateTime(2026, 11, 10, 12);
      final gate = BluetoothUnlockGate(now: () => now);

      expect(gate.check('4827', accessCode: '4827'), isTrue);
      for (var i = 0; i < BluetoothUnlockGate.maxFailures; i++) {
        expect(gate.check('000$i', accessCode: '4827'), isFalse);
        now = now.add(const Duration(seconds: 1));
      }
      expect(gate.check('4827', accessCode: '4827'), isFalse);

      now = now.add(BluetoothUnlockGate.lockout);
      expect(gate.check('4827', accessCode: '4827'), isTrue);
    });

    test('los fallos viejos dejan de contar y reset los olvida', () {
      var now = DateTime(2026, 11, 10, 12);
      final gate = BluetoothUnlockGate(now: () => now);

      for (var i = 0; i < BluetoothUnlockGate.maxFailures - 1; i++) {
        gate.check('0000', accessCode: '4827');
      }
      now = now.add(BluetoothUnlockGate.window);
      gate.check('0000', accessCode: '4827');
      expect(gate.check('4827', accessCode: '4827'), isTrue);

      for (var i = 0; i < BluetoothUnlockGate.maxFailures; i++) {
        gate.check('0000', accessCode: '4827');
      }
      gate.reset();
      expect(gate.check('4827', accessCode: '4827'), isTrue);
    });

    test('AC3: 5 fallos de centralA bloquean solo a centralA y no a '
        'centralB', () {
      final now = DateTime(2026, 11, 10, 12);
      final gate = BluetoothUnlockGate(now: () => now);
      final expected = BluetoothInviteProtocol.unlockProof(
        accessCode: '4827',
        nonce: '0123456789abcdef0123456789abcdef',
      );
      final wrong = BluetoothInviteProtocol.unlockProof(
        accessCode: '0000',
        nonce: '0123456789abcdef0123456789abcdef',
      );

      for (var i = 0; i < BluetoothUnlockGate.maxFailures; i++) {
        expect(
          gate.checkProof(wrong, expected: expected, centralId: 'centralA'),
          isFalse,
        );
      }
      expect(
        gate.checkProof(expected, expected: expected, centralId: 'centralA'),
        isFalse,
      );
      expect(
        gate.checkProof(expected, expected: expected, centralId: 'centralB'),
        isTrue,
      );
    });

    test('acota el registro a 64 centrales sin olvidar a las bloqueadas: '
        'inundar con ids nuevos no desaloja un bloqueo', () {
      var now = DateTime(2026, 11, 10, 12);
      // Sin el tope de toda la frecu, para mirar solo el registro.
      final gate = BluetoothUnlockGate(now: () => now, roomFailureLimit: 1000);
      for (var i = 0; i < BluetoothUnlockGate.maxFailures; i++) {
        gate.check('0000', accessCode: '4827', centralId: 'atacante');
      }
      for (var i = 0; i < BluetoothUnlockGate.maxTrackedCentrals * 3; i++) {
        gate.check('0000', accessCode: '4827', centralId: 'c-$i');
      }
      expect(gate.trackedCount, BluetoothUnlockGate.maxTrackedCentrals);
      expect(
        gate.check('4827', accessCode: '4827', centralId: 'atacante'),
        isFalse,
      );
      // Con el registro lleno de centrales con fallos recientes, una nueva
      // espera.
      expect(
        gate.check('4827', accessCode: '4827', centralId: 'nueva'),
        isFalse,
      );

      now = now.add(BluetoothUnlockGate.window);
      expect(
        gate.check('4827', accessCode: '4827', centralId: 'nueva'),
        isTrue,
      );
    });

    test('15 fallos de centrales distintas en 60 s pausan a todas 30 s', () {
      var now = DateTime(2026, 11, 10, 12);
      final gate = BluetoothUnlockGate(now: () => now);
      for (var i = 0; i < BluetoothUnlockGate.maxRoomFailures; i++) {
        expect(
          gate.check('0000', accessCode: '4827', centralId: 'c-$i'),
          isFalse,
        );
        now = now.add(const Duration(seconds: 2));
      }
      expect(
        gate.check('4827', accessCode: '4827', centralId: 'otra'),
        isFalse,
      );
      now = now.add(BluetoothUnlockGate.roomPause);
      expect(gate.check('4827', accessCode: '4827', centralId: 'otra'), isTrue);
    });

    test('14 fallos en 60 s no pausan la frecu', () {
      var now = DateTime(2026, 11, 10, 12);
      final gate = BluetoothUnlockGate(now: () => now);
      for (var i = 0; i < BluetoothUnlockGate.maxRoomFailures - 1; i++) {
        gate.check('0000', accessCode: '4827', centralId: 'c-$i');
        now = now.add(const Duration(seconds: 1));
      }
      expect(gate.check('4827', accessCode: '4827', centralId: 'otra'), isTrue);
    });
  });

  test('mergeNearbyRooms: una frecu en la red y por Bluetooth va una vez, '
      'la de la red', () {
    const local = NearbyRoom(
      roomId: 'a',
      name: 'A',
      hostAddress: '192.168.43.1',
      port: 47800,
    );
    const sameByBluetooth = NearbyRoom(
      roomId: 'a',
      name: 'A',
      hostAddress: '',
      port: 0,
      bluetoothId: 'b1',
    );
    const onlyBluetooth = NearbyRoom(
      roomId: 'b',
      name: 'B',
      hostAddress: '',
      port: 0,
      bluetoothId: 'b2',
    );

    expect(mergeNearbyRooms([local], const []), [local]);
    expect(mergeNearbyRooms([local], [sameByBluetooth, onlyBluetooth]), [
      local,
      onlyBluetooth,
    ]);
  });
}

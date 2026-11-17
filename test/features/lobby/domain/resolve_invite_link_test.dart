// AC1: CUANDO `ResolveInviteLink` recibe el enlace largo `https://<host>/j/<id>#c=<código>&n=<semitono>&name=<nombre>` ENTONCES devuelve `frecu://join?r=<id>&c=<código>&n=<semitono>&name=<nombre>&x=<id>`, sin consultar el punto de encuentro. Una nota inválida o un nombre vacío se omiten.
// AC2: CUANDO recibe el enlace corto `https://<host>/<alias>#<código>` (también con `#c=<código>`, con `#<código>&…` o con el alias en minúsculas) ENTONCES `InviteAliasDataSource` pide `GET /a/<ALIAS>` al punto de encuentro, sin el código en la ruta ni en la consulta. El caso de uso devuelve la invitación con el id que da el Worker (`r` y `x`), su nombre y su nota, y el código del fragmento.
// AC3: CUANDO el punto de encuentro responde `404` o algo que no es una frecu (JSON inválido o sin `room` de 32 hex) ENTONCES falla con `Failure.hostUnreachable()`. CUANDO no hay conexión, responde otro estado, no responde en el tiempo de espera (5 s) o la app no tiene punto de encuentro ENTONCES falla con `Failure.network()`.
// AC4: CUANDO al enlace https le falta el código, su id o su alias no son válidos, o su ruta no es `/j/<id>` ni `/<alias>` ENTONCES falla con `Failure.invalidAccessCode()` sin consultar la red.
// AC5: CUANDO recibe `frecu://join?…` ENTONCES lo devuelve tal cual, sin consultar la red.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/lobby/domain/repositories/invite_alias_lookup.dart';
import 'package:frecu/features/lobby/domain/usecases/parse_invite_from_qr.dart';
import 'package:frecu/features/lobby/domain/usecases/resolve_invite_link.dart';
import 'package:frecu/features/room/domain/entities/room_invite.dart';
import 'package:frecu/features/room/domain/entities/room_note.dart';

const _id = '0123456789abcdef0123456789abcdef';

/// Punto de encuentro falso: guarda cada alias y código que le piden y
/// responde con la frecu [_id] «Ruta» en Mi₅ o con [failure].
class _Lookup implements InviteAliasLookup {
  Failure? failure;
  final List<(String, String)> calls = [];

  @override
  bool get isAvailable => true;

  @override
  Future<Result<RoomInvite>> resolve({
    required String alias,
    required String accessCode,
  }) async {
    calls.add((alias, accessCode));
    if (failure case final failure?) return Result.failure(failure);
    return Result.success(
      RoomInvite(
        host: '',
        port: 0,
        roomId: _id,
        accessCode: accessCode,
        note: RoomNote.tryFromSemitone(16),
        name: 'Ruta',
        internetId: _id,
      ),
    );
  }
}

void main() {
  late _Lookup lookup;
  late ResolveInviteLink resolve;

  setUp(() {
    lookup = _Lookup();
    resolve = ResolveInviteLink(lookup);
  });

  Future<Result<String>> open(String link) => resolve(Uri.parse(link));

  test(
    'AC1: the long link becomes an internet invite without asking',
    () async {
      final result = await open(
        'https://join.frecu.app/j/$_id#c=4827&n=16&name=Ruta+del+domingo',
      );

      final invite = const ParseInviteFromQr()
          .parse(result.dataOrNull!)
          .dataOrNull;
      expect(invite, isNotNull);
      expect(invite!.internetId, _id);
      expect(invite.roomId, _id);
      expect(invite.host, isEmpty);
      expect(invite.accessCode, '4827');
      expect(invite.note?.semitone, 16);
      expect(invite.name, 'Ruta del domingo');
      expect(lookup.calls, isEmpty);
    },
  );

  test('AC1: an invalid note or a blank name are left out', () async {
    final result = await open(
      'https://join.frecu.app/j/${_id.toUpperCase()}/#c=4827&n=99&name=%20',
    );

    expect(result.dataOrNull, 'frecu://join?r=$_id&c=4827&x=$_id');
    expect(lookup.calls, isEmpty);
  });

  test('AC2: the short link asks for the alias, never with the code', () async {
    for (final link in [
      'https://join.frecu.app/7KQ2X9#4827',
      'https://join.frecu.app/7kq2x9#4827',
      'https://join.frecu.app/7KQ2X9#c=4827',
      'https://join.frecu.app/7KQ2X9/#4827&relay=1',
    ]) {
      lookup.calls.clear();

      final result = await open(link);

      expect(lookup.calls, [('7KQ2X9', '4827')], reason: link);
      expect(
        result.dataOrNull,
        'frecu://join?r=$_id&c=4827&n=16&name=Ruta&x=$_id',
        reason: link,
      );
    }
  });

  test('AC3: the alias failures come through as they are', () async {
    lookup.failure = const Failure.hostUnreachable();
    expect(
      (await open('https://join.frecu.app/7KQ2X9#4827')).failureOrNull,
      const Failure.hostUnreachable(),
    );

    lookup.failure = const Failure.network();
    expect(
      (await open('https://join.frecu.app/7KQ2X9#4827')).failureOrNull,
      const Failure.network(),
    );
  });

  test(
    'AC4: a link without a code or a valid id or alias is invalid',
    () async {
      for (final link in [
        'https://join.frecu.app/j/$_id',
        'https://join.frecu.app/j/$_id#n=4&name=Ruta',
        'https://join.frecu.app/j/$_id#c=%20',
        'https://join.frecu.app/j/nope#c=4827',
        'https://join.frecu.app/7KQ2X9',
        'https://join.frecu.app/7KQ2X9#',
        'https://join.frecu.app/7KQ2X9#name=Ruta',
        'https://join.frecu.app/7KQ2X0#4827',
        'https://join.frecu.app/7KQ2X#4827',
        'https://join.frecu.app/#4827',
        'https://join.frecu.app/a/7KQ2X9#4827',
        'https://join.frecu.app/rooms/$_id/guest#c=4827',
        'mailto:someone@example.com',
      ]) {
        final result = await open(link);

        expect(
          result.failureOrNull,
          const Failure.invalidAccessCode(),
          reason: link,
        );
      }
      expect(lookup.calls, isEmpty);
    },
  );

  test('AC5: a frecu://join link passes as it is', () async {
    const link = 'frecu://join?x=$_id&c=4827&name=Ruta';

    final result = await open(link);

    expect(result.dataOrNull, link);
    expect(lookup.calls, isEmpty);
  });
}

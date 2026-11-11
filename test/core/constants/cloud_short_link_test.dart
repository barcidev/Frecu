// AC5: CUANDO la app comparte o muestra el enlace de una frecu por internet que ya tiene alias ENTONCES usa `https://join.frecu.app/<alias>#<código>`. El texto compartido es «Únete a mi frecu «<nombre>» en Frecu: join.frecu.app/<alias>#<código>» (y su versión en inglés), y bajo «Compartir enlace» se lee `join.frecu.app/<alias>`. Para eso, el relé del anfitrión guarda el alias que manda el Worker en el estado de la frecu y le publica `room_info` con el nombre y la nota al conectar y al reconectar. Sin alias todavía, la app usa el enlace largo de hoy y no muestra enlace.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/constants/cloud_config.dart';

void main() {
  test('AC5: the short link is the alias with the code in the fragment', () {
    const config = CloudConfig('https://join.frecu.app/');

    final link = config.shortInviteLink('7KQ2X9', '4827');

    expect(link.toString(), 'https://join.frecu.app/7KQ2X9#4827');
    expect(link.query, isEmpty);
    expect(CloudConfig.visibleLink(link), 'join.frecu.app/7KQ2X9#4827');
    expect(
      CloudConfig.visibleLink(link.removeFragment()),
      'join.frecu.app/7KQ2X9',
    );
  });

  test('AC5: the short link keeps the base path of a local Worker', () {
    const config = CloudConfig('http://127.0.0.1:8787');

    expect(
      config.shortInviteLink('7KQ2X9', '4827').toString(),
      'http://127.0.0.1:8787/7KQ2X9#4827',
    );
  });

  test('AC5: an alias is six characters of the alphabet without 0, O, 1, I '
      'or L', () {
    expect(CloudConfig.isAlias('7KQ2X9'), isTrue);
    expect(CloudConfig.isAlias('ZZZZZZ'), isTrue);
    expect(CloudConfig.isAlias('7kq2x9'), isFalse);
    expect(CloudConfig.isAlias('7KQ2X'), isFalse);
    expect(CloudConfig.isAlias('7KQ2X9A'), isFalse);
    for (final bad in ['0', 'O', '1', 'I', 'L']) {
      expect(CloudConfig.isAlias('7KQ2X$bad'), isFalse, reason: bad);
    }
  });
}

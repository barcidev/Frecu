// AC6: CUANDO se pide `CloudConfig.aliasInfo('7KQ2X9')` ENTONCES da `<base>/a/7KQ2X9`. `CloudConfig.isOwnLink(uri)` es verdadero solo para `http(s)` del mismo host que el punto de encuentro, sin importar mayúsculas, y falso para otro host, otro esquema o sin punto de encuentro.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/constants/cloud_config.dart';

void main() {
  const config = CloudConfig('https://join.frecu.app/');

  test('AC6: the alias info endpoint is /a/<alias>', () {
    expect(
      config.aliasInfo('7KQ2X9').toString(),
      'https://join.frecu.app/a/7KQ2X9',
    );
    expect(
      const CloudConfig('http://127.0.0.1:8787').aliasInfo('7KQ2X9').toString(),
      'http://127.0.0.1:8787/a/7KQ2X9',
    );
  });

  test('AC6: http(s) links of the meeting point host are its own', () {
    expect(
      config.isOwnLink(Uri.parse('https://join.frecu.app/7KQ2X9#4827')),
      isTrue,
    );
    expect(
      config.isOwnLink(Uri.parse('https://JOIN.Frecu.APP/j/ab#c=1234')),
      isTrue,
    );
    expect(
      config.isOwnLink(Uri.parse('http://join.frecu.app/7KQ2X9#4827')),
      isTrue,
    );
  });

  test('AC6: other hosts, other schemes and no meeting point are not', () {
    expect(
      config.isOwnLink(Uri.parse('https://other.example/7KQ2X9#4827')),
      isFalse,
    );
    expect(config.isOwnLink(Uri.parse('https://frecu.app/unirse')), isFalse);
    expect(config.isOwnLink(Uri.parse('frecu://join?x=ab&c=1234')), isFalse);
    expect(config.isOwnLink(Uri.parse('ftp://join.frecu.app/7KQ2X9')), isFalse);
    expect(
      CloudConfig.disabled.isOwnLink(
        Uri.parse('https://join.frecu.app/7KQ2X9#4827'),
      ),
      isFalse,
    );
  });
}

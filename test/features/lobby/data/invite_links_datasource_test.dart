// AC4: CUANDO llega un enlace https de otro host, o la app no tiene punto de encuentro ENTONCES no abre nada y no consulta la red. `frecu://join?…` sigue abriendo su tarjeta como hoy, y con una frecu activa todo enlace se ignora como hoy, también si la frecu empezó mientras se resolvía el alias.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/features/lobby/data/datasources/invite_links_datasource.dart';

const _cloud = CloudConfig('https://join.frecu.app');

const _id = '0123456789abcdef0123456789abcdef';

const _invite = 'frecu://join?h=192.168.49.1&p=47800&r=room-1&c=4827';
const _inviteUpper = 'FRECU://JOIN?r=room-1&c=4827';
const _long = 'https://join.frecu.app/j/$_id#c=4827&n=9&name=Caravana';
const _shortUpperHost = 'https://JOIN.frecu.app/7KQ2X9#4827';
const _shortHttp = 'http://join.frecu.app/7kq2x9#c=4827';
const _otherHost = 'https://otro.app/7KQ2X9#4827';
const _landing = 'https://frecu.app/join?h=1';
const _otherFrecu = 'frecu://otra?r=room-1';
const _mail = 'mailto:ana@join.frecu.app';

const _incoming = [
  _invite,
  _inviteUpper,
  _long,
  _shortUpperHost,
  _shortHttp,
  _otherHost,
  _landing,
  _otherFrecu,
  _mail,
];

/// Los enlaces de [_incoming] que deja pasar la fuente con [source].
Future<List<Uri>> _passing(InviteLinksDataSource source) =>
    source.watch().toList();

List<Uri> _uris(List<String> links) => [
  for (final link in links) Uri.parse(link),
];

Stream<Uri> _links() => Stream.fromIterable(_uris(_incoming));

void main() {
  test('AC4: con punto de encuentro deja pasar frecu://join y los enlaces '
      'http(s) de su host, sin importar mayúsculas', () async {
    final passing = await _passing(
      InviteLinksDataSource(links: _links(), config: _cloud),
    );

    expect(
      passing,
      _uris([_invite, _inviteUpper, _long, _shortUpperHost, _shortHttp]),
    );
  });

  test('AC4: un enlace https de otro host, de la landing u otro esquema no '
      'pasa', () async {
    final passing = await _passing(
      InviteLinksDataSource(links: _links(), config: _cloud),
    );

    expect(passing, isNot(contains(Uri.parse(_otherHost))));
    expect(passing, isNot(contains(Uri.parse(_landing))));
    expect(passing, isNot(contains(Uri.parse(_otherFrecu))));
    expect(passing, isNot(contains(Uri.parse(_mail))));
  });

  test('AC4: sin punto de encuentro solo pasa frecu://join', () async {
    final passing = await _passing(
      InviteLinksDataSource(links: _links(), config: CloudConfig.disabled),
    );

    expect(passing, _uris([_invite, _inviteUpper]));
  });

  test('AC4: por defecto toma el punto de encuentro de la compilación, que '
      'en las pruebas no hay', () async {
    final source = InviteLinksDataSource(links: _links());

    expect(source.config.baseUrl, CloudConfig.fromEnvironment.baseUrl);
    expect(await _passing(source), _uris([_invite, _inviteUpper]));
  });
}

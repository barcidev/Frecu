import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/repositories/internet_room_watch.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';

const _host = Participant(id: 'peer_1', displayName: 'Ana', isHost: true);
const _guest = Participant(id: 'peer_2', displayName: 'Luis', remote: true);

void main() {
  late List<String> issues;
  late DateTime now;
  late InternetRoomWatch watch;

  setUp(() {
    issues = [];
    now = DateTime(2026, 12, 15, 20);
    watch = InternetRoomWatch(onIssue: issues.add, clock: () => now);
  });

  void after(int seconds) => now = now.add(Duration(seconds: seconds));

  test('anfitrión con un invitado abierto que nunca apareció: avisa', () {
    watch
      ..begin(host: true)
      ..internet()
      ..welcomed()
      ..participants(const [_host], 'peer_1')
      ..guestArrived();
    after(40);
    watch.end('left');
    const expected =
        'Internet room without the other side: '
        'role=host guests=1 secs=40 end=left';
    expect(issues, [expected]);
  });

  test('invitado que solo se vio a sí mismo: avisa al cerrarse la frecu', () {
    watch
      ..begin(host: false)
      ..internet()
      ..welcomed()
      ..participants(const [_guest], 'peer_2');
    after(5);
    watch.end('closed host_left');
    expect(issues.single, contains('role=guest'));
    expect(issues.single, contains('end=closed host_left'));
  });

  test('si se vieron alguna vez, no avisa', () {
    watch
      ..begin(host: true)
      ..internet()
      ..welcomed()
      ..participants(const [_host], 'peer_1')
      ..guestArrived()
      ..participants(const [_host, _guest], 'peer_1')
      ..participants(const [_host], 'peer_1');
    after(60);
    watch.end('left');
    expect(issues, isEmpty);
  });

  test('anfitrión sin invitados o recién abierto: no avisa', () {
    watch
      ..begin(host: true)
      ..internet()
      ..welcomed();
    after(120);
    watch
      ..end('left')
      ..begin(host: true)
      ..internet()
      ..welcomed()
      ..guestArrived();
    after(InternetRoomWatch.hostGraceSeconds - 1);
    watch.end('left');
    expect(issues, isEmpty);
  });

  test('frecu local o sin welcome: no avisa', () {
    watch
      ..begin(host: false)
      ..welcomed()
      ..end('left')
      ..begin(host: false)
      ..internet()
      ..end('dropped');
    expect(issues, isEmpty);
  });

  test('avisa una sola vez por sesión y sin nombres', () {
    watch
      ..begin(host: false)
      ..internet()
      ..welcomed()
      ..participants(const [_guest], 'peer_2')
      ..end('closed host_left')
      ..end('left');
    expect(issues, hasLength(1));
    expect(issues.single, isNot(contains('Luis')));
  });
}

// AC1: CUANDO la app no está a la vista (pantalla apagada o en segundo plano: `paused` o `hidden`) ENTONCES el invitado sigue reconectando sin rendirse.
// AC2: CUANDO la app vuelve a la vista (`resumed`, o `inactive` con la cortina abierta) o aún no se conoce su estado ENTONCES la reconexión se rinde como siempre.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';

void main() {
  test(
    'AC1: con la pantalla apagada o en segundo plano sigue reconectando',
    () {
      expect(reconnectsInBackground(AppLifecycleState.paused), isTrue);
      expect(reconnectsInBackground(AppLifecycleState.hidden), isTrue);
    },
  );

  test('AC2: a la vista, o sin estado conocido, se rinde como siempre', () {
    expect(reconnectsInBackground(AppLifecycleState.resumed), isFalse);
    expect(reconnectsInBackground(AppLifecycleState.inactive), isFalse);
    expect(reconnectsInBackground(AppLifecycleState.detached), isFalse);
    expect(reconnectsInBackground(null), isFalse);
  });
}

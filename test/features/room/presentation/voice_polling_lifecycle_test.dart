// AC2: CUANDO la app pasa a segundo plano (`paused` o `hidden`) ENTONCES los niveles se leen como mucho cada 500 ms y la calidad de enlace deja de medirse; CUANDO vuelve a `resumed` ENTONCES ambos vuelven al ritmo de AC1 de inmediato.
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:mocktail/mocktail.dart';

class _MockVoiceRepository extends Mock implements VoiceRepository {}

void main() {
  group('El ciclo de vida de la frecu y el sondeo de la voz', () {
    late _MockVoiceRepository voice;

    setUp(() {
      voice = _MockVoiceRepository();
      when(() => voice.setInBackground(any())).thenReturn(null);
    });

    void go(WidgetTester tester, List<AppLifecycleState> states) {
      for (final state in states) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
    }

    testWidgets('AC2: al pasar a hidden o paused la voz pasa a segundo plano '
        'y al volver a resumed vuelve a primer plano', (tester) async {
      ProviderContainer.test(
          overrides: [voiceRepositoryProvider.overrideWithValue(voice)],
        )
        ..read(roomNotifierProvider)
        ..read(voiceRepositoryProvider);
      go(tester, [AppLifecycleState.resumed]);
      clearInteractions(voice);

      go(tester, [AppLifecycleState.inactive]);
      verify(() => voice.setInBackground(false)).called(1);

      go(tester, [AppLifecycleState.hidden, AppLifecycleState.paused]);
      verify(() => voice.setInBackground(true)).called(2);

      go(tester, [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      verifyInOrder([
        () => voice.setInBackground(true),
        () => voice.setInBackground(false),
        () => voice.setInBackground(false),
      ]);
    });

    testWidgets('AC2: sin la voz creada no la crea al cambiar de plano', (
      tester,
    ) async {
      var created = 0;
      final container = ProviderContainer.test(
        overrides: [
          voiceRepositoryProvider.overrideWith((ref) {
            created++;
            return voice;
          }),
        ],
      )..read(roomNotifierProvider);
      go(tester, [
        AppLifecycleState.resumed,
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]);

      expect(created, 0);
      expect(container.read(voiceRepositoryProvider.exists), isFalse);
      go(tester, [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
    });
  });
}

// Volumen del audio compartido en quien lo oye (épica compartir el audio,
// corte C4): CUANDO se mueve el volumen o se silencia ENTONCES cambia solo
// ese audio; CUANDO alguien habla ENTONCES baja al 25 % y vuelve al
// terminar; al empezar entra en 1 s desde 0.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/share_audio/domain/usecases/shared_audio_volume.dart';

void main() {
  group('sharedAudioVolume', () {
    test('AC11: sigue el volumen elegido y silenciado es 0', () {
      expect(sharedAudioVolume(0.6, muted: false, someoneSpeaking: false), 0.6);
      expect(sharedAudioVolume(1, muted: false, someoneSpeaking: false), 1);
      expect(sharedAudioVolume(0.6, muted: true, someoneSpeaking: false), 0);
      expect(sharedAudioVolume(0.6, muted: true, someoneSpeaking: true), 0);
    });

    test('AC11: el volumen queda entre 0 y 1', () {
      expect(sharedAudioVolume(1.4, muted: false, someoneSpeaking: false), 1);
      expect(sharedAudioVolume(-0.2, muted: false, someoneSpeaking: false), 0);
    });

    test('AC12: mientras alguien habla baja al 25 % de su volumen', () {
      expect(sharedAudioDuck, 0.25);
      expect(
        sharedAudioVolume(0.8, muted: false, someoneSpeaking: true),
        closeTo(0.2, 1e-9),
      );
      expect(sharedAudioVolume(1, muted: false, someoneSpeaking: true), 0.25);
    });
  });

  group('fadeIn', () {
    test('AC12: entra en 1 s, de 0 a 1, lineal', () {
      expect(sharedAudioFadeIn, const Duration(seconds: 1));
      expect(fadeIn(Duration.zero), 0);
      expect(fadeIn(const Duration(milliseconds: 250)), closeTo(0.25, 1e-9));
      expect(fadeIn(const Duration(milliseconds: 500)), closeTo(0.5, 1e-9));
      expect(fadeIn(const Duration(seconds: 1)), 1);
      expect(fadeIn(const Duration(seconds: 3)), 1);
    });

    test('AC12: antes de empezar es 0 y sin duración entra entero', () {
      expect(fadeIn(const Duration(milliseconds: -10)), 0);
      expect(fadeIn(Duration.zero, over: Duration.zero), 1);
      expect(
        fadeIn(
          const Duration(milliseconds: 50),
          over: const Duration(milliseconds: 200),
        ),
        closeTo(0.25, 1e-9),
      );
    });
  });
}

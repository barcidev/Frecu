// AC17: CUANDO la app está en inglés ENTONCES los textos de la cabecera, la hoja, las franjas, la isla, el aviso y la malla salen en inglés. Ninguno está escrito directo en un widget.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Los textos del audio compartido en el idioma activo, por clave.
Map<String, String> shareAudioTexts() {
  final s = t.shareAudio;
  return {
    'button': s.button,
    'stop': s.stop,
    'failed': s.failed,
    'started': s.started(name: 'Ana'),
    'sheet.kicker': s.sheet.kicker,
    'sheet.title': s.sheet.title,
    'sheet.message': s.sheet.message,
    'sheet.shared': s.sheet.shared,
    'sheet.blocked': s.sheet.blocked,
    'sheet.notShared': s.sheet.notShared,
    'sheet.start': s.sheet.start,
    'sheet.permission': s.sheet.permission,
    'sheet.busyTitle': s.sheet.busyTitle(name: 'Ana'),
    'sheet.busyMessage': s.sheet.busyMessage,
    'strip.mine': s.strip.mine,
    'strip.mineOne': s.strip.mineOne(time: '01:12'),
    'strip.mineMany': s.strip.mineMany(time: '01:12', count: '4'),
    'strip.ducked': s.strip.ducked,
    'strip.theirs': s.strip.theirs(name: 'Ana'),
    'strip.volume': s.strip.volume(name: 'Ana'),
    'strip.mute': s.strip.mute,
    'strip.unmute': s.strip.unmute,
    'island.mine': s.island.mine(time: '01:12'),
    'island.theirs': s.island.theirs(name: 'Ana'),
    'mesh.mine': s.mesh.mine,
    'mesh.theirs': s.mesh.theirs,
  };
}

const spanish = {
  'button': 'Compartir audio',
  'stop': 'Detener',
  'failed': 'No se pudo compartir el audio',
  'started': 'Ana empezó a compartir audio',
  'sheet.kicker': 'Para toda la frecu',
  'sheet.title': 'Compartir audio',
  'sheet.message':
      'Tu grupo oye lo que suena en tu teléfono, como el navegador o un '
      'video. Tu voz sigue igual, con el botón.',
  'sheet.shared': 'Navegador, videos, juegos y la mayoría de apps',
  'sheet.blocked':
      'Apps que lo bloquean, como Spotify o Netflix: llegan en silencio',
  'sheet.notShared': 'Llamadas, notificaciones y las voces de la frecu',
  'sheet.start': 'Compartir audio',
  'sheet.permission': 'Android te pedirá permiso cada vez',
  'sheet.busyTitle': 'Ana ya está compartiendo audio.',
  'sheet.busyMessage': 'Cuando termine podrás compartir el tuyo.',
  'strip.mine': 'Compartes el audio',
  'strip.mineOne': '01:12 · 1 persona',
  'strip.mineMany': '01:12 · 4 personas',
  'strip.ducked': 'Baja mientras alguien habla',
  'strip.theirs': 'Audio de Ana',
  'strip.volume': 'Volumen del audio de Ana',
  'strip.mute': 'Silenciar',
  'strip.unmute': 'Activar',
  'island.mine': 'Compartes audio · 01:12',
  'island.theirs': 'Ana comparte audio',
  'mesh.mine': 'Tú · compartes audio',
  'mesh.theirs': 'Comparte audio',
};

const english = {
  'button': 'Share audio',
  'stop': 'Stop',
  'failed': "Couldn't share the audio",
  'started': 'Ana started sharing audio',
  'sheet.kicker': 'For the whole frecu',
  'sheet.title': 'Share audio',
  'sheet.message':
      'Your group hears what plays on your phone, like the browser or a '
      'video. Your voice stays the same, with the button.',
  'sheet.shared': 'Browser, videos, games and most apps',
  'sheet.blocked': 'Apps that block it, like Spotify or Netflix, arrive silent',
  'sheet.notShared': 'Calls, notifications and the voices of the frecu',
  'sheet.start': 'Share audio',
  'sheet.permission': 'Android will ask for permission every time',
  'sheet.busyTitle': 'Ana is already sharing audio.',
  'sheet.busyMessage': "When they're done, you can share yours.",
  'strip.mine': "You're sharing audio",
  'strip.mineOne': '01:12 · 1 person',
  'strip.mineMany': '01:12 · 4 people',
  'strip.ducked': 'Lowered while someone talks',
  'strip.theirs': "Ana's audio",
  'strip.volume': "Volume of Ana's audio",
  'strip.mute': 'Mute',
  'strip.unmute': 'Unmute',
  'island.mine': 'Sharing audio · 01:12',
  'island.theirs': 'Ana is sharing audio',
  'mesh.mine': 'You · sharing audio',
  'mesh.theirs': 'Sharing audio',
};

void main() {
  // El inglés se carga aparte (diferido): una vez, antes de usarlo.
  setUpAll(() => LocaleSettings.setLocale(AppLocale.en));
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.es));

  test('AC17: en español, los textos del audio compartido del prototipo', () {
    LocaleSettings.setLocaleSync(AppLocale.es);
    expect(shareAudioTexts(), spanish);
  });

  test('AC17: en inglés, todos los textos del audio compartido salen en '
      'inglés', () {
    LocaleSettings.setLocaleSync(AppLocale.en);
    final texts = shareAudioTexts();
    expect(texts, english);
    for (final MapEntry(:key, :value) in texts.entries) {
      expect(value, isNot(spanish[key]), reason: key);
    }
  });

  test('AC17: ningún texto dice que es solo de Android', () {
    for (final locale in [AppLocale.es, AppLocale.en]) {
      LocaleSettings.setLocaleSync(locale);
      for (final MapEntry(:key, :value) in shareAudioTexts().entries) {
        expect(
          value.toLowerCase(),
          isNot(
            anyOf(contains('solo en android'), contains('only on android')),
          ),
          reason: '$key (${locale.languageCode})',
        );
      }
    }
  });
}

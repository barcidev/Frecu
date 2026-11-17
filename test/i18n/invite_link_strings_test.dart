// AC3: CUANDO el enlace https no se puede abrir ENTONCES el inicio no abre la tarjeta y avisa con un toast: «Esa frecu ya no está al aire.» si el punto de encuentro dice que el alias no es de una frecu al aire; «No se pudo abrir el enlace. Revisa que tengas internet.» sin conexión, con otro estado o sin respuesta a tiempo; y «Al enlace le falta el código de la frecu.» si le falta el código o su id o su alias no son válidos. En inglés: «That frecu is no longer on the air.», «Couldn't open the link. Check that you have internet.» y «The link is missing the frecu's code.».
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Los avisos del enlace https en el idioma activo, por clave.
Map<String, String> inviteLinkTexts() {
  final s = t.lobby.join.link;
  return {
    'offAir': s.offAir,
    'unreachable': s.unreachable,
    'missingCode': s.missingCode,
  };
}

const spanish = {
  'offAir': 'Esa frecu ya no está al aire.',
  'unreachable': 'No se pudo abrir el enlace. Revisa que tengas internet.',
  'missingCode': 'Al enlace le falta el código de la frecu.',
};

const english = {
  'offAir': 'That frecu is no longer on the air.',
  'unreachable': "Couldn't open the link. Check that you have internet.",
  'missingCode': "The link is missing the frecu's code.",
};

void main() {
  // El inglés se carga aparte (diferido): una vez, antes de usarlo.
  setUpAll(() => LocaleSettings.setLocale(AppLocale.en));
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.es));

  test('AC3: en español, los avisos del enlace que no se puede abrir', () {
    LocaleSettings.setLocaleSync(AppLocale.es);
    expect(inviteLinkTexts(), spanish);
  });

  test('AC3: en inglés, los avisos del enlace salen en inglés', () {
    LocaleSettings.setLocaleSync(AppLocale.en);
    expect(inviteLinkTexts(), english);
  });
}

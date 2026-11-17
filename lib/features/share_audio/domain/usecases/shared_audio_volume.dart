/// Parte del volumen que queda en el audio compartido mientras alguien habla
/// (PTT o voz detectada en micrófono abierto, propia o ajena).
const double sharedAudioDuck = 0.25;

/// Volumen elegido del audio propio en quien lo comparte (su escucha
/// propia): el 100 %, como un receptor que no lo movió. Se ajusta con el
/// volumen de llamada, junto con las voces.
const double sharedAudioMonitorVolume = 1;

/// Lo que tarda el audio compartido en entrar, desde 0 hasta su volumen.
const Duration sharedAudioFadeIn = Duration(seconds: 1);

/// Volumen del audio compartido en quien lo oye: [volume] (0..1) elegido en
/// su teléfono, 0 si lo [muted] y al [sharedAudioDuck] mientras
/// [someoneSpeaking]. Solo afecta a ese audio: las voces no cambian.
double sharedAudioVolume(
  double volume, {
  required bool muted,
  required bool someoneSpeaking,
}) {
  if (muted) return 0;
  final chosen = volume.clamp(0.0, 1.0);
  return someoneSpeaking ? chosen * sharedAudioDuck : chosen;
}

/// Entrada suave: parte del volumen tras [elapsed] desde que empezó a sonar,
/// lineal de 0 a 1 en [over].
double fadeIn(Duration elapsed, {Duration over = sharedAudioFadeIn}) {
  if (over <= Duration.zero) return 1;
  final part = elapsed.inMicroseconds / over.inMicroseconds;
  return part.clamp(0.0, 1.0);
}

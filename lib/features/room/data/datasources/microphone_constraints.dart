/// Restricciones de `getUserMedia` para el micrófono de la voz.
///
/// flutter_webrtc solo pasa a WebRTC las de `mandatory` y `optional`; las
/// claves sueltas no hacen nada.
///
/// En Android ([android]) se pide la supresión de ruido por software de
/// WebRTC (nivel alto) en lugar del `NoiseSuppressor` del sistema, que con el
/// micrófono de unos audífonos de cable apenas quita el motor y el viento. El
/// eco sigue en automático (el del sistema si lo hay): en Android eco y ruido
/// se eligen por separado. En iOS VPIO une eco y ruido, y pedir el ruido por
/// software lo apagaría: ahí quedan las de siempre.
Map<String, dynamic> microphoneConstraints({required bool android}) =>
    android ? _android : _ios;

const Map<String, dynamic> _android = {
  'audio': {
    'optional': [
      {'googEchoCancellation': true},
      {'googAutoGainControl': true},
      {'googNoiseSuppression': true},
      {'noiseSuppressionMode': 'software'},
      {'googHighpassFilter': true},
    ],
  },
  'video': false,
};

const Map<String, dynamic> _ios = {
  'audio': {
    'echoCancellation': true,
    'noiseSuppression': true,
    'autoGainControl': true,
  },
  'video': false,
};

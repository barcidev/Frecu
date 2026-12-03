// Driver de `flutter drive` para `integration_test/perf_test.dart`: escribe
// el resumen por escena en `build/perf_frames.json`, también si la prueba
// falla, para ver hasta dónde llegó.

import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver(
  responseDataCallback: (data) =>
      writeResponseData(data, testOutputFilename: 'perf_frames'),
  writeResponseOnFailure: true,
);

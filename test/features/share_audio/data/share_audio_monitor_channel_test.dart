// Escucha propia de quien comparte, en el canal (cambio «Que quien comparte
// audio lo oiga como los receptores y con atenuación»): CUANDO la fuente de
// captura llama a `setMonitor`, `setMonitorVolume` o `setMonitorTone`
// ENTONCES el canal `frecu/share_audio` recibe `{enabled}`, `{volume}`
// recortado a 0..1 y las dos curvas con el contrato de `setTone`.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/share_audio/data/datasources/share_audio_capture_datasource.dart';
import 'package:frecu/features/share_audio/data/datasources/share_audio_channel.dart';
import 'package:frecu/features/share_audio/data/datasources/shared_audio_receiver_datasource.dart';
import 'package:frecu/features/share_audio/domain/entities/shared_audio_tone.dart';
import 'package:frecu/features/share_audio/domain/usecases/shared_audio_tone.dart';

/// Canal falso que guarda `[método, argumentos]`.
ShareAudioChannel recordingChannel(List<List<Object?>> calls) =>
    ShareAudioChannel(
      invoke: (method, arguments) async {
        calls.add([method, arguments]);
        return null;
      },
      events: const Stream<Object?>.empty(),
    );

void main() {
  late List<List<Object?>> calls;
  late ShareAudioCaptureDataSource capture;

  setUp(() {
    calls = [];
    capture = ShareAudioCaptureDataSource(recordingChannel(calls));
  });

  test('AC5: setMonitor envía {enabled}', () async {
    await capture.setMonitor(enabled: true);
    await capture.setMonitor(enabled: false);

    expect(calls, [
      [
        'setMonitor',
        {'enabled': true},
      ],
      [
        'setMonitor',
        {'enabled': false},
      ],
    ]);
  });

  test('AC5: setMonitorVolume envía {volume} recortado a 0..1', () async {
    await capture.setMonitorVolume(0.25);
    await capture.setMonitorVolume(1.4);
    await capture.setMonitorVolume(-0.5);

    expect(calls, [
      [
        'setMonitorVolume',
        {'volume': 0.25},
      ],
      [
        'setMonitorVolume',
        {'volume': 1.0},
      ],
      [
        'setMonitorVolume',
        {'volume': 0.0},
      ],
    ]);
  });

  test('AC5: setMonitorTone envía las dos curvas con el contrato de '
      'setTone', () async {
    final builtIn = sharedAudioTone(1, output: SharedAudioOutput.builtIn);
    final headphones = sharedAudioTone(1, output: SharedAudioOutput.headphones);
    final receiverCalls = <List<Object?>>[];
    final receiver = SharedAudioReceiverDataSource(
      recordingChannel(receiverCalls),
    );

    await capture.setMonitorTone(builtIn: builtIn, headphones: headphones);
    await receiver.setTone(builtIn: builtIn, headphones: headphones);

    expect(calls.single.first, 'setMonitorTone');
    expect(receiverCalls.single.first, 'setTone');
    expect(calls.single.last, receiverCalls.single.last);
    final arguments = calls.single.last! as Map<String, Object?>;
    final phone = arguments['builtIn']! as Map<String, Object?>;
    expect(phone['preGainDb'], -6.0);
    expect(phone['bands'], hasLength(5));
    expect(arguments['headphones'], isA<Map<String, Object?>>());
  });
}

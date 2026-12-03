// AC4: CUANDO hay una frecu activa ENTONCES la muestra lleva, por cada enlace, candidatos, RTT, salida, lo que reporta el otro lado y entrada (jitter buffer, ocultación, muestras insertadas/quitadas), y el RMS del micrófono en dBFS.
// AC2: CUANDO el registro lee la entrada de un enlace ENTONCES `rxConc%` es `(concealed − silentConcealed) / (total − silentConcealed) × 100`, `rxConcAll%` el porcentaje con silencios (el de antes) y `rxSil` el contador de muestras ocultadas silenciosas; con todo el ocultamiento silencioso (PTT suelto) `rxConc%` es 0.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:frecu/features/room/data/datasources/peer_connection_datasource.dart';

StatsReport _r(String id, String type, Map<String, dynamic> values) =>
    StatsReport(id, type, 0, values);

void main() {
  test('AC4: lee el par elegido, la salida, el otro lado y la entrada', () {
    final fields = linkDiagnosticsOf([
      _r('T1', 'transport', {'selectedCandidatePairId': 'CP1'}),
      _r('CP0', 'candidate-pair', {
        'state': 'failed',
        'localCandidateId': 'LX',
        'remoteCandidateId': 'RX',
      }),
      _r('CP1', 'candidate-pair', {
        'state': 'succeeded',
        'nominated': true,
        'localCandidateId': 'L1',
        'remoteCandidateId': 'R1',
        'currentRoundTripTime': 0.085,
      }),
      _r('L1', 'local-candidate', {
        'candidateType': 'relay',
        'protocol': 'udp',
        'relayProtocol': 'tls',
        'address': '203.0.113.9',
      }),
      _r('R1', 'remote-candidate', {
        'candidateType': 'srflx',
        'protocol': 'udp',
        'address': '198.51.100.7',
      }),
      _r('O1', 'outbound-rtp', {
        'kind': 'audio',
        'bytesSent': 12000,
        'packetsSent': 400,
        'retransmittedPacketsSent': 3,
        'nackCount': 5,
        'targetBitrate': 48000,
        'qualityLimitationReason': 'bandwidth',
      }),
      _r('RI1', 'remote-inbound-rtp', {
        'kind': 'audio',
        'fractionLost': 0.05,
        'roundTripTime': 0.09,
        'jitter': 0.012,
        'packetsLost': 7,
      }),
      _r('I1', 'inbound-rtp', {
        'kind': 'audio',
        'audioLevel': 0.25,
        'jitter': 0.02,
        'jitterBufferDelay': 30.0,
        'jitterBufferEmittedCount': 500,
        'bytesReceived': 9000,
        'packetsReceived': 300,
        'packetsLost': 4,
        'concealedSamples': 480,
        'totalSamplesReceived': 48000,
        'concealmentEvents': 2,
        'insertedSamplesForDeceleration': 120,
        'removedSamplesForAcceleration': 60,
      }),
    ]);

    expect(fields['lc'], 'relay/udp/tls');
    expect(fields['rc'], 'srflx/udp');
    expect(fields['rtt'], closeTo(85, 0.01));
    expect(fields['txB'], 12000);
    expect(fields['txP'], 400);
    expect(fields['txRtx'], 3);
    expect(fields['txNack'], 5);
    expect(fields['txTgtKbps'], 48);
    expect(fields['txQl'], 'bandwidth');
    expect(fields['rLoss%'], closeTo(5, 0.01));
    expect(fields['rRtt'], closeTo(90, 0.01));
    expect(fields['rJit'], closeTo(12, 0.01));
    expect(fields['rxLvl'], 0.25);
    expect(fields['rxJit'], closeTo(20, 0.01));
    expect(fields['rxJbMs'], closeTo(60, 0.01));
    expect(fields['rxLost'], 4);
    expect(fields['rxConc%'], closeTo(1, 0.01));
    expect(fields['rxCev'], 2);
    expect(fields['rxIns'], 120);
    expect(fields['rxRem'], 60);
    // Sin IPs de los candidatos.
    expect(fields.values.join(' '), isNot(contains('203.0')));
    expect(fields.values.join(' '), isNot(contains('198.51')));
  });

  test('AC4: sin transporte usa el par logrado y nominado', () {
    final fields = linkDiagnosticsOf([
      _r('CP1', 'candidate-pair', {
        'state': 'succeeded',
        'localCandidateId': 'L1',
        'remoteCandidateId': 'R1',
        'currentRoundTripTime': 0.004,
      }),
      _r('L1', 'local-candidate', {'candidateType': 'host', 'protocol': 'udp'}),
      _r('R1', 'remote-candidate', {
        'candidateType': 'host',
        'protocol': 'udp',
      }),
    ]);
    expect(fields['lc'], 'host/udp');
    expect(fields['rc'], 'host/udp');
    expect(fields['rtt'], closeTo(4, 0.01));
  });

  test('AC4: el RMS del micrófono va en dBFS', () {
    // Nivel constante 0,1 durante 2 s: energía = 0,1² × 2.
    expect(rmsDbfs(0.02, 2), closeTo(-20, 0.01));
    expect(rmsDbfs(0, 2), -127);
    expect(rmsDbfs(1, 0), isNull);
  });

  test('AC2: el ocultamiento no cuenta los silencios por DTX', () {
    final fields = linkDiagnosticsOf([
      _r('I1', 'inbound-rtp', {
        'kind': 'audio',
        'concealedSamples': 10480,
        'silentConcealedSamples': 10000,
        'totalSamplesReceived': 58000,
      }),
    ]);
    expect(fields['rxSil'], 10000);
    expect(fields['rxConc%'], closeTo(1, 0.01));
    expect(fields['rxConcAll%'], closeTo(10480 / 58000 * 100, 0.01));
  });

  test('AC2: con PTT suelto (todo silencio) el ocultamiento real es 0', () {
    final fields = linkDiagnosticsOf([
      _r('I1', 'inbound-rtp', {
        'kind': 'audio',
        'concealedSamples': 48000,
        'silentConcealedSamples': 48000,
        'totalSamplesReceived': 48000,
      }),
    ]);
    expect(fields['rxConc%'], 0);
    expect(fields['rxConcAll%'], closeTo(100, 0.01));
  });
}

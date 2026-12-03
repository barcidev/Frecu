part of 'peer_connection_datasource.dart';

/// Diagnóstico de los enlaces para el registro en archivo.
extension PeerConnectionDiagnostics on PeerConnectionDataSource {
  /// Lee a la vez el `getStats()` de cada conexión y devuelve el diagnóstico
  /// de cada enlace ([linkDiagnosticsOf] más su estado, el estado ICE y las
  /// tasas en kbps desde la lectura anterior) y el del micrófono propio.
  Future<LinkDiagnosticsSnapshot> readLinkDiagnostics() async {
    final entries = [..._peerConnections.entries];
    final reads = await Future.wait([
      for (final MapEntry(key: id, value: pc) in entries) _statsOf(id, pc),
    ]);
    final now = DateTime.now();
    final links = <String, Map<String, Object?>>{};
    for (final (index, (id, reports)) in reads.indexed) {
      final ice = entries[index].value.iceConnectionState?.name;
      final fields = <String, Object?>{
        'pc': _links[id]?.name,
        'ice': ice?.replaceFirst('RTCIceConnectionState', ''),
        ...linkDiagnosticsOf(reports),
      };
      _addRates(id, fields, now);
      links[id] = fields;
    }
    _diagPrevious.removeWhere((id, _) => !links.containsKey(id));
    final mic = micStatsOf([for (final (_, reports) in reads) ...reports]);
    return (
      micLevel: mic.level,
      micRmsDb: _micRms(mic.energy, mic.duration),
      links: links,
    );
  }

  /// Suma a [fields] los kbps de salida y entrada desde la lectura anterior.
  void _addRates(String id, Map<String, Object?> fields, DateTime now) {
    final tx = fields['txB'];
    final rx = fields['rxB'];
    if (tx is! num || rx is! num) return;
    final previous = _diagPrevious[id];
    _diagPrevious[id] = (tx: tx, rx: rx, at: now);
    if (previous == null) return;
    final seconds = now.difference(previous.at).inMilliseconds / 1000;
    if (seconds <= 0) return;
    fields['txKbps'] = (tx - previous.tx) * 8 / 1000 / seconds;
    fields['rxKbps'] = (rx - previous.rx) * 8 / 1000 / seconds;
  }

  /// RMS del micrófono en dBFS desde la lectura anterior.
  double? _micRms(double? energy, double? duration) {
    if (energy == null || duration == null) return null;
    final previous = _micPrevious;
    _micPrevious = (energy: energy, duration: duration);
    if (previous == null || duration <= previous.duration) return null;
    return rmsDbfs(energy - previous.energy, duration - previous.duration);
  }
}

bool _isAudio(StatsReport r) =>
    (r.values['kind'] ?? r.values['mediaType']) == 'audio';

double? _ms(Object? seconds) =>
    seconds is num ? seconds.toDouble() * 1000 : null;

/// Nivel propio (el mayor `audioLevel` de los `media-source` de audio) y su
/// `totalAudioEnergy`/`totalSamplesDuration` acumulados.
({double? level, double? energy, double? duration}) micStatsOf(
  List<StatsReport> reports,
) {
  double? level;
  double? energy;
  double? duration;
  for (final r in reports.where((r) => r.type == 'media-source')) {
    if (!_isAudio(r)) continue;
    final l = PeerConnectionDataSource._audioLevel(r);
    if (l != null) level = math.max(level ?? 0, l);
    final e = r.values['totalAudioEnergy'];
    final d = r.values['totalSamplesDuration'];
    if (e is num && d is num) (energy, duration) = (e.toDouble(), d.toDouble());
  }
  return (level: level, energy: energy, duration: duration);
}

/// RMS en dBFS de la energía de audio acumulada en [seconds] segundos
/// (`totalAudioEnergy` es la suma de nivel² por duración); nulo si no se
/// puede calcular, y -127 en silencio total.
double? rmsDbfs(double energy, double seconds) {
  if (seconds <= 0 || energy < 0) return null;
  final rms = math.sqrt(energy / seconds);
  return rms <= 0 ? -127 : math.max(-127, 20 * math.log(rms) / math.ln10);
}

/// Campos de diagnóstico de los informes de un enlace: par de candidatos
/// elegido (tipo y protocolo local/remoto, `rtt` en ms), salida de audio
/// (`tx*`), lo que reporta el otro lado (`r*`) y entrada de audio (`rx*`).
Map<String, Object?> linkDiagnosticsOf(List<StatsReport> reports) {
  final fields = _pairFields(reports);
  for (final r in reports.where(_isAudio)) {
    switch (r.type) {
      case 'outbound-rtp':
        _outbound(r.values, fields);
      case 'remote-inbound-rtp':
        _remoteInbound(r.values, fields);
      case 'inbound-rtp':
        _inbound(r.values, fields);
    }
  }
  _concealment(fields);
  return fields;
}

/// Porcentajes de ocultamiento: `rxConc%` sin los silencios por DTX (el
/// ocultamiento silencioso de `rxSil`, que con PTT suelto es todo), es decir
/// los cortes reales del audio que llegó, y `rxConcAll%` con ellos. Sin
/// `silentConcealedSamples` se toma 0.
void _concealment(Map<String, Object?> fields) {
  final concealed = fields['rxConc'];
  final total = fields['rxTot'];
  if (concealed is! num || total is! num || total <= 0) return;
  final silent = fields['rxSil'];
  final quiet = silent is num ? math.min(silent, concealed) : 0;
  fields['rxConcAll%'] = concealed / total * 100;
  final voiced = total - quiet;
  fields['rxConc%'] = voiced > 0 ? (concealed - quiet) / voiced * 100 : 0;
}

/// Tipo y protocolo de los candidatos del par elegido (sin direcciones) y
/// su RTT.
Map<String, Object?> _pairFields(List<StatsReport> reports) {
  final byId = {for (final r in reports) r.id: r};
  final pair =
      reports
          .where((r) => r.type == 'transport')
          .map((r) => byId[r.values['selectedCandidatePairId']])
          .nonNulls
          .firstOrNull ??
      reports.where(_isSucceededPair).firstOrNull;
  final values = pair?.values ?? const <String, dynamic>{};
  return {
    'lc': _candidate(byId[values['localCandidateId']]),
    'rc': _candidate(byId[values['remoteCandidateId']]),
    'rtt': _ms(values['currentRoundTripTime']),
  };
}

bool _isSucceededPair(StatsReport r) =>
    r.type == 'candidate-pair' &&
    r.values['state'] == 'succeeded' &&
    r.values['nominated'] != false;

String? _candidate(StatsReport? report) {
  if (report == null) return null;
  final v = report.values;
  return [
    v['candidateType'],
    v['protocol'],
    v['relayProtocol'],
  ].whereType<Object>().join('/');
}

void _sum(Map<String, Object?> fields, String key, Object? value) {
  if (value is! num) return;
  final current = fields[key];
  fields[key] = current is num ? current + value : value;
}

void _outbound(Map<dynamic, dynamic> v, Map<String, Object?> fields) {
  _sum(fields, 'txB', v['bytesSent']);
  _sum(fields, 'txP', v['packetsSent']);
  _sum(fields, 'txRtx', v['retransmittedPacketsSent']);
  _sum(fields, 'txNack', v['nackCount']);
  final target = v['targetBitrate'];
  if (target is num) fields['txTgtKbps'] = target / 1000;
  final limit = v['qualityLimitationReason'];
  if (limit is String && limit != 'none') fields['txQl'] = limit;
}

void _remoteInbound(Map<dynamic, dynamic> v, Map<String, Object?> fields) {
  final lost = v['fractionLost'];
  if (lost is num) fields['rLoss%'] = lost.toDouble() * 100;
  fields['rRtt'] = _ms(v['roundTripTime']);
  fields['rJit'] = _ms(v['jitter']);
  _sum(fields, 'rLost', v['packetsLost']);
}

void _inbound(Map<dynamic, dynamic> v, Map<String, Object?> fields) {
  final level = v['audioLevel'];
  if (level is num) fields['rxLvl'] = level.toDouble();
  fields['rxJit'] = _ms(v['jitter']);
  final delay = v['jitterBufferDelay'];
  final emitted = v['jitterBufferEmittedCount'];
  if (delay is num && emitted is num && emitted > 0) {
    fields['rxJbMs'] = delay / emitted * 1000;
  }
  const counters = {
    'rxB': 'bytesReceived',
    'rxP': 'packetsReceived',
    'rxLost': 'packetsLost',
    'rxConc': 'concealedSamples',
    'rxSil': 'silentConcealedSamples',
    'rxTot': 'totalSamplesReceived',
    'rxCev': 'concealmentEvents',
    'rxIns': 'insertedSamplesForDeceleration',
    'rxRem': 'removedSamplesForAcceleration',
  };
  for (final MapEntry(:key, :value) in counters.entries) {
    _sum(fields, key, v[value]);
  }
}

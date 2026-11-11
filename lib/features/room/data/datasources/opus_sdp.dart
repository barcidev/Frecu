/// Parámetros de Opus que pide cada teléfono para la voz que recibe: banda
/// completa a ~48 kbps, corrección de errores en banda y mono. Van en el
/// `a=fmtp` de Opus de su descripción local, y el otro lado codifica según
/// ellos.
const opusVoiceParams = <String, String>{
  'maxaveragebitrate': '48000',
  'maxplaybackrate': '48000',
  'useinbandfec': '1',
  'stereo': '0',
};

final _opusRtpmap = RegExp(r'^a=rtpmap:(\d+) opus/48000', caseSensitive: false);

/// Devuelve [sdp] con [opusVoiceParams] en el `a=fmtp` de cada payload de
/// Opus.
///
/// Los parámetros con la misma clave se sobrescriben en su sitio, los demás
/// se conservan en su orden y los que faltan se añaden al final. Si un Opus
/// no tiene `a=fmtp`, se añade justo tras su `a=rtpmap`. Solo toca líneas de
/// Opus, respeta el salto de línea del SDP (`\r\n` o `\n`) y aplicarla dos
/// veces da lo mismo que una. Sin Opus devuelve el mismo texto.
String tuneOpus(String sdp) {
  final eol = sdp.contains('\r\n') ? '\r\n' : '\n';
  final lines = sdp.split(eol);
  final opus = <String>{
    for (final line in lines) ?_opusRtpmap.firstMatch(line)?.group(1),
  };
  if (opus.isEmpty) return sdp;

  final withFmtp = <String>{
    for (final line in lines) ?_fmtpPayload(line, opus),
  };

  final out = <String>[];
  for (final line in lines) {
    final pt = _fmtpPayload(line, opus);
    if (pt != null) {
      out.add('a=fmtp:$pt ${_merge(line.substring('a=fmtp:$pt '.length))}');
      continue;
    }
    out.add(line);
    final rtpmapPt = _opusRtpmap.firstMatch(line)?.group(1);
    if (rtpmapPt != null && !withFmtp.contains(rtpmapPt)) {
      out.add('a=fmtp:$rtpmapPt ${_merge('')}');
    }
  }
  return out.join(eol);
}

/// Payload de Opus cuyo `a=fmtp` es [line], o nulo si no lo es.
String? _fmtpPayload(String line, Set<String> opus) {
  for (final pt in opus) {
    if (line.startsWith('a=fmtp:$pt ')) return pt;
  }
  return null;
}

/// Fusiona [opusVoiceParams] en los parámetros `clave=valor;…` de [params].
String _merge(String params) {
  final merged = <String>[];
  final seen = <String>{};
  for (final param in params.split(';')) {
    final trimmed = param.trim();
    if (trimmed.isEmpty) continue;
    final key = trimmed.split('=').first.trim();
    final value = opusVoiceParams[key.toLowerCase()];
    if (value != null) {
      seen.add(key.toLowerCase());
      merged.add('$key=$value');
    } else {
      merged.add(trimmed);
    }
  }
  for (final entry in opusVoiceParams.entries) {
    if (!seen.contains(entry.key)) merged.add('${entry.key}=${entry.value}');
  }
  return merged.join(';');
}

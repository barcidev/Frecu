/**
 * Opus a 48 kbps en el SDP del invitado web, como `tuneOpus` de
 * opus_sdp.dart.
 */

const OPUS_VOICE: Record<string, string> = {
  maxaveragebitrate: "48000",
  maxplaybackrate: "48000",
  useinbandfec: "1",
  stereo: "0",
};

const OPUS_RTPMAP = /^a=rtpmap:(\d+) opus\/48000/i;

/** [sdp] con los parámetros de voz en el `a=fmtp` de cada Opus (ver [tuneOpusWith]). */
export function tuneOpus(sdp: string): string {
  return tuneOpusWith(sdp, OPUS_VOICE);
}

/**
 * [sdp] con [params] en el `a=fmtp` de cada Opus: sobrescribe los que ya
 * están en su sitio, conserva los demás, añade los que faltan y, sin
 * `a=fmtp`, lo añade tras su `a=rtpmap`. Respeta el salto de línea, es
 * idempotente y sin Opus devuelve el mismo texto. Las claves de [params]
 * van en minúsculas.
 */
export function tuneOpusWith(sdp: string, params: Readonly<Record<string, string>>): string {
  const eol = sdp.includes("\r\n") ? "\r\n" : "\n";
  const lines = sdp.split(eol);
  const opus = new Set(lines.map((l) => OPUS_RTPMAP.exec(l)?.[1]).filter((pt): pt is string => !!pt));
  if (opus.size === 0) return sdp;
  const withFmtp = new Set(lines.map((l) => fmtpPayload(l, opus)).filter((pt): pt is string => !!pt));
  const out: string[] = [];
  for (const line of lines) {
    const pt = fmtpPayload(line, opus);
    if (pt) {
      out.push(`a=fmtp:${pt} ${mergeParams(line.slice(`a=fmtp:${pt} `.length), params)}`);
      continue;
    }
    out.push(line);
    const rtpmapPt = OPUS_RTPMAP.exec(line)?.[1];
    if (rtpmapPt && !withFmtp.has(rtpmapPt)) out.push(`a=fmtp:${rtpmapPt} ${mergeParams("", params)}`);
  }
  return out.join(eol);
}

function fmtpPayload(line: string, opus: Set<string>): string | undefined {
  for (const pt of opus) if (line.startsWith(`a=fmtp:${pt} `)) return pt;
  return undefined;
}

function mergeParams(params: string, wanted: Readonly<Record<string, string>>): string {
  const merged: string[] = [];
  const seen = new Set<string>();
  for (const param of params.split(";")) {
    const trimmed = param.trim();
    if (!trimmed) continue;
    const key = trimmed.split("=")[0].trim();
    const value = wanted[key.toLowerCase()];
    if (value === undefined) {
      merged.push(trimmed);
      continue;
    }
    seen.add(key.toLowerCase());
    merged.push(`${key}=${value}`);
  }
  for (const [key, value] of Object.entries(wanted)) if (!seen.has(key)) merged.push(`${key}=${value}`);
  return merged.join(";");
}

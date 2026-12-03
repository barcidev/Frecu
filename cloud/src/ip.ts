/** Familia de una IP; `undefined` si no se pudo interpretar. */
export type IpFamily = 4 | 6;

/** La red con que se reconoce a un miembro para `POST /turn`. */
export interface IpNetwork {
  family?: IpFamily;
  /**
   * IPv4 → `4:a.b.c.d` (la IP exacta); IPv6 → `6:` y sus 4 primeros grupos
   * expandidos en minúsculas (el /64); ilegible → el texto tal cual.
   */
  key: string;
}

/**
 * La red de [ip]: en IPv6 el prefijo /64 (las direcciones temporales de un
 * teléfono rotan dentro de él), en IPv4 la IP exacta. Una IPv4 mapeada en
 * IPv6 (`::ffff:a.b.c.d`) cuenta como IPv4.
 */
export function ipNetwork(ip: string): IpNetwork {
  const text = ip.trim();
  const v4 = parseIpv4(text);
  if (v4 !== undefined) return { family: 4, key: `4:${v4.join(".")}` };
  const v6 = parseIpv6(text);
  if (v6 === undefined) return { key: text };
  if (isMappedIpv4(v6)) {
    const [hi, lo] = [v6[6], v6[7]];
    return { family: 4, key: `4:${[hi >> 8, hi & 0xff, lo >> 8, lo & 0xff].join(".")}` };
  }
  return { family: 6, key: `6:${v6.slice(0, 4).map((g) => g.toString(16)).join(":")}` };
}

/** Los 4 octetos de una IPv4 en notación decimal con puntos. */
function parseIpv4(text: string): number[] | undefined {
  const parts = text.split(".");
  if (parts.length !== 4) return undefined;
  const octets = parts.map((p) => (/^\d{1,3}$/.test(p) ? Number(p) : NaN));
  return octets.every((o) => o >= 0 && o <= 255) ? octets : undefined;
}

/** Los 8 grupos de 16 bits de una IPv6 (admite `::`, mayúsculas, zona e IPv4 al final). */
function parseIpv6(text: string): number[] | undefined {
  const address = text.toLowerCase().split("%")[0];
  const halves = address.split("::");
  if (halves.length > 2) return undefined;
  const head = groupsOf(halves[0]);
  const tail = halves.length === 2 ? groupsOf(halves[1]) : [];
  if (head === undefined || tail === undefined) return undefined;
  const missing = 8 - head.length - tail.length;
  if (halves.length === 2 ? missing < 1 : missing !== 0) return undefined;
  return [...head, ...Array<number>(missing).fill(0), ...tail];
}

/** Los grupos de un trozo de IPv6 sin `::`; el último puede ser una IPv4. */
function groupsOf(part: string): number[] | undefined {
  if (part === "") return [];
  const pieces = part.split(":");
  const groups: number[] = [];
  for (const [i, piece] of pieces.entries()) {
    if (i === pieces.length - 1 && piece.includes(".")) {
      const v4 = parseIpv4(piece);
      if (v4 === undefined) return undefined;
      groups.push((v4[0] << 8) | v4[1], (v4[2] << 8) | v4[3]);
    } else if (/^[0-9a-f]{1,4}$/.test(piece)) {
      groups.push(parseInt(piece, 16));
    } else {
      return undefined;
    }
  }
  return groups;
}

function isMappedIpv4(groups: number[]): boolean {
  return groups.slice(0, 5).every((g) => g === 0) && groups[5] === 0xffff;
}

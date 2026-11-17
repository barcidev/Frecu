import { describe, expect, it } from "vitest";
import { ipNetwork } from "../src/ip";

describe("ipNetwork", () => {
  it("AC3: una IPv4 es su propia red (IP exacta)", () => {
    expect(ipNetwork("203.0.113.7")).toEqual({ family: 4, key: "4:203.0.113.7" });
    expect(ipNetwork("203.0.113.8").key).not.toBe(ipNetwork("203.0.113.7").key);
  });

  it("AC1: normaliza la forma de una IPv6 (`::`, mayúsculas, ceros, zona)", () => {
    const key = "6:2001:db8:0:1";
    expect(ipNetwork("2001:db8:0:1::5")).toEqual({ family: 6, key });
    expect(ipNetwork("2001:DB8:0000:0001:0:0:0:5").key).toBe(key);
    expect(ipNetwork("2001:0db8::1:0:0:0:5").key).toBe(key);
    expect(ipNetwork("2001:db8:0:1::5%en0").key).toBe(key);
    expect(ipNetwork("::1")).toEqual({ family: 6, key: "6:0:0:0:0" });
    expect(ipNetwork("2001:db8::")).toEqual({ family: 6, key: "6:2001:db8:0:0" });
  });

  it("AC2: dos IPv6 del mismo /64 dan la misma red; otro /64, otra", () => {
    const a = ipNetwork("2001:db8:aa:1:1111:2222:3333:4444").key;
    expect(ipNetwork("2001:db8:aa:1:abcd::9").key).toBe(a);
    expect(ipNetwork("2001:db8:aa:2:1111:2222:3333:4444").key).not.toBe(a);
  });

  it("AC4: una IPv4 mapeada en IPv6 cuenta como IPv4", () => {
    const v4 = ipNetwork("203.0.113.7");
    expect(ipNetwork("::ffff:203.0.113.7")).toEqual(v4);
    expect(ipNetwork("::FFFF:cb00:7107")).toEqual(v4);
    expect(ipNetwork("0:0:0:0:0:ffff:203.0.113.7")).toEqual(v4);
  });

  it("deja tal cual lo que no es una IP", () => {
    for (const bad of ["", "nada", "1.2.3", "1.2.3.256", "1::2::3", "1:2:3:4:5:6:7", "1:2:3:4:5:6:7:8:9", "12345::1"]) {
      expect(ipNetwork(bad)).toEqual({ key: bad });
    }
  });
});

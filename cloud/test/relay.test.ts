import { describe, expect, it } from "vitest";
import { parseLink } from "../guest/invite";
import { relayRequested, withRelay } from "../guest/mesh";

describe("relay=1 (pruebas de consumo)", () => {
  it("AC4: se activa con relay=1 en el fragmento o en la consulta", () => {
    expect(relayRequested("#4827&relay=1", "")).toBe(true);
    expect(relayRequested("#c=4827&relay=1", "")).toBe(true);
    expect(relayRequested("", "?relay=1")).toBe(true);
    expect(relayRequested("#4827", "?relay=1&x=2")).toBe(true);
  });

  it("AC4: sin el parámetro o con otro valor no se activa", () => {
    expect(relayRequested("", "")).toBe(false);
    expect(relayRequested("#4827", "")).toBe(false);
    expect(relayRequested("#c=4827&n=3", "?a=b")).toBe(false);
    expect(relayRequested("#relay=0", "")).toBe(false);
    expect(relayRequested("", "?relay=true")).toBe(false);
    expect(relayRequested("#relay=11", "?relay=")).toBe(false);
  });

  it("AC4: withRelay añade iceTransportPolicy relay y sin la opción deja la misma configuración", () => {
    const config = { iceServers: [{ urls: "stun:x" }] };
    expect(withRelay(config, true)).toEqual({ iceServers: config.iceServers, iceTransportPolicy: "relay" });
    expect(withRelay(config, false)).toBe(config);
    expect("iceTransportPolicy" in withRelay(config, false)).toBe(false);
  });

  it("AC6: el enlace corto se lee igual con &relay=1", () => {
    expect(parseLink("/ABC234", "#4827&relay=1")).toEqual(parseLink("/ABC234", "#4827"));
    expect(parseLink("/abc234", "#4827&relay=1")).toEqual({ alias: "ABC234", code: "4827" });
    expect(parseLink("/ABC234", "#c=4827&relay=1")).toEqual({ alias: "ABC234", code: "4827" });
    expect(parseLink("/ABC234", "#relay=1")).toEqual({ error: "missingCode" });
  });

  it("AC6: el enlace largo se lee igual con &relay=1", () => {
    const id = "a".repeat(32);
    const plain = parseLink(`/j/${id}`, "#c=4827&n=3");
    expect(plain).toMatchObject({ code: "4827" });
    expect(parseLink(`/j/${id}`, "#c=4827&n=3&relay=1")).toEqual(plain);
  });
});

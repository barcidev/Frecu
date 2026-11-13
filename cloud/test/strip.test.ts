import { describe, expect, it } from "vitest";
import {
  SharedAudioOutput,
  isIosDevice,
  needsGainNode,
  shouldSyncRange,
  volumeWorks,
  type AudioContextLike,
  type AudioElLike,
  type GainNodeLike,
  type MediaSourceLike,
  type NavigatorLike,
} from "../guest/share";

class FakeGain implements GainNodeLike {
  gain = { value: 1 };
  connectedTo: unknown[] = [];
  connect(dest: unknown): void {
    this.connectedTo.push(dest);
  }
}

class FakeSource implements MediaSourceLike {
  connectedTo: unknown[] = [];
  disconnected = 0;
  connect(dest: unknown): void {
    this.connectedTo.push(dest);
  }
  disconnect(): void {
    this.disconnected += 1;
  }
}

class FakeAudioContext implements AudioContextLike {
  state = "suspended";
  readonly destination = { kind: "destination" };
  resumeCalls = 0;
  gains: FakeGain[] = [];
  sources: FakeSource[] = [];
  resumeResult: Promise<void> = Promise.resolve();

  resume(): Promise<void> {
    this.resumeCalls += 1;
    if (this.state === "suspended" || this.state === "interrupted") {
      this.state = "running";
    }
    return this.resumeResult;
  }

  createGain(): GainNodeLike {
    const g = new FakeGain();
    this.gains.push(g);
    return g;
  }

  createMediaStreamSource(): MediaSourceLike {
    const s = new FakeSource();
    this.sources.push(s);
    return s;
  }
}

class FakeAudioEl implements AudioElLike {
  private _srcObject: unknown = null;
  muted = false;
  volume = 1;
  playCalls = 0;
  readonly events: string[] = [];
  srcSnapshotOnSet: { muted: boolean; volume: number } | null = null;
  playShouldFail = false;

  constructor(private readonly writableVolume = true) {}

  get srcObject(): unknown {
    return this._srcObject;
  }

  set srcObject(v: unknown) {
    this.srcSnapshotOnSet = { muted: this.muted, volume: this.volume };
    this.events.push(`srcObject:${v === null ? "null" : "media"}`);
    this._srcObject = v;
  }

  setVolumeDirect(v: number): void {
    if (this.writableVolume) this.volume = v;
  }

  play(): Promise<void> {
    this.playCalls += 1;
    this.events.push("play");
    return this.playShouldFail ? Promise.reject(new Error("NotAllowedError")) : Promise.resolve();
  }
}

function fixedVolumeAudioEl(): AudioElLike {
  let stored = 1;
  return {
    srcObject: null,
    muted: false,
    get volume() {
      return stored;
    },
    set volume(_v: number) {
      stored = 1;
    },
    play: () => Promise.resolve(),
  };
}

describe("AC3/AC4: detección iOS y SharedAudioOutput", () => {
  it("AC4: detecta iPhone, iPad, iPod y iPadOS en modo escritorio", () => {
    const iphone: NavigatorLike = {
      userAgent: "Mozilla/5.0 (iPhone; CPU iPhone OS 18_3 like Mac OS X) AppleWebKit/605.1.15",
      platform: "iPhone",
      maxTouchPoints: 5,
    };
    const ipadDesktop: NavigatorLike = {
      userAgent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15",
      platform: "MacIntel",
      maxTouchPoints: 5,
    };
    const macSafari: NavigatorLike = {
      userAgent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15",
      platform: "MacIntel",
      maxTouchPoints: 0,
    };
    const androidChrome: NavigatorLike = {
      userAgent: "Mozilla/5.0 (Linux; Android 15; Pixel 8) AppleWebKit/537.36 Chrome/131.0.0.0 Mobile",
      platform: "Linux armv8l",
      maxTouchPoints: 5,
    };

    expect(isIosDevice(iphone)).toBe(true);
    expect(isIosDevice(ipadDesktop)).toBe(true);
    expect(isIosDevice(macSafari)).toBe(false);
    expect(isIosDevice(androidChrome)).toBe(false);
  });

  it("AC3/AC4: fuerza GainNode en iOS aunque el.volume sea escribible en JS", () => {
    const el = new FakeAudioEl(true);
    expect(volumeWorks(el)).toBe(true);
    expect(needsGainNode(el, { userAgent: "Mozilla/5.0 (iPhone; CPU iPhone OS 18_3 like Mac OS X)" })).toBe(true);
    expect(needsGainNode(fixedVolumeAudioEl(), { userAgent: "Mozilla/5.0 (Linux; Android 15)" })).toBe(true);
    expect(needsGainNode(el, { userAgent: "Mozilla/5.0 (Linux; Android 15)" })).toBe(false);
  });

  it("AC3/AC4: en iOS con GainNode pone muted=true y volume=0 ANTES de asignar srcObject", () => {
    const el = new FakeAudioEl(true);
    const ctx = new FakeAudioContext();
    const out = new SharedAudioOutput({
      el,
      navigator: { userAgent: "Mozilla/5.0 (iPhone; CPU iPhone OS 18_3 like Mac OS X)" },
      createContext: () => ctx,
      toMediaStream: (s) => s,
    });

    out.unlock();
    // Simula que getUserMedia dejó el AudioContext suspendido/interrumpido.
    ctx.state = "interrupted";
    el.muted = false;
    el.volume = 1;

    const media = { id: "stream-1" };
    out.setLevel(0.4);
    out.attach(media);

    expect(el.srcSnapshotOnSet).toEqual({ muted: true, volume: 0 });
    expect(el.muted).toBe(true);
    expect(el.volume).toBe(0);
    expect(ctx.gains[0]?.gain.value).toBeCloseTo(0.4, 5);
    expect(ctx.sources).toHaveLength(1);
    expect(ctx.sources[0]?.connectedTo).toEqual([ctx.gains[0]]);
    expect(ctx.state).toBe("running");
    expect(ctx.resumeCalls).toBeGreaterThanOrEqual(2);
  });

  it("AC3/AC4: reanuda AudioContext en attach y setLevel cuando state !== 'running'", () => {
    const el = new FakeAudioEl(true);
    const ctx = new FakeAudioContext();
    const out = new SharedAudioOutput({
      el,
      navigator: { userAgent: "Mozilla/5.0 (iPhone; CPU iPhone OS 18_3 like Mac OS X)" },
      createContext: () => ctx,
      toMediaStream: (s) => s,
    });

    out.unlock();
    const callsAfterUnlock = ctx.resumeCalls;
    expect(ctx.state).toBe("running");

    // Mientras sigue running no llama resume innecesariamente.
    out.setLevel(0.8);
    expect(ctx.resumeCalls).toBe(callsAfterUnlock);

    // Si iOS lo interrumpe tras activar el micrófono, attach y setLevel lo reanudan.
    ctx.state = "interrupted";
    out.attach({ id: "stream-2" });
    expect(ctx.resumeCalls).toBe(callsAfterUnlock + 1);
    expect(ctx.state).toBe("running");

    ctx.state = "suspended";
    out.setLevel(0.25);
    expect(ctx.resumeCalls).toBe(callsAfterUnlock + 2);
    expect(ctx.state).toBe("running");
    expect(ctx.gains[0]?.gain.value).toBeCloseTo(0.25, 5);
  });

  it("AC4: sin GainNode aplica el.muted=true cuando level <= 0 y el.muted=false cuando level > 0", () => {
    const el = new FakeAudioEl(true);
    let createdCtx = 0;
    const out = new SharedAudioOutput({
      el,
      navigator: { userAgent: "Mozilla/5.0 (Linux; Android 15) Chrome/131.0.0.0 Mobile" },
      createContext: () => {
        createdCtx += 1;
        return new FakeAudioContext();
      },
      toMediaStream: (s) => s,
    });

    out.unlock();
    expect(createdCtx).toBe(0);
    expect(el.muted).toBe(true);
    expect(el.volume).toBe(0);

    out.attach({ id: "stream-android" });
    out.setLevel(0.6);
    expect(el.muted).toBe(false);
    expect(el.volume).toBeCloseTo(0.6, 5);

    out.setLevel(0);
    expect(el.muted).toBe(true);
    expect(el.volume).toBe(0);

    out.setLevel(0.3);
    expect(el.muted).toBe(false);
    expect(el.volume).toBeCloseTo(0.3, 5);
  });

  it("AC3/AC4: shouldSyncRange evita pisar el control mientras se arrastra aunque no tenga foco (iOS)", () => {
    const range = { id: "sa-vol" };
    const body = { id: "body" };
    // En iOS Safari el range no recibe foco al arrastrar: activeElement !== range, pero dragging === true.
    expect(shouldSyncRange(body, range, true)).toBe(false);
    expect(shouldSyncRange(range, range, false)).toBe(false);
    expect(shouldSyncRange(body, range, false)).toBe(true);
  });
});


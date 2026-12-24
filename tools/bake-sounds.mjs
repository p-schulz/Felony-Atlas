// Synthesises every sound of the game and writes godot/assets/sounds/<name>.wav:
//   node tools/bake-sounds.mjs [name ...]
// No recordings, so no licences. To use a real one instead, put <name>.ogg next to the .wav;
// the game prefers it (loops: tick "Loop" in Godot's import settings).
import { mkdirSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { SR, TAU, add, band, between, burst, drive, filter, high, level, low, make, metal, mix, noise, once, peak, reseed, rnd, shape, sway, tone, wav } from './lib/synth.mjs';

const OUT = fileURLToPath(new URL('../godot/assets/sounds/', import.meta.url));
const { sin, exp, abs, min, max, floor, round, sqrt } = Math;

// An engine: every firing kicks the exhaust (a damped low resonance) and lets out some noise.
// `cyl` firings, no two cylinders alike, repeated `turns` times in one loop.
function engine(secs, rate, { res, tau, cyl, uneven, hiss, clatter = 0, cut }) {
  const o = new Float64Array(round(secs * SR)), n = round(secs * rate), amp = Array.from({ length: cyl }, () => between(1 - uneven, 1 + uneven)), late = Array.from({ length: cyl }, () => between(-0.06, 0.06) * uneven);
  for (let i = 0; i < n; i++) {
    const c = i % cyl, a = amp[c] * between(0.93, 1.07);
    once(() => {
      const ev = make(tau * 6, t => (sin(TAU * res * t) + 0.45 * sin(TAU * res * 2.3 * t + 1)) * exp(-t / tau) * min(1, t * 900));
      const h = band(burst(tau * 6, tau * 0.7), res * 7, 0.6);
      add(ev, 0, h, hiss);
      if (clatter) add(ev, 0, metal(0.03, 1300 + 130 * c, 0.006, 5), clatter);
      for (let j = 0, i0 = round((i + late[c]) / rate * SR) + o.length; j < ev.length; j++) o[(i0 + j) % o.length] += ev[j] * a;
    });
  }
  return high(low(drive(level(o, 0.4), 1.6), cut), 35);
}

// ---------- the sounds ----------
// [rms or peak level, function]; loops are marked.
const LOOPS = {
  engine_car: () => engine(1, 80, { res: 95, tau: 0.011, cyl: 4, uneven: 0.18, hiss: 0.5, cut: 2600 }),
  engine_diesel: () => engine(1.2, 50, { res: 70, tau: 0.017, cyl: 6, uneven: 0.25, hiss: 0.7, clatter: 0.35, cut: 3000 }),
  engine_tank: () => { const e = engine(2, 40, { res: 48, tau: 0.024, cyl: 12, uneven: 0.4, hiss: 1.1, clatter: 0.25, cut: 2200 }), o = new Float64Array(e.length); for (let i = 0; i < 18; i++) add(o, (i + between(-0.1, 0.1)) / 9, once(() => mix([metal(0.09, 420, 0.02), 0.5], [burst(0.09, 0.015), 0.5])), between(0.6, 1)); return mix([e, 1], [level(o, 0.12), 0.7]); },
  rotor: () => { const o = low(noise(1.2), 900), c = new Float64Array(o.length); for (let i = 0; i < 18; i++) add(c, i / 15, once(() => mix([make(0.07, t => sin(TAU * (92 - 500 * t) * t) * exp(-t / 0.018) * min(1, t * 700)), 1], [band(burst(0.07, 0.016), 420, 0.7), 0.8])), 1 - 0.12 * (i % 3)); return mix([level(c, 0.2), 1], [level(o, 0.03), 1], [level(make(1.2, t => sin(TAU * 1450 * t) + 0.5 * sin(TAU * 2175 * t)), 0.008), 1]); },      // blades, wind, turbine
  sleigh: () => { const o = new Float64Array(1.2 * SR); for (let i = 0; i < 8; i++) for (let k = 0; k < 3; k++) { const ev = once(() => metal(0.14, between(3200, 5200), 0.035, 4)), i0 = round((i * 0.15 + between(0, 0.02)) * SR); for (let j = 0; j < ev.length; j++) o[(i0 + j) % o.length] += ev[j] * (i % 2 ? 0.45 : 1); } return o; },      // bells at a trot
  roll: () => mix([band(noise(2), 700, 0.5), 1], [low(noise(2), 180), 1.6]),                       // tyres and air at speed
  skid: () => { const s = sway(1.5, 7, 0.8, 1.2), v = [930, 1190, 1560].map(f => { let p = 0; const k = round(f * 1.5) / 1.5; return make(1.5, t => { p += TAU * k / SR; return sin(p + 1.4 * sin(TAU * 34 * t) + 0.9 * sin(TAU * 58 * t)); }); }); return shape(mix([v[0], 0.5], [v[1], 0.4], [v[2], 0.25], [band(noise(1.5), 1500, 1.2), 1.6]), s); },
  // Two-tone horn (a' and d''), each cycle twice; the reeds buzz, hence the overtones.
  siren_hilo: () => { let p = 0; return high(low(make(1.52, t => { const f = floor(t / 0.38) % 2 ? 585 : 440; p += TAU * f / SR; const e = min(1, (t % 0.38) * 90, (0.38 - t % 0.38) * 90); return e * [1, 0.8, 0.7, 0.45, 0.3, 0.2].reduce((s, a, i) => s + a * sin(p * (i + 1)), 0); }), 3200), 300); },
  siren_wail: () => { const n = round(4.4 * SR), f = i => { const t = i / n; return 640 + 780 * (t < 0.42 ? Math.sin(t / 0.42 * Math.PI / 2) : Math.cos((t - 0.42) / 0.58 * Math.PI / 2)); }; let sum = 0; for (let i = 0; i < n; i++) sum += f(i) / SR; const k = round(sum) / sum; let p = 0; return low(make(4.4, (_, i) => { p += TAU * f(i) * k / SR; return sin(p) + 0.45 * sin(2 * p) + 0.3 * sin(3 * p) + 0.12 * sin(4 * p); }), 3500); },
  rail: () => { const o = mix([low(noise(2), 140), 2.2], [band(noise(2), 480, 0.8), 0.5]), c = new Float64Array(o.length); for (const t of [0.1, 0.27, 1.1, 1.27]) add(c, t, once(() => mix([tone(0.2, 75, 0.04), 1], [metal(0.2, 500, 0.03), 0.25]))); return mix([level(o, 0.2), 1], [level(c, 0.12), 0.9]); },
  tram: () => { const v = [[210, 1], [420, 0.5], [630, 0.45], [1260, 0.18]]; return mix([make(1, t => v.reduce((s, [f, a]) => s + a * sin(TAU * f * t + 0.6 * sin(TAU * 7 * t)), 0)), 0.5], [low(noise(1), 200), 1.8], [band(noise(1), 900, 0.8), 0.4]); },   // motor hum, rumble
  fire: () => { const o = shape(low(noise(3), 420), sway(3, 9, 0.4, 1)), c = new Float64Array(o.length); for (let i = 0; i < 90; i++) add(c, rnd() * 3, once(() => band(burst(0.02, 0.003, 0.0005), between(1200, 5000), 1.5)), between(0.2, 1) ** 2); return mix([level(o, 0.2), 1], [level(c, 0.09), 1]); },
  rain: () => { const o = mix([high(noise(3), 2200), 0.5], [band(noise(3), 900, 0.5), 0.7]), c = new Float64Array(o.length); for (let i = 0; i < 260; i++) add(c, rnd() * 3, once(() => { const f = between(1500, 5200); return make(0.012, t => sin(TAU * f * (1 + t * 12) * t) * exp(-t / 0.003)); }), between(0.1, 1)); return mix([level(o, 0.17), 1], [level(c, 0.05), 1]); },
  water: () => { const a = shape(band(noise(4), 700, 0.6), sway(4, 9, 0.45, 1)), b = shape(high(noise(4), 2600), sway(4, 13, 0.15, 0.7)); return mix([a, 1], [b, 0.35], [low(noise(4), 160), 0.7]); },
  wind: () => { const a = shape(band(noise(7), 260, 1.4), sway(7, 5, 0.1, 1)), b = shape(band(noise(7), 520, 3), sway(7, 6, 0, 1)); return mix([a, 1], [b, 0.8], [low(noise(7), 110), 0.8]); },
  // Far traffic: a hum without anything to point at.
  city: () => mix([shape(low(noise(8), 130), sway(8, 4, 0.7, 1)), 2.5], [shape(band(noise(8), 340, 0.6), sway(8, 5, 0.3, 1)), 0.6]),
  birds: () => { const o = new Float64Array(9 * SR); for (let b = 0; b < 9; b++) { const f = between(2400, 5200), n = 2 + floor(rnd() * 6), len = between(0.05, 0.13), up = between(-0.3, 0.35), k = between(0.15, 1), gap = between(1.2, 1.9); let t = rnd() * 9; for (let i = 0; i < n; i++, t += len * gap) { let p = 0; const g = f * between(0.92, 1.08); add(o, t % 9, make(len, s => { p += TAU * g * (1 + up * s / len + 0.04 * sin(TAU * 60 * s)) / SR; return sin(p) * sin(Math.PI * s / len) ** 2; }), k); } } return o; },
  crickets: () => { const o = new Float64Array(3 * SR); for (const [f, per, k, off] of [[4300, 0.5, 1, 0], [4650, 0.75, 0.6, 0.2], [3950, 1, 0.45, 0.6]]) for (let t = off; t < 3 + off - 1e-6; t += per) for (let i = 0; i < 4; i++) add(o, (t + i * 0.034) % 3, make(0.026, s => sin(TAU * f * s) * sin(Math.PI * s / 0.026)), k); return o; },
  phone: () => { const o = new Float64Array(3 * SR); for (let i = 0; i < 26; i++) add(o, i / 24, once(() => mix([metal(0.5, i % 2 ? 1180 : 1420, 0.13, 6), 1])), min(1, 0.6 + i * 0.05)); return o; },
};
const SHOTS = {
  step_1: () => mix([low(burst(0.12, 0.018), 900), 1], [tone(0.12, 95, 0.02), 0.5]),
  step_2: () => mix([low(burst(0.12, 0.015), 1150), 1], [tone(0.12, 82, 0.022), 0.5], [band(burst(0.1, 0.03, 0.02), 2600, 1), 0.2]),
  step_3: () => mix([low(burst(0.12, 0.02), 760), 1], [tone(0.12, 104, 0.018), 0.45]),
  step_snow: () => { const o = new Float64Array(0.22 * SR); for (let i = 0; i < 26; i++) add(o, 0.13 * rnd() ** 0.8, band(burst(0.03, 0.006), between(900, 3200), 1.4), between(0.3, 1)); return o; },
  land: () => mix([low(burst(0.25, 0.04), 500), 1.2], [tone(0.25, 62, 0.05), 1]),
  door_open: () => { const o = new Float64Array(0.32 * SR); add(o, 0, mix([metal(0.05, 1500, 0.008), 0.5], [burst(0.05, 0.004), 0.5])); add(o, 0.07, mix([low(burst(0.2, 0.03), 700), 0.7], [tone(0.2, 140, 0.03), 0.4])); return o; },
  door_shut: () => { const o = new Float64Array(0.4 * SR); add(o, 0, mix([low(burst(0.3, 0.035), 850), 1], [tone(0.3, 88, 0.055), 1.2])); add(o, 0.012, metal(0.08, 1100, 0.012), 0.35); return o; },
  starter: () => { const o = new Float64Array(0.95 * SR); for (let i = 0; i < 7; i++) add(o, i * 0.082, mix([make(0.08, t => sin(TAU * (260 + 40 * sin(TAU * 12 * t)) * t) * sin(Math.PI * t / 0.08)), 0.35], [band(burst(0.08, 0.04, 0.01), 900, 0.8), 0.7])); add(o, 0.6, mix([low(burst(0.35, 0.12, 0.02), 420), 1.6], [make(0.35, t => sin(TAU * (105 - 60 * t) * t) * exp(-t / 0.13)), 0.8])); return o; },
  shot: () => drive(mix([high(burst(0.6, 0.012, 0.0004), 900), 1.6], [low(burst(0.6, 0.06, 0.0005), 1400), 1.8], [make(0.6, t => sin(TAU * (190 * exp(-t * 26) + 55) * t) * exp(-t / 0.05)), 1.2], [low(burst(0.6, 0.2, 0.03), 700), 0.22]), 1.8),
  smg: () => drive(mix([high(burst(0.3, 0.008, 0.0004), 1300), 1.4], [low(burst(0.3, 0.03, 0.0005), 1900), 1.4], [make(0.3, t => sin(TAU * (210 * exp(-t * 34) + 70) * t) * exp(-t / 0.028)), 0.9]), 1.6),
  rifle: () => drive(mix([high(burst(0.5, 0.01, 0.0003), 1100), 1.8], [low(burst(0.5, 0.045, 0.0005), 1700), 1.7], [make(0.5, t => sin(TAU * (170 * exp(-t * 28) + 60) * t) * exp(-t / 0.045)), 1.3], [low(burst(0.5, 0.16, 0.03), 800), 0.25]), 2.1),
  shotgun: () => { const o = new Float64Array(1.1 * SR); add(o, 0, drive(mix([high(burst(0.8, 0.02, 0.0005), 700), 1.4], [low(burst(0.8, 0.09, 0.0006), 1200), 2], [make(0.8, t => sin(TAU * (130 * exp(-t * 20) + 42) * t) * exp(-t / 0.09)), 1.6]), 2)); for (const t of [0.52, 0.66]) add(o, t, mix([metal(0.09, 1250, 0.012), 0.5], [burst(0.09, 0.008), 0.4]), 0.35); return o; },   // with the pump
  launch: () => mix([shape(band(noise(1.1), 900, 0.5), t => min(1, t * 40) * exp(-t / 0.35)), 2], [low(burst(1.1, 0.1, 0.002), 500), 1.6]),
  flame: () => shape(mix([low(noise(0.4), 900), 1.4], [band(noise(0.4), 2200, 0.7), 0.5]), t => min(1, t * 25) * min(1, (0.4 - t) * 8)),
  swing: () => shape(band(noise(0.26), 1100, 1.1), t => sin(Math.PI * t / 0.26) ** 3),
  punch: () => mix([low(burst(0.2, 0.02), 900), 1.3], [tone(0.2, 92, 0.03), 1], [band(burst(0.06, 0.008), 2100, 1), 0.3]),
  glass: () => { const o = new Float64Array(0.9 * SR); add(o, 0, high(burst(0.2, 0.012), 2500), 0.8); for (let i = 0; i < 40; i++) add(o, 0.6 * rnd() ** 2, make(0.09, (f => t => sin(TAU * f * t) * exp(-t / 0.02))(between(2600, 7800))), between(0.1, 0.5)); return o; },
  pickup: () => { const o = new Float64Array(0.35 * SR); [660, 990].forEach((f, i) => add(o, i * 0.07, tone(0.25, f, 0.07, [1, 0.3, 0.15]))); return o; },
  cannon: () => drive(mix([low(burst(2, 0.09, 0.0008), 1800), 1.6], [make(2, t => sin(TAU * (34 + 90 * exp(-t * 16)) * t) * exp(-t / 0.28)), 1.7], [low(burst(2, 0.55, 0.05), 380), 1.1]), 2),
  explosion: () => { const o = mix([low(burst(2.8, 0.16, 0.002), 1500), 1.4], [make(2.8, t => sin(TAU * (30 + 60 * exp(-t * 9)) * t) * exp(-t / 0.45)), 1.5], [low(burst(2.8, 0.8, 0.08), 300), 2]); for (let i = 0; i < 22; i++) add(o, 0.25 + 1.7 * rnd() ** 1.5, mix([metal(0.12, between(500, 1800), 0.02), 0.6], [band(burst(0.12, 0.01), 2500, 0.8), 0.6]), between(0.05, 0.3)); return drive(o, 1.7); },
  crash_1: () => mix([low(burst(0.35, 0.03), 1500), 1], [metal(0.35, 330, 0.045), 0.4], [tone(0.35, 110, 0.04), 0.7]),
  crash_2: () => { const o = mix([low(burst(0.8, 0.07), 2200), 1.2], [metal(0.8, 260, 0.1, 12), 0.45], [tone(0.8, 75, 0.08), 1]); for (let i = 0; i < 9; i++) add(o, 0.05 + 0.4 * rnd(), metal(0.12, between(700, 1900), 0.02), 0.25 * rnd()); return drive(o, 1.4); },
  crash_3: () => { const o = mix([low(burst(1.4, 0.11), 2600), 1.5], [metal(1.4, 190, 0.18, 14), 0.5], [tone(1.4, 55, 0.12), 1.4]); for (let i = 0; i < 46; i++) add(o, 0.06 + 1.0 * rnd() ** 1.6, make(0.08, (f => t => sin(TAU * f * t) * exp(-t / 0.02))(between(2800, 7600))), 0.22 * rnd()); return drive(o, 1.6); },   // with glass
  pole: () => mix([metal(1.3, 240, 0.3, 10), 0.7], [low(burst(0.3, 0.03), 1600), 1], [tone(0.4, 90, 0.05), 0.6]),
  hit_metal: () => mix([metal(0.25, 900, 0.04, 8), 0.7], [high(burst(0.1, 0.006), 1500), 0.8]),
  body: () => mix([low(burst(0.3, 0.035), 420), 1.4], [tone(0.3, 68, 0.05), 1.2]),
  horn_car: () => { const e = t => min(1, t * 60, (0.55 - t) * 40); return low(make(0.55, t => e(t) * [410, 515].reduce((s, f) => s + [1, 0.7, 0.8, 0.4, 0.35, 0.2].reduce((q, a, i) => q + a * sin(TAU * f * (i + 1) * t), 0), 0)), 3800); },
  horn_big: () => { const e = t => min(1, t * 40, (0.8 - t) * 25); return low(make(0.8, t => e(t) * [185, 233].reduce((s, f) => s + [1, 0.9, 0.8, 0.6, 0.45, 0.35, 0.2].reduce((q, a, i) => q + a * sin(TAU * f * (i + 1) * t), 0), 0)), 2600); },
  tram_bell: () => { const o = new Float64Array(1.3 * SR); for (const t of [0, 0.19]) add(o, t, mix([metal(1, 1050, 0.28, 6), 1], [metal(1, 2100, 0.1, 4), 0.3])); return o; },
  thunder: () => { const o = new Float64Array(6 * SR); for (let i = 0; i < 9; i++) add(o, 0.15 * i + 1.1 * rnd() * i / 3, low(burst(3, between(0.25, 0.8), between(0.02, 0.12)), between(110, 320)), between(0.3, 1)); return drive(level(o, 0.3), 1.5); },
  // The menus: square waves, as from a sound card with an FM chip.
  menu_move: () => make(0.05, t => Math.sign(sin(TAU * 330 * t)) * 0.5 * exp(-t / 0.018)),
  menu_ok: () => make(0.2, t => Math.sign(sin(TAU * (t < 0.05 ? 392 : t < 0.1 ? 523.25 : 784) * t)) * 0.5 * exp(-(t % 0.05 + (t > 0.1 ? t - 0.1 : 0)) / 0.06)),
  menu_back: () => make(0.16, t => Math.sign(sin(TAU * (t < 0.06 ? 523.25 : 294) * t)) * 0.5 * exp(-t / 0.06)),
  type: () => mix([tone(0.03, 620, 0.008, [1, 0.3]), 1]),
  splash: () => { const o = mix([make(1.3, t => (rnd() * 2 - 1) * min(1, t * 90) * exp(-t / 0.22)), 0.7], [low(make(1.3, t => (rnd() * 2 - 1) * exp(-t / 0.12)), 420), 2.2], [high(make(1.3, t => (rnd() * 2 - 1) * min(1, t * 8) * exp(-t / 0.4)), 3000), 0.35]); for (let i = 0; i < 26; i++) { const f = between(500, 1500); add(o, 0.12 + rnd() * 0.9, make(0.05, t => sin(TAU * f * (1 + 7 * t) * t) * exp(-t / 0.013)), 0.12); } return o; },
  oar: () => { const o = mix([band(make(0.55, t => (rnd() * 2 - 1) * min(1, t * 14) * exp(-t / 0.14)), 620, 0.7), 1], [band(make(0.55, t => t < 0.06 ? (rnd() * 2 - 1) * exp(-t / 0.012) : 0), 260, 2), 0.9]); for (let i = 0; i < 6; i++) { const f = between(600, 1300); add(o, 0.2 + rnd() * 0.3, make(0.04, t => sin(TAU * f * (1 + 7 * t) * t) * exp(-t / 0.012)), 0.1); } return o; },
  // A voice: a rough buzz, its pitch up and slowly down with a tremble, through the throat of an "aah".
  scream: () => { let p = 0; const b = make(1.25, t => { const f = (560 + 260 * min(1, t / 0.12) - 210 * max(0, t - 0.35)) * (1 + 0.022 * sin(TAU * 7.5 * t) + 0.02 * (rnd() * 2 - 1)); p += f / SR; const e = min(1, t * 30) * min(1, (1.25 - t) * 4) * (0.85 + 0.15 * sin(TAU * 38 * t)); return e * ((2 * (p % 1) - 1) + 0.25 * (rnd() * 2 - 1)); }); return drive(mix([band(b, 1000, 2.2), 1], [band(b, 1500, 3), 0.8], [band(b, 2900, 4), 0.55], [band(b, 700, 1), 0.3]), 1.6); },
  bark: () => { const o = new Float64Array(0.42 * SR); [0, 0.21].forEach((at, i) => add(o, at, band(drive(make(0.17, t => { const f = 330 * (1 + 0.5 * exp(-t / 0.02)) - 700 * t; return (sin(TAU * f * t) + 0.6 * sin(TAU * f * 2.02 * t) + 0.5 * (rnd() * 2 - 1)) * min(1, t * 160) * exp(-t / 0.045); }), 2.2), 900, 0.5), i ? 0.9 : 1)); return o; },
  flutter: () => { const o = new Float64Array(0.9 * SR); for (let i = 0; i < 26; i++) add(o, i * 0.03 + rnd() * 0.012, band(burst(0.05, 0.012), between(700, 1500), 0.7), exp(-i / 14)); return o; },
  sleigh_bells: () => { const o = new Float64Array(1.6 * SR); for (let i = 0; i < 26; i++) add(o, i < 13 ? i * 0.03 : 0.5 + (i - 13) * 0.035, metal(0.4, between(2800, 5200), 0.09, 5), between(0.4, 1)); return o; },
  shutter: () => { const o = new Float64Array(0.22 * SR); add(o, 0, metal(0.05, 2400, 0.006, 4), 0.8); add(o, 0, burst(0.03, 0.004), 0.7); add(o, 0.09, metal(0.06, 1700, 0.009, 4), 0.7); add(o, 0.09, burst(0.04, 0.007), 0.5); return o; },
  paper: () => { const o = new Float64Array(0.6 * SR); for (let i = 0; i < 60; i++) add(o, rnd() * 0.5, band(burst(0.03, 0.004), between(2000, 6000), 0.8), rnd()); return o; },
  click: () => mix([tone(0.05, 1300, 0.01), 0.7], [burst(0.05, 0.002), 0.2]),
  good: () => { const o = new Float64Array(1.2 * SR); [523.25, 659.25, 783.99, 1046.5].forEach((f, i) => add(o, i * 0.09, tone(0.9, f, i === 3 ? 0.35 : 0.16, [1, 0.35, 0.18, 0.08]))); return o; },
  bad: () => { const o = new Float64Array(1.3 * SR); [311.13, 233.08, 155.56].forEach((f, i) => add(o, i * 0.17, low(tone(0.9, f, i === 2 ? 0.4 : 0.2, [1, 0.6, 0.5, 0.3, 0.2]), 1500))); return o; },
  title: () => { const o = new Float64Array(0.9 * SR); [392, 587.33].forEach((f, i) => add(o, i * 0.11, tone(0.7, f, 0.2, [1, 0.4, 0.2]))); return o; },
};

mkdirSync(OUT, { recursive: true });
const only = process.argv.slice(2);
let total = 0;
for (const [set, loop] of [[LOOPS, true], [SHOTS, false]]) for (const [name, fn] of Object.entries(set)) {
  if (only.length && !only.includes(name)) continue;
  filter.loop = loop; reseed(name);
  let b = fn();
  // Loops by loudness (0.18, never clipped), single sounds by their peak.
  if (loop) b = level(b, 0.18);
  if (!loop || peak(b) > 0.95) { const k = 0.95 / peak(b); b = b.map(v => v * k); }
  if (!loop) { const f = round(0.006 * SR); for (let i = 0; i < f; i++) b[b.length - 1 - i] *= i / f; }
  if (b.some(v => !Number.isFinite(v))) throw new Error(name);
  const w = wav(b, loop);
  writeFileSync(OUT + name + '.wav', w); total += w.length;
  // The jump over the seam of a loop against its usual step.
  let d = 0; for (let i = 1; i < b.length; i++) d = max(d, abs(b[i] - b[i - 1]));
  console.log(name.padEnd(14), (b.length / SR).toFixed(2), 's  rms', sqrt(b.reduce((s, v) => s + v * v, 0) / b.length).toFixed(3), 'peak', peak(b).toFixed(2), loop ? `seam ${(abs(b[0] - b[b.length - 1]) / d).toFixed(2)}` : '');
}
console.log((total / 1e6).toFixed(1), 'MB');

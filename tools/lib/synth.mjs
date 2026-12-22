// Small sound synthesis kit of the bake tools: noise, tones, filters, WAV files.
export const TAU = 2 * Math.PI;
export let SR = 24000;
export const rate = hz => { SR = hz; };
const { sin, exp, abs, min, max, floor, round, sqrt } = Math;
let seed = 1;
export const reseed = name => { seed = [...name].reduce((h, c) => Math.imul(h, 31) + c.charCodeAt(0) | 0, 7); };
export const rnd = () => { seed = (seed + 0x6d2b79f5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
export const between = (a, b) => a + (b - a) * rnd();

// ---------- tools ----------
// Buffers of loops are circular: filters run twice so that the end fits the start, and events
// that run over the end go on at the beginning.
export const make = (secs, fn) => Float64Array.from({ length: round(secs * SR) }, (_, i) => fn(i / SR, i));
export const noise = secs => make(secs, () => rnd() * 2 - 1);
export const mix = (...parts) => { const n = max(...parts.map(p => p[0].length)), o = new Float64Array(n); for (const [b, k] of parts) for (let i = 0; i < b.length; i++) o[i] += b[i] * k; return o; };
export const shape = (b, fn) => b.map((v, i) => v * fn(i / SR));
export const drive = (b, k) => b.map(v => Math.tanh(v * k));
// Second-order filter: 'low', 'high' or 'band'.
export function filter(b, type, f, q = 0.707) {
  const w = TAU * min(f, SR * 0.45) / SR, a = sin(w) / (2 * q), c = Math.cos(w), a0 = 1 + a;
  const [b0, b1, b2] = type === 'low' ? [(1 - c) / 2, 1 - c, (1 - c) / 2] : type === 'high' ? [(1 + c) / 2, -1 - c, (1 + c) / 2] : [a, 0, -a];
  const o = new Float64Array(b.length);
  let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  for (const keep of filter.loop ? [false, true] : [true]) for (let i = 0; i < b.length; i++) {
    const y = (b0 * b[i] + b1 * x1 + b2 * x2 + 2 * c * y1 - (1 - a) * y2) / a0;
    x2 = x1; x1 = b[i]; y2 = y1; y1 = y;
    if (keep) o[i] = y;
  }
  return o;
}
export const low = (b, f, q) => filter(b, 'low', f, q), high = (b, f, q) => filter(b, 'high', f, q), band = (b, f, q) => filter(b, 'band', f, q);
export const level = (b, rms) => { const k = rms / sqrt(b.reduce((s, v) => s + v * v, 0) / b.length || 1); return b.map(v => v * k); };
// Adds an event at a time; in loops it wraps around.
export function add(o, at, ev, k = 1) { const i0 = round(at * SR); for (let i = 0; i < ev.length; i++) { const j = i0 + i; if (j < o.length || filter.loop) o[j % o.length] += ev[i] * k; } }
export const once = fn => { const l = filter.loop; filter.loop = false; try { return fn(); } finally { filter.loop = l; } };
export const tone = (secs, f, tau, harm = [1]) => make(secs, t => harm.reduce((s, a, i) => s + a * sin(TAU * f * (i + 1) * t), 0) * exp(-t / tau) * min(1, t * 400));
// Struck metal: partials that do not fit together.
export const metal = (secs, f, tau, n = 9) => { const p = Array.from({ length: n }, (_, i) => [f * (1 + i * between(0.55, 0.95) + i * i * 0.07), between(0.4, 1) / (1 + i * 0.4), tau / (1 + i * 0.35), rnd() * TAU]); return make(secs, t => p.reduce((s, [g, a, d, ph]) => s + a * sin(TAU * g * t + ph) * exp(-t / d), 0)); };
export const burst = (secs, tau, attack = 0.002) => shape(noise(secs), t => exp(-t / tau) * min(1, t / attack));
// Slow random wave that repeats after `secs`.
export const sway = (secs, n, lo, hi) => { const p = Array.from({ length: n }, (_, i) => [i + 1, rnd() * TAU, 1 / (i + 1)]), k = p.reduce((s, q) => s + q[2], 0); return t => lo + (hi - lo) * (0.5 + 0.5 * p.reduce((s, [m, ph, a]) => s + a * sin(TAU * m * t / secs + ph), 0) / k); };

export const peak = q => q.reduce((m, v) => max(m, abs(v)), 0);
// 16 bit mono WAV; loops carry a loop over everything.
export function wav(b, loop) {
  const n = b.length, sm = loop ? 68 : 0, o = Buffer.alloc(44 + n * 2 + sm), t = (s, at) => o.write(s, at, 'latin1');
  t('RIFF', 0); o.writeUInt32LE(36 + n * 2 + sm, 4); t('WAVEfmt ', 8); o.writeUInt32LE(16, 16); o.writeUInt16LE(1, 20); o.writeUInt16LE(1, 22);
  o.writeUInt32LE(SR, 24); o.writeUInt32LE(SR * 2, 28); o.writeUInt16LE(2, 32); o.writeUInt16LE(16, 34); t('data', 36); o.writeUInt32LE(n * 2, 40);
  b.forEach((v, i) => o.writeInt16LE(round(max(-1, min(1, v)) * 32767), 44 + i * 2));
  if (loop) { const s = 44 + n * 2; t('smpl', s); o.writeUInt32LE(60, s + 4); o.writeUInt32LE(1e9 / SR, s + 16); o.writeUInt32LE(60, s + 20); o.writeUInt32LE(1, s + 36); o.writeUInt32LE(n - 1, s + 52); }   // one forward loop over everything
  return o;
}

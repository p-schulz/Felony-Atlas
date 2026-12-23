// Makes the radio: godot/assets/radio/<station>/*.ogg (music and announcements) and
// godot/assets/dispatch/*.ogg (the police band), all synthesised.
//   node tools/bake-radio.mjs [station ... | dispatch]
// Needs ffmpeg with libvorbis, and flite for the voices (apt-get install flite).
// Any .ogg or .mp3 put into a station's folder is played as well.
import { execFileSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { SR, TAU, add, band, between, burst, drive, high, level, low, make, metal, mix, noise, peak, rate, reseed, rnd, shape, tone, wav } from './lib/synth.mjs';

const ASSETS = fileURLToPath(new URL('../godot/assets/', import.meta.url));
const TMP = mkdtempSync(join(tmpdir(), 'radio-'));
const { sin, exp, abs, min, max, floor, round, sqrt } = Math;
rate(32000);
let total = 0;
function save(file, b, q = 2) {
  const k = 0.9 / peak(b), t = join(TMP, 'out.wav');
  writeFileSync(t, wav(b.map(v => v * k), false));
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', t, '-map_metadata', '-1', '-fflags', '+bitexact', '-c:a', 'libvorbis', '-q:a', String(q), ASSETS + file]);
  const n = readFileSync(ASSETS + file).length;
  total += n;
  console.log(file.padEnd(34), (b.length / SR).toFixed(1).padStart(5), 's', (n / 1000).toFixed(0).padStart(5), 'kB');
}

// ---------- instruments ----------
const hz = n => 440 * 2 ** ((n - 69) / 12);
const cache = new Map();
const kept = (key, fn) => { if (!cache.has(key)) cache.set(key, fn()); return cache.get(key); };
const saw = (p, dp) => { p -= floor(p); let v = 2 * p - 1; if (p < dp) { const t = p / dp; v -= t + t - t * t - 1; } else if (p > 1 - dp) { const t = (p - 1) / dp; v -= t * t + t + t + 1; } return v; };   // without most of the aliasing
const env = (t, len, a, r) => min(1, t / a, max(0, (len - t) / r));
// Low pass with resonance whose cutoff moves.
function sweep(b, f, q) { let l = 0, bp = 0; return b.map((v, i) => { const g = 2 * sin(Math.PI * min(f(i / SR), SR / 7) / SR); for (let k = 0; k < 2; k++) { l += g * 0.5 * bp; bp += g * 0.5 * (v - l - bp / q); } return l; }); }
const synth = (n, len, { cut = 1200, to = cut, tau = 0.2, q = 1, detune = 0.006, a = 0.005, r = 0.05, square = 0 } = {}) => kept(['syn', n, len.toFixed(4), cut, to, tau, q, detune, a, r, square].join(), () => {
  const f = hz(n), ph = [rnd(), rnd(), rnd()];
  const o = make(len + r, t => [0, detune, -detune].reduce((s, d, i) => { const g = f * (1 + d), p = g * t + ph[i]; return s + (square ? saw(p, g / SR) - saw(p + 0.5, g / SR) : saw(p, g / SR)); }, 0) / 3 * env(t, len + r, a, r));
  return sweep(o, t => to + (cut - to) * exp(-t / tau), q);
});
const bass = (n, len) => kept(['bass', n, len.toFixed(4)].join(), () => make(len + 0.04, t => (sin(TAU * hz(n) * t) + 0.3 * sin(TAU * 2 * hz(n) * t) * exp(-t / 0.15) + 0.1 * sin(TAU * 3 * hz(n) * t) * exp(-t / 0.06)) * env(t, len + 0.04, 0.006, 0.04) * exp(-t / 1.2)));
// Electric piano: a tine modulates a sine.
const keys = (n, len) => kept(['keys', n, len.toFixed(4)].join(), () => make(len + 0.25, t => { const f = hz(n); return sin(TAU * f * t + (1.3 * exp(-t / 0.35) + 0.2) * sin(TAU * f * t) + 0.35 * exp(-t / 0.05) * sin(TAU * f * 14 * t)) * exp(-t / 1.1) * env(t, len + 0.25, 0.003, 0.25) * (1 + 0.12 * sin(TAU * 5 * t)); }));
const vibes = n => kept('vib' + n, () => make(1.4, t => { const f = hz(n); return (sin(TAU * f * t) + 0.35 * sin(TAU * f * 4 * t) * exp(-t / 0.1)) * exp(-t / 0.45) * min(1, t * 500) * (1 + 0.25 * sin(TAU * 5.5 * t)) * env(t, 1.4, 0.001, 0.2); }));
// Plucked string (Karplus and Strong).
const string = (n, len, bright = 0.5, keep = 0.996) => kept(['str', n, len.toFixed(4), bright, keep].join(), () => {
  const N = SR / hz(n), d = floor(N - 1 + bright), fr = N - 1 + bright - d, line = Float64Array.from({ length: d + 1 }, () => rnd() * 2 - 1), o = new Float64Array(round((len + 0.03) * SR));
  let i = 0, last = 0, x = 0;
  for (let k = 0; k < o.length; k++) { const j = (i + 1) % (d + 1), v = line[i] * fr + line[j] * (1 - fr); o[k] = v; x = keep * (v * bright + last * (1 - bright)); last = v; line[i] = x; i = j; }
  return shape(o, t => env(t, len + 0.03, 0.001, 0.03));
});
const DRUM = {
  kick: () => make(0.35, t => sin(TAU * (48 * t + 4.2 * (1 - exp(-t * 34)))) * exp(-t / 0.11) + 0.3 * (rnd() * 2 - 1) * exp(-t / 0.003)),
  boom: () => drive(make(0.5, t => sin(TAU * (44 * t + 3.2 * (1 - exp(-t * 26)))) * exp(-t / 0.16)), 1.5),
  snare: () => mix([band(burst(0.25, 0.07), 2400, 0.5), 1.6], [tone(0.25, 185, 0.05), 0.6]),
  clap: () => { const o = new Float64Array(0.3 * SR); for (const t of [0, 0.011, 0.023]) add(o, t, band(burst(0.2, t > 0.02 ? 0.07 : 0.006), 1500, 0.9), 1.6); return o; },
  gated: () => shape(mix([low(noise(0.3), 4200), 0.8], [tone(0.3, 165, 0.07), 0.9]), t => (t < 0.2 ? 0.8 : 0.8 * exp(-(t - 0.2) / 0.012)) * min(1, t * 900)),
  hat: () => high(burst(0.06, 0.014), 7500),
  open: () => high(burst(0.3, 0.09), 7000),
  ride: () => mix([high(burst(0.6, 0.16), 6500), 0.5], [metal(0.6, 3300, 0.15, 7), 0.25]),
  brush: () => band(burst(0.2, 0.06, 0.02), 3500, 0.6),
  crash: () => mix([high(burst(1.6, 0.45), 4500), 0.8], [metal(1.6, 2700, 0.4, 9), 0.2]),
};
const drum = n => kept('drum-' + n, DRUM[n]);
function room(b, k, secs = 1) {
  const o = new Float64Array(b.length);
  for (const [d, g] of [[0.0297, 0.77], [0.0371, 0.74], [0.0411, 0.72], [0.0437, 0.7]]) { const n = round(d * secs * SR), c = new Float64Array(b.length); for (let i = 0; i < b.length; i++) { c[i] = b[i] + (i >= n ? c[i - n] * g : 0); if (i >= n) o[i] += c[i - n] * 0.25; } }
  return mix([b, 1], [high(low(o, 4200), 250), k]);
}
const echo = (b, secs, fb, k) => { const n = round(secs * SR), c = Float64Array.from(b); for (let i = n; i < c.length; i++) c[i] += c[i - n] * fb; return mix([b, 1 - k], [c, k]); };

// ---------- songs ----------
// A song is written in beats; parts are mixed at the end. Chords are semitones above the key.
function song(bpm, bars, parts) {
  const beat = 60 / bpm, secs = bars * 4 * beat + 1.5, bus = {};
  const s = { beat, bars, put: (part, at, ev, k = 1) => add(bus[part] ??= new Float64Array(round(secs * SR)), at * beat, ev, k), part: n => bus[n] ??= new Float64Array(round(secs * SR)) };
  const o = parts(s);
  return high(drive(level(o, 0.2), 1.5), 40);
}
const pump = (s, b, depth) => shape(b, t => 1 - depth * exp(-((t / s.beat) % 1) * 5));   // ducks on every beat
const MIN = [0, 3, 7], MAJ = [0, 4, 7], MIN9 = [0, 3, 7, 10, 14], MAJ9 = [0, 4, 7, 11, 14], DOM = [0, 4, 10, 14], HALF = [0, 3, 6, 10];
const PENTA = [0, 3, 5, 7, 10];
// A melody that repeats itself: a phrase of `n` steps, null for rests.
const phrase = (n, density, scale, lo, hi) => { let i = floor(between(lo, hi)); return Array.from({ length: n }, (_, k) => { if (rnd() > (k % 4 === 0 ? density + 0.3 : density)) return null; i = max(lo, min(hi, i + floor(between(-2, 3)))); return scale[((i % scale.length) + scale.length) % scale.length] + 12 * floor(i / scale.length); }); };

function synthwave(bpm, key, prog) {
  return song(bpm, 24, s => {
    const lead = [phrase(16, 0.35, PENTA, 0, 8), phrase(16, 0.3, PENTA, 2, 9)];
    for (let bar = 0; bar < s.bars; bar++) {
      const [root, ch] = prog[bar % prog.length], at = bar * 4, full = bar >= 4 && !(bar >= 16 && bar < 18);
      for (const n of ch) s.put('pad', at, synth(key + 12 + root + n, 4 * s.beat, { cut: 900, to: 1700, tau: 1.2, detune: 0.009, a: 0.08, r: 0.3 }), 0.5);
      for (let i = 0; i < 8; i++) s.put('bass', at + i / 2, synth(key - 12 + root + (i % 4 === 3 ? 12 : 0), 0.42 * s.beat, { cut: 1400, to: 260, tau: 0.09, q: 1.6 }), 0.9);
      if (bar >= 2) for (let i = 0; i < 16; i++) s.put('arp', at + i / 4, synth(key + 24 + root + ch[[0, 1, 2, 1][i % 4]] + (i % 8 > 3 ? 12 : 0), 0.18 * s.beat, { cut: 3200, to: 700, tau: 0.06, square: 1 }), 0.3);
      if (full) for (let b = 0; b < 4; b++) {
        s.put('drums', at + b, drum('kick'), 1.1);
        if (b % 2) s.put('drums', at + b, drum('gated'), 0.7);
        for (const e of [0, 0.5]) s.put('drums', at + b + e, drum('hat'), e ? 0.4 : 0.2);
      }
      if (bar >= 8 && full) lead[floor(bar / 2) % 2].forEach((n, i) => { if (n !== null && (bar % 2 ? i < 8 : true)) s.put('lead', at + i / 4, synth(key + 24 + n, 0.55 * s.beat, { cut: 2600, to: 1500, detune: 0.004, a: 0.015, r: 0.12 }), 0.55); });
      if (bar % 8 === 4 || bar === 18) s.put('drums', at, drum('crash'), 0.4);
    }
    return mix([pump(s, room(s.part('pad'), 0.7), 0.6), 0.7], [pump(s, s.part('bass'), 0.5), 0.9], [echo(s.part('arp'), 0.75 * s.beat, 0.4, 0.4), 0.8], [room(s.part('drums'), 0.15), 0.9], [room(echo(s.part('lead'), 0.75 * s.beat, 0.45, 0.35), 0.5), 0.8]);
  });
}
function techno(bpm, key, stabs) {
  return song(bpm, 28, s => {
    const line = phrase(16, 0.75, [0, 0, 3, 5, 10, 12], 0, 5), acc = line.map(() => rnd() < 0.3);
    for (let bar = 0; bar < s.bars; bar++) {
      const at = bar * 4, still = bar >= 14 && bar < 17, k = bar / s.bars;
      for (let b = 0; b < 4; b++) {
        if (!still) s.put('drums', at + b, drum('kick'), 1.3);
        if (bar >= 2) s.put('drums', at + b + 0.5, drum('open'), 0.4);
        if (bar >= 6 && b % 2 && !still) s.put('drums', at + b, drum('clap'), 0.55);
        if (bar >= 4) for (let i = 0; i < 4; i++) s.put('drums', at + b + i / 4, drum('hat'), i % 2 ? 0.22 : 0.12);
      }
      if (still && bar === 16) for (let i = 0; i < 16; i++) s.put('drums', at + i / 4, drum('snare'), 0.1 + i / 30);
      line.forEach((n, i) => { if (n !== null) s.put('acid', at + i / 4, synth(key - 12 + n, (acc[i] ? 0.32 : 0.2) * s.beat, { cut: round(6 + 18 * (0.5 - 0.5 * Math.cos(TAU * k * 2))) * 100 + (acc[i] ? 900 : 0), to: 180, tau: 0.09, q: 7, detune: 0 }), acc[i] ? 0.8 : 0.6); });
      if (bar >= 8) for (const p of [0.75, 2.5]) for (const n of stabs[floor(bar / 4) % stabs.length]) s.put('stab', at + p, synth(key + 12 + n, 0.2 * s.beat, { cut: 2400, to: 500, tau: 0.08 }), 0.4);
      if (bar % 8 === 0 && bar) s.put('drums', at, drum('crash'), 0.4);
    }
    return mix([s.part('drums'), 0.9], [pump(s, drive(s.part('acid'), 2.2), 0.4), 0.38], [pump(s, room(echo(s.part('stab'), 0.75 * s.beat, 0.55, 0.5), 0.8), 0.5), 0.9]);
  });
}
function hiphop(bpm, key, prog) {
  return song(bpm, 18, s => {
    const sw = i => i / 4 + (i % 2 ? 0.07 : 0), kick = [0, 7, 10].concat(rnd() < 0.5 ? [15] : [3]), lead = phrase(16, 0.3, PENTA, 0, 7);
    for (let bar = 0; bar < s.bars; bar++) {
      const [root, ch] = prog[bar % prog.length], at = bar * 4, on = bar >= 2 && bar !== 10;
      ch.forEach((n, i) => { s.put('keys', at + i * 0.03, keys(key + 12 + root + n, 1.6 * s.beat), 0.42); s.put('keys', at + 2.57 + i * 0.03, keys(key + 12 + root + n, 1.2 * s.beat), 0.3); });
      if (on) {
        for (const i of kick) s.put('drums', at + sw(i), drum('boom'), i ? 0.85 : 1.1);
        for (const b of [1, 3]) s.put('drums', at + b + 0.02, drum('snare'), 0.9);
        for (let i = 0; i < 8; i++) s.put('drums', at + sw(i * 2) + (i % 2 ? 0.05 : 0), drum(i === 7 && bar % 4 === 3 ? 'open' : 'hat'), i % 2 ? 0.25 : 0.4);
        for (const [i, l, n] of [[0, 1.2, 0], [7, 0.5, 0], [10, 0.9, bar % 2 ? 7 : -5]]) s.put('bass', at + sw(i), bass(key - 12 + root + n, l * s.beat), 1);
      }
      if (bar >= 6 && bar % 4 > 1) lead.forEach((n, i) => { if (n !== null) s.put('lead', at + sw(i), vibes(key + 24 + n), 0.4); });
    }
    const dust = new Float64Array(s.part('keys').length); for (let i = 0; i < dust.length / SR * 9; i++) add(dust, rnd() * dust.length / SR, burst(0.004, 0.0006, 0.0002), between(0.02, 0.12));
    return mix([low(room(s.part('keys'), 0.3), 3200), 0.75], [s.part('drums'), 0.9], [s.part('bass'), 0.75], [echo(s.part('lead'), 0.75 * s.beat, 0.35, 0.35), 0.7], [dust, 1]);
  });
}
function jazz(bpm, key, prog) {
  return song(bpm, 32, s => {
    const sw = i => floor(i / 2) + (i % 2 ? 0.64 : 0), motif = [phrase(8, 0.55, [0, 2, 3, 5, 7, 9, 10], 3, 12), phrase(8, 0.45, [0, 2, 3, 5, 7, 9, 10], 2, 11)];
    for (let bar = 0; bar < s.bars; bar++) {
      const [root, ch] = prog[bar % prog.length], next = prog[(bar + 1) % prog.length][0], at = bar * 4;
      // Walking bass: root, third or fifth, fifth, then a half step beside the next root.
      [root, root + ch[1 + floor(rnd() * 2)], root + ch[2], next + (rnd() < 0.5 ? 1 : -1)].forEach((n, i) => s.put('bass', at + i, string(key - 12 + ((n + 5) % 12 + 12) % 12 - 5, 0.95 * s.beat, 0.35, 0.995), between(0.85, 1)));
      for (let b = 0; b < 4; b++) { s.put('drums', at + b, drum('ride'), b % 2 ? 0.34 : 0.25); if (b % 2) { s.put('drums', at + b + 0.64, drum('ride'), 0.2); s.put('drums', at + b, drum('hat'), 0.3); } }
      s.put('drums', at + (bar % 2 ? 1 : 3), drum('brush'), 0.5);
      for (const p of [[0, 1.64], [0.64, 2.64], [1, 3.64]][floor(rnd() * 3)]) for (const n of ch.slice(1)) s.put('keys', at + p, keys(key + 12 + root + n - (root + n > 12 ? 12 : 0), between(0.3, 0.9) * s.beat), 0.3);
      if (bar >= 4 && bar < 28 && bar % 4 !== 3) (rnd() < 0.7 ? motif[floor(bar / 2) % 2] : phrase(8, 0.5, [0, 2, 3, 5, 7, 9, 10], 3, 12)).forEach((n, i) => { if (n !== null) s.put('lead', at + sw(i), vibes(key + 12 + n), between(0.4, 0.6)); });
    }
    return mix([low(s.part('bass'), 900), 1.5], [room(s.part('drums'), 0.2), 0.7], [room(s.part('keys'), 0.35), 0.8], [room(s.part('lead'), 0.5), 0.8]);
  });
}
function rock(bpm, key, prog, half) {
  return song(bpm, 28, s => {
    const lead = [phrase(16, 0.45, PENTA, 3, 10), phrase(16, 0.4, PENTA, 4, 11)], gate = half ? [0, 3, 6, 8, 11, 14] : [0, 2, 4, 6, 8, 10, 12, 14];
    for (let bar = 0; bar < s.bars; bar++) {
      const root = prog[bar % prog.length], at = bar * 4, on = bar >= 4 && bar !== 15, open = bar >= 8 && bar % 8 >= 4;
      if (open) for (const n of [0, 7, 12]) s.put('git', at, string(key - 12 + root + n, 3.9 * s.beat, 0.7, 0.998), 0.8);
      else for (const i of gate) for (const n of [0, 7, 12]) s.put('git', at + i / 4, string(key - 12 + root + n, (i % 8 ? 0.2 : 0.42) * s.beat, 0.6, 0.99), 0.8);
      if (on) for (let i = 0; i < 8; i++) s.put('bass', at + i / 2, string(key - 24 + root, 0.48 * s.beat, 0.55, 0.997), 1);
      if (on) {
        for (const b of half ? [0, 1.5, 2.5] : [0, 1.5, 2, 3.5]) s.put('drums', at + b, drum('kick'), 1.2);
        for (const b of half ? [2] : [1, 3]) s.put('drums', at + b, drum('snare'), 1.1);
        for (let i = 0; i < 8; i++) s.put('drums', at + i / 2, drum(open ? 'ride' : 'hat'), i % 2 ? 0.3 : 0.45);
        if (bar % 4 === 3) for (let i = 0; i < 4; i++) s.put('drums', at + 3 + i / 4, drum('gated'), 0.5 + i * 0.1);
        if (bar % 4 === 0) s.put('drums', at, drum('crash'), 0.5);
      } else for (let b = 0; b < 4; b++) s.put('drums', at + b, drum('hat'), 0.4);
      if (bar >= 12 && on && bar % 8 >= 4) lead[bar % 2].forEach((n, i) => { if (n !== null) s.put('lead', at + i / 4, string(key + 12 + n, 0.7 * s.beat, 0.8, 0.998), 0.8); });
    }
    const amp = (b, k) => low(high(drive(high(b, 110), k), 90), 3600);
    return mix([amp(s.part('git'), 7), 0.4], [drive(low(s.part('bass'), 700), 2), 0.6], [room(s.part('drums'), 0.25), 0.8], [room(echo(amp(s.part('lead'), 9), 0.5 * s.beat, 0.3, 0.3), 0.4), 0.33]);
  });
}

// ---------- voices ----------
function speak(voice, text, stretch = 1) {
  const a = join(TMP, 'v.wav'), b = join(TMP, 'v.raw');
  execFileSync('flite', ['-voice', voice, '--setf', `duration_stretch=${stretch}`, '-t', text, a]);
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', a, '-af', 'silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse', '-ar', String(SR), '-ac', '1', '-f', 'f32le', b]);
  const r = readFileSync(b);
  return Float64Array.from({ length: r.length >> 2 }, (_, i) => r.readFloatLE(i * 4));
}
// An announcement: a station chord, the voice pressed flat, the chord again.
function announce(voice, text, chord, key) {
  const v = level(high(speak(voice, text), 120), 0.16), o = new Float64Array(v.length + round(2.6 * SR));
  const sting = up => { const c = new Float64Array(1.6 * SR); chord.forEach((n, i) => add(c, (up ? i : chord.length - 1 - i) * 0.07, vibes(key + n), 0.3)); return room(c, 0.5); };
  add(o, 0, sting(true)); add(o, 0.8, drive(v, 2.2), 0.8); add(o, 0.9 + v.length / SR, sting(false));
  return o;
}

const STATIONS = {
  nightdrive: { voice: 'slt', chord: [0, 3, 7, 12], songs: [() => synthwave(104, 45, [[0, MIN], [8, MAJ], [3, MAJ], [10, MAJ]]), () => synthwave(116, 42, [[0, MIN], [5, MIN], [8, MAJ], [7, MAJ]])],
    lines: ['Night Drive F M. The road is yours. Legally, that is disputed.', 'You are listening to Night Drive. Keep both hands on the wheel, whoever it belongs to.'] },
  techno: { voice: 'awb', chord: [0, 7, 12, 19], songs: [() => techno(128, 45, [[0, 3, 7], [0, 5, 8]]), () => techno(134, 41, [[0, 3, 7, 10], [-2, 2, 5]])],
    lines: ['Warehouse Radio. The same beat since nineteen ninety one.', 'Warehouse Radio. If you can hear the traffic, turn it up.'] },
  hiphop: { voice: 'rms', chord: [0, 4, 7, 11], songs: [() => hiphop(88, 48, [[0, MIN9], [5, MIN9], [8, MAJ9], [7, DOM]]), () => hiphop(93, 45, [[0, MIN9], [8, MAJ9], [3, MAJ9], [10, DOM]])],
    lines: ['Block ninety. Beats for people waiting at red lights. Both of them.', 'This is Block ninety. If this is your car, call us. If it is not, do not.'] },
  jazz: { voice: 'slt', chord: [0, 4, 7, 11, 14], songs: [() => jazz(138, 48, [[2, MIN9], [7, DOM], [0, MAJ9], [9, DOM]]), () => jazz(112, 43, [[0, MIN9], [5, MIN9], [2, HALF], [7, DOM]])],
    lines: ['Cafe Atlas. Music for slow driving. Nobody is listening to that part.', 'Cafe Atlas. The weather: look out of the window.'] },
  rock: { voice: 'rms', chord: [0, 7, 12], songs: [() => rock(146, 52, [0, 3, 5, 0]), () => rock(168, 50, [0, 0, 8, 10], true)],
    lines: ['Rust one oh one. Loud, because the exhaust is broken.', 'Rust one oh one. Your insurance does not cover this song.'] },
};

// ---------- police band ----------
// The game strings these together: level, what happened, where they go, a unit answers.
const D = 'slt', U = ['rms', 'awb'];
const DIRS = ['east', 'north east', 'north', 'north west', 'west', 'south west', 'south', 'south east'];
const DISPATCH = {
  level_1: [D, 'All units. Suspect wanted for questioning in the area.'], level_2: [D, 'All units. Suspect is armed. Approach with care.'], level_3: [D, 'All units. Pursuit in progress. Requesting backup.'],
  level_4: [D, 'All units. Shots fired. Roadblocks authorised.'], level_5: [D, 'All units. Use every means available.'],
  crime_shot: [D, 'Caller reports gunfire.'], crime_knockdown: [D, 'We have a pedestrian down.'], crime_robbery: [D, 'Robbery in progress. The alarm is running.'], crime_carjack: [D, 'Vehicle taken by force.'], crime_wreck: [D, 'Vehicle explosion reported.'],
  crime_police: [D, 'Officers under attack.'], crime_cannon: [D, 'Someone is firing a tank. Yes. A tank.'], crime_ram: [D, 'Reckless driver, several collisions.'],
  crime_explosive: [D, 'Explosions reported. Several.'], crime_arson: [D, 'Someone is setting fires.'], crime_brawl: [D, 'Fight in progress.'],
  on_foot: [D, 'Suspect is on foot.'], in_car: [D, 'Suspect is in a car.'], in_van: [D, 'Suspect is in a van.'], in_bus: [D, 'Suspect is driving a bus.'], in_truck: [D, 'Suspect is in a truck.'], in_tank: [D, 'Suspect is in a tank.'], in_speedboat: [D, 'Suspect is in a speed boat. We do not have a boat.'], in_rowboat: [D, 'Suspect is in a rowing boat. Yes. Rowing.'], in_heli: [D, 'Suspect is in the air. Repeat: in a helicopter.'], in_motorcycle: [D, 'Suspect is on a motorcycle.'], in_bicycle: [D, 'Suspect is on a bicycle. Yes. A bicycle.'], in_scooter: [D, 'Suspect is on an electric scooter.'], in_police: [D, 'Suspect has one of our cars.'],
  ...Object.fromEntries(DIRS.map((d, i) => ['dir_' + i, [D, `Heading ${d}.`]])),
  copy_1: [U[0], 'Unit twelve, copy. On my way.'], copy_2: [U[1], 'Unit seven, responding.'], copy_3: [U[0], 'Unit three, copy that.'], copy_4: [U[1], 'Unit nine, en route.'],
  seen_1: [U[0], 'I have visual on the suspect.'], seen_2: [U[1], 'Suspect in sight. In pursuit.'], seen_3: [U[0], 'Right behind them. Stay clear.'], seen_4: [U[1], 'They are not stopping.'],
  lost_1: [U[0], 'Lost visual. Searching the area.'], lost_2: [U[1], 'No sign of them. Keep looking.'], lost_3: [D, 'All units, does anyone have eyes on the suspect?'],
  clear_1: [D, 'All units, stand down. Return to patrol.'], arrest_1: [U[0], 'Suspect in custody.'], arrest_2: [U[1], 'Got them. Send a car.'], out_1: [U[1], 'Suspect is down. Send an ambulance.'],
  idle_1: [D, 'Unit four, noise complaint. It is the opera again.'], idle_2: [U[0], 'Unit twelve, going on break.'], idle_3: [D, 'Unit seven, a parked car is blocking a tram. The tram is upset.'], idle_4: [U[1], 'Unit nine. The cat is out of the tree. It went back up.'],
  idle_5: [D, 'All units, whoever took the good chair, bring it back.'], idle_6: [U[0], 'Unit three, traffic is flowing. I do not know why.'], idle_7: [D, 'Unit two, report of a pigeon in a bakery. Proceed with care.'], idle_8: [U[1], 'Nothing to report. I repeat, nothing.'],
};
function transmission(voice, text) {
  const v = level(speak(voice, text, 0.92), 0.2), o = new Float64Array(v.length + round(0.34 * SR));
  add(o, 0, burst(0.05, 0.02), 0.25);
  add(o, 0.05, drive(high(low(v, 2900), 420), 3.2), 0.6);
  const hiss = noise(o.length / SR), end = o.length / SR - 0.15;
  return high(low(mix([o, 1], [shape(hiss, t => (t < end ? 0.035 : 0.3) * min(1, (o.length / SR - t) * 60)), 1]), 3300), 380);      // squelch tail
}

const only = process.argv.slice(2);
for (const [id, st] of Object.entries(STATIONS)) {
  if (only.length && !only.includes(id)) continue;
  mkdirSync(ASSETS + 'radio/' + id, { recursive: true });
  st.songs.forEach((fn, i) => { reseed(id + i); cache.clear(); save(`radio/${id}/song_${i + 1}.ogg`, fn()); });
  st.lines.forEach((l, i) => { reseed(id + 'v' + i); save(`radio/${id}/talk_${i + 1}.ogg`, announce(st.voice, l, st.chord, 60)); });
}
if (!only.length || only.includes('dispatch')) {
  mkdirSync(ASSETS + 'dispatch', { recursive: true });
  for (const [n, [voice, text]] of Object.entries(DISPATCH)) { reseed(n); save(`dispatch/${n}.ogg`, transmission(voice, text), 0); }
}
rmSync(TMP, { recursive: true });
console.log((total / 1e6).toFixed(1), 'MB');

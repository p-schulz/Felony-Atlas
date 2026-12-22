// Traffic parity: the C++ simulation against web/src/traffic/sim.js on the same traffic.json.
// Usage: node tools/parity-sim.mjs <sim_runner> [fixture] [seconds] [density] [focus]
import { writeFileSync, mkdtempSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { FIXTURES, generateMap, toJSON, trafficFromJSON } from './fixtures.mjs';
import { TrafficSim } from '../web/src/traffic/sim.js';

const [runner, name = 'synthetic', secs = '60', dens = '1', focus = ''] = process.argv.slice(2);
const dir = mkdtempSync(join(tmpdir(), 'parity-')), file = join(dir, 'traffic.json');
const text = toJSON(generateMap(FIXTURES[name](500)).traffic, 4);
writeFileSync(file, text);
const F = focus ? focus.split(',').map(Number) : null;
const out = execFileSync(runner, [file, secs, dens, '1', ...(F ?? []).map(String)], { maxBuffer: 1e9 }).toString().trim().split('\n').map(l => JSON.parse(l));

const t0 = performance.now();
const o = { seed: 1, vehicleDensity: +dens, pedDensity: +dens, record: false };
if (F) o.focus = { x: F[0], y: F[1], r: F[2] };
const S = new TrafficSim(trafficFromJSON(text), o);
const ref = [], ticks = Math.trunc(+secs * 10), sum = (a, f) => a.reduce((s, q) => s + f(q), 0);
const sample = k => {
  const m = S.metrics, cars = S.rail?.cars ?? [];
  ref.push({ k, veh: S.vehicles.length, peds: S.peds.length, cars: cars.length, vx: sum(S.vehicles, v => v.x), vy: sum(S.vehicles, v => v.y), px: sum(S.peds, p => p.x), py: sum(S.peds, p => p.y), rx: sum(cars, c => c.x + c.y),
    spawned: m.spawned, exited: m.exited, parked: m.parked, red: m.redEntries, pedRed: m.pedRedStarts, cross: m.pedCrossings, over: m.blockedOverlaps, forced: m.forced, arr: m.seatArrivals, lv: m.seatLeaves,
    stops: S.rail?.metrics.stops ?? 0, gates: S.rail?.metrics.crossingClosures ?? 0 });
};
sample(0);
for (let k = 1; k <= ticks; k++) {
  if (k === Math.trunc(ticks / 2)) ref.push({ scared: S.scare(0, 0, 60, 10) });
  if (F) S.setFocus(F[0] + k * 0.5, F[1], F[2], 60);
  S.tick();
  if (k % 50 === 0) sample(k);
}
console.log(`js ${((performance.now() - t0) / 1000).toFixed(2)} s; ${out.length} samples; last`, JSON.stringify(ref.at(-1)));
let bad = 0, worst = 0;
if (out.length !== ref.length) { console.log('sample count differs', out.length, ref.length); bad++; }
for (let i = 0; i < Math.min(out.length, ref.length) && bad < 3; i++) for (const key in ref[i]) {
  const d = Math.abs(ref[i][key] - out[i][key]);
  worst = Math.max(worst, d);
  if (!(d < 1e-3)) { console.log(`FAIL ${name} sample ${i} (tick ${ref[i].k}) ${key}: js ${ref[i][key]} c++ ${out[i][key]}`); bad++; break; }
}
console.log(bad ? 'DIVERGED' : `ok ${name} ${secs} s density ${dens}${F ? ' focus' : ''}: largest difference ${worst.toExponential(1)}`);
process.exit(bad ? 1 : 0);

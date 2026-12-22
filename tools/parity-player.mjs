// Reference drives and walks for the player port: runs web/src/play/player.js with scripted
// input on a map and writes where it went to godot/tests/player-<name>.json. The headless game
// tests (godot/tests/tests.gd) replay the same input in GDScript and compare.
// Usage: node tools/parity-player.mjs <fixture> <package.fmap> [half]
import { writeFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { basename } from 'node:path';
import { FIXTURES, generateMap } from './fixtures.mjs';
import { WorldGrid } from '../web/src/play/world.js';
import { Player } from '../web/src/play/player.js';

const [name, pkg, half] = process.argv.slice(2);
const m = FIXTURES[name](half ? +half : undefined);
if (half) m.half = +half;
const R = generateMap(m), W = new WorldGrid(R.meshes, m.half, R.objects, R.features);
const parked = JSON.parse(execFileSync('unzip', ['-p', pkg, 'objects.json'], { maxBuffer: 1e9 })).parked;
let s = 11;
const r = () => ((s = (Math.imul(s, 1664525) + 1013904223) >>> 0) / 4294967296), pick = a => a[Math.floor(r() * a.length)];
const nodes = R.traffic.ped.nodes, SIZE = { car: [4.6, 1.8, 1.45], van: [5.35, 2, 2.05], bus: [12, 2.55, 3.1], truck: [9, 2.5, 3.4], tank: [7.4, 3.6, 2.4] };
const boxes = parked.map((q, i) => ({ ...q, id: i, v: 0, loose: true })), runs = [];
for (const b of boxes) b.ref = b;
const DT = 0.02, round = v => +v.toFixed(5);
for (let n = 0; n < 160; n++) {
  const k = 3 * Math.floor(r() * nodes.length / 3), x = nodes[k], y = nodes[k + 1], yaw = r() * 6.28, type = n % 2 ? pick(Object.keys(SIZE)) : null;
  const h = W.height(x, y, 0, 50);
  if (Number.isNaN(h) || W.blocked(x, y, h) || Math.abs(x) > m.half - 60 || Math.abs(y) > m.half - 60) continue;
  const p = new Player(W, x, y, yaw), wet = n % 5 === 0 ? 1 : 0, run = { x, y, yaw, type, wet, keys: [], at: [] };
  p.wet = wet;
  if (type) { const [L, w, H] = SIZE[type]; p.enter({ type, id: -5, x, y, h: p.h, yaw, L, W: w, H, v: 0 }); }
  for (let t = 0; t < 20; t++) {
    // Bits: up, down, left, right, run, brake, jump (at the start of the step).
    const b = (r() < 0.8 ? 1 : 0) | (r() < 0.15 ? 2 : 0) | (r() < 0.25 ? 4 : 0) | (r() < 0.25 ? 8 : 0) | (r() < 0.6 ? 16 : 0) | (r() < 0.08 ? 32 : 0) | (r() < 0.2 ? 64 : 0);
    run.keys.push(b);
    const keys = { up: !!(b & 1), down: !!(b & 2), left: !!(b & 4), right: !!(b & 8), run: !!(b & 16), brake: !!(b & 32) };
    if (b & 64) p.jump();
    const near = boxes.filter(o => Math.abs(o.x - p.x) < 25 && Math.abs(o.y - p.y) < 25);
    for (let i = 0; i < 15; i++) p.update(DT, keys, near);
    run.at.push([p.x, p.y, p.h, p.yaw, p.speed].map(v => round(typeof v === 'function' ? p.speed() : v)));
  }
  run.hits = p.impacts.length;
  runs.push(run);
}
const out = `godot/tests/player-${basename(pkg, '.fmap')}.json`;
writeFileSync(out, JSON.stringify({ map: basename(pkg, '.fmap'), dt: DT, steps: 15, sizes: SIZE, runs }));
console.log(out, runs.length, 'runs,', runs.reduce((a, q) => a + q.hits, 0), 'collisions,', W.fallen.length, 'poles down');

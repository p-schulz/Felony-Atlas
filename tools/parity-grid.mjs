// Walk grid, collision and navigation parity: C++ on the baked package against
// web/src/play/world.js and nav.js on the generator's output.
// Usage: node tools/parity-grid.mjs <grid_runner> <fixture> <package.fmap> [half]
import { writeFileSync, mkdtempSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { FIXTURES, generateMap } from './fixtures.mjs';
import { WorldGrid } from '../web/src/play/world.js';
import { NavGrid } from '../web/src/play/nav.js';

const [runner, name, pkg, half] = process.argv.slice(2);
const m = FIXTURES[name](half ? +half : undefined);
if (half) m.half = +half;
const R = generateMap(m), W = new WorldGrid(R.meshes, m.half, R.objects, R.features), N = new NavGrid(W, { paths: R.traffic?.paths ?? [], parked: R.objects.parked ?? [] });
const dir = mkdtempSync(join(tmpdir(), 'grid-'));
execFileSync('unzip', ['-q', pkg, '-d', dir]);
let s = 5;
const r = () => ((s = (Math.imul(s, 1664525) + 1013904223) >>> 0) / 4294967296), H = m.half, at = () => (r() * 2 - 1) * H;
const q = [], ref = [];
const nodes = R.traffic.ped.nodes, node = () => { const i = Math.floor(r() * nodes.length / 3) * 3; return [nodes[i], nodes[i + 1]]; };
for (let i = 0; i < 60000; i++) {
  const x = at(), y = at(), h0 = W.height(x, y, 0, 50), h = Number.isNaN(h0) ? 0 : h0, up = r() * 12;
  q.push(`h ${x} ${y} ${up} 1.2`); ref.push(W.height(x, y, up, 1.2));
  q.push(`b ${x} ${y} ${h} 1.9 0.8`); ref.push(+W.blocked(x, y, h));
  const [a, b] = node(), yaw = r() * 6.28, cx = a + r() * 6 - 3, cy = b + r() * 6 - 3, sm = [];
  q.push(`c ${cx} ${cy} ${yaw} 4.5 1.8 ${W.height(cx, cy, 0, 50) || 0} 1.5`); { const hit = W.carBlocked(cx, cy, yaw, 4.5, 1.8, W.height(cx, cy, 0, 50) || 0, 1.5, sm); ref.push(hit ? -1 : sm.length); }
}
for (let i = 0; i < 300; i++) {
  const [ax, ay] = node(), [bx, by] = node(), P = N.path(ax, ay, bx, by);
  let L = 0, x = ax, y = ay;
  for (const p of P ?? []) { L += Math.hypot(p.x - x, p.y - y); x = p.x; y = p.y; }
  q.push(`p ${ax} ${ay} ${bx} ${by}`); ref.push(P ? L : -1);
}
writeFileSync(join(dir, 'q.txt'), q.join('\n') + '\n');
const out = execFileSync(runner, [dir, join(dir, 'q.txt')], { maxBuffer: 1e9 }).toString().trim().split('\n').map(Number);
const bad = { h: 0, b: 0, c: 0, p: 0 }, tot = { h: 0, b: 0, c: 0, p: 0 };
q.forEach((l, i) => {
  const k = l[0], same = Number.isNaN(ref[i]) ? Number.isNaN(out[i]) : Math.abs(ref[i] - out[i]) < (k === 'h' ? 2e-3 : 1e-2);
  tot[k]++;
  if (!same && bad[k]++ < 3) console.log('differs:', l, 'js', ref[i], 'c++', out[i]);
});
const worst = Math.max(...Object.keys(bad).map(k => bad[k] / tot[k]));
console.log(name, Object.keys(bad).map(k => `${{ h: 'height', b: 'blocked', c: 'car', p: 'path' }[k]} ${tot[k] - bad[k]}/${tot[k]}`).join(', '));
// Coordinates in the package are rounded to millimetres: a few queries right at an edge may flip.
process.exit(worst > 5e-4 && bad.p > 1 ? 1 : worst > 5e-3 ? 1 : 0);

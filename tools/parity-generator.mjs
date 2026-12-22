// Does the generator give the same map inside the game's script engine as in Node?
//   node tools/parity-generator.mjs <godot binary> <synthetic|oakland|monaco> [half]
// The engines' sin, cos and the like differ in the last digit, which moves a few cuts, so both
// sides round them to single precision here. After that every byte has to match.
import { mkdtempSync, readFileSync, writeFileSync, rmSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
import { execFileSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const at = f => fileURLToPath(new URL('../' + f, import.meta.url));
const MAPS = {
  synthetic: ['synthetic.json', { lat: 48.137, lon: 11.575, half: 300, country: 'de' }],
  oakland: ['West-Oakland.osm', { lat: 37.8076, lon: -122.3004, half: 250, country: 'us' }],
  monaco: ['monaco.osm.gz', { lat: 43.7384, lon: 7.4246, half: 300, country: 'mc' }],
};
const [godot, name, half] = process.argv.slice(2), [file, opts] = MAPS[name];
if (half) opts.half = +half;
Object.assign(opts, { name, title: name });
let raw = readFileSync(at('web/tests/fixtures/' + file));
if (file.endsWith('.gz')) raw = gunzipSync(raw);
const PRE = `for (const f of ['sin','cos','tan','asin','acos','atan','atan2','exp','log','log2','pow','cbrt','sinh','cosh','tanh','hypot']) { const g = Math[f]; Math[f] = (...a) => Math.fround(g(...a)); }\n`;
const dir = mkdtempSync(join(tmpdir(), 'felony-'));
try {
  writeFileSync(join(dir, 'pre.js'), PRE); writeFileSync(join(dir, 'map'), raw); writeFileSync(join(dir, 'opts'), JSON.stringify(opts));
  const ctx = vm.createContext({ performance, console });
  vm.runInContext(PRE + readFileSync(at('godot/assets/generator/generator.js'), 'utf8'), ctx);
  const files = await ctx.felony('generate', JSON.stringify(opts), raw.toString('utf8'));
  const log = execFileSync(godot, ['--headless', '--path', at('godot'), '-s', 'res://tests/generate.gd', '--', join(dir, 'pre.js'), join(dir, 'map'), join(dir, 'opts'), join(dir, 'out')]).toString();
  const bad = files.filter(f => !Buffer.from(f.data).equals(readFileSync(join(dir, 'out', f.name))));
  console.log(`${name}: ${files.length} files, ${bad.length} differ ${bad.map(f => f.name).join(' ')}`, log.match(/generated in .*/)?.[0] ?? '');
  process.exitCode = bad.length ? 1 : 0;
} finally { rmSync(dir, { recursive: true, force: true }); }

// Does the C++ generator give the same map as the web edition's?
//   node tools/parity-generator.mjs <godot binary> <synthetic|oakland|monaco|file> [half] [lat,lon] [country]
// Every byte has to match. Road smoothing, additional stairs, ridged roofs and slopes beside ramps are features of the C++ side only, so they are off here.
import { mkdtempSync, readFileSync, writeFileSync, rmSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
import { execFileSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import './lib/generator-entry.mjs';

const at = f => fileURLToPath(new URL('../' + f, import.meta.url));
const MAPS = {
  synthetic: ['synthetic.json', { lat: 48.137, lon: 11.575, half: 300, country: 'de' }],
  oakland: ['West-Oakland.osm', { lat: 37.8076, lon: -122.3004, half: 250, country: 'us' }],
  monaco: ['monaco.osm.gz', { lat: 43.7384, lon: 7.4246, half: 300, country: 'mc' }],
};
const [godot, name, half, centre, country] = process.argv.slice(2);
const [file, opts] = MAPS[name] ? [at('web/tests/fixtures/' + MAPS[name][0]), MAPS[name][1]] : [name, { country }];
if (half) opts.half = +half;
if (centre) [opts.lat, opts.lon] = centre.split(',').map(Number);
Object.assign(opts, { name: 'parity', title: 'Parity' });
let raw = readFileSync(file);
if (file.endsWith('.gz')) raw = gunzipSync(raw);
const dir = mkdtempSync(join(tmpdir(), 'felony-'));
try {
  writeFileSync(join(dir, 'map'), raw); writeFileSync(join(dir, 'opts'), JSON.stringify(opts));
  const t0 = performance.now();
  const files = await globalThis.felony('generate', JSON.stringify(opts), raw.toString('utf8'));
  const js = ((performance.now() - t0) / 1000).toFixed(2);
  const log = execFileSync(godot, ['--headless', '--path', at('godot'), '-s', 'res://tests/generate.gd', '--', join(dir, 'map'), join(dir, 'opts'), join(dir, 'out')]).toString();
  const bad = files.filter(f => !Buffer.from(f.data).equals(readFileSync(join(dir, 'out', f.name))));
  console.log(`${name}: ${files.length} files, ${bad.length} differ ${bad.map(f => f.name).join(' ')}`, log.match(/generated in .*/)?.[0] ?? '', `(JavaScript ${js} s)`);
  process.exitCode = bad.length ? 1 : 0;
} finally { rmSync(dir, { recursive: true, force: true }); }

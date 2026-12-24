// Paints the web edition's procedural textures in headless Chromium and writes them for Godot:
//   node tools/bake-textures.mjs
// godot/assets/textures/*.png with import settings, and materials.json (what each material of
// a map package looks like). Run it again after changing a painter in web/src.
import { createServer } from 'node:http';
import { createRequire } from 'node:module';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { extname, join, normalize } from 'node:path';
import { fileURLToPath } from 'node:url';
import { writePNG } from './lib/png.mjs';

const { chromium } = createRequire(import.meta.url)('playwright');
const web = fileURLToPath(new URL('../web/', import.meta.url)), lib = fileURLToPath(new URL('./lib/', import.meta.url)), out = fileURLToPath(new URL('../godot/assets/textures/', import.meta.url));
const TYPES = { '.js': 'text/javascript', '.html': 'text/html' };
const PAGE = `<!DOCTYPE html><script type="importmap">{"imports":{"three":"/vendor/three/three.module.js","three/addons/":"/vendor/three/addons/"}}</script><script type="module" src="/tools/draw-textures.js"></script>`;
const server = createServer((q, r) => {
  const p = normalize(new URL(q.url, 'http://x').pathname);
  if (p === '/') { r.setHeader('content-type', 'text/html'); r.end(PAGE); return; }
  const f = p.startsWith('/tools/') ? join(lib, p.slice(7)) : join(web, p);
  try { const b = readFileSync(f); r.setHeader('content-type', TYPES[extname(f)] ?? 'application/octet-stream'); r.end(b); } catch { r.statusCode = 404; r.end(); }
});
await new Promise(ok => server.listen(0, '127.0.0.1', ok));
const browser = await chromium.launch();
try {
  const page = await browser.newPage();
  page.on('pageerror', e => console.error(e.message));
  page.on('console', m => { if (m.type() === 'error') console.error(m.text()); });
  await page.goto(`http://127.0.0.1:${server.address().port}/`);
  await page.waitForFunction(() => window.bakeTextures);
  const { images, table } = await page.evaluate(() => window.bakeTextures());
  mkdirSync(out, { recursive: true });
  for (const [name, im] of Object.entries(images)) {
    if (name === 'props') { writeFileSync(join(lib, '../paint/props.png'), writePNG(im.w, im.h, Buffer.from(im.data, 'base64'))); console.log('props', im.layers, 'layers: now run tools/paint-textures.py'); continue; }
    writeFileSync(join(out, name + '.png'), writePNG(im.w, im.h, Buffer.from(im.data, 'base64')));
    // Import settings: layered sheets become texture arrays, colour textures get mipmaps.
    const file = join(out, name + '.png.import');
    if (!existsSync(file)) writeFileSync(file, im.cols
      ? `[remap]\n\nimporter="2d_array_texture"\ntype="CompressedTexture2DArray"\n\n[params]\n\ncompress/mode=1\ncompress/lossy_quality=0.8\ncompress/hdr_compression=1\ncompress/channel_pack=0\nmipmaps/generate=true\nmipmaps/limit=-1\nslices/horizontal=${im.cols}\nslices/vertical=${im.rows}\n`
      : `[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=${/^(vehicles$|signs)/.test(name) ? 1 : 0}\ncompress/lossy_quality=0.85\nmipmaps/generate=true\nmipmaps/limit=-1\nprocess/fix_alpha_border=false\nprocess/premult_alpha=false\ndetect_3d/compress_to=0\n`);
    console.log(name, `${im.w}x${im.h}`, im.layers ? `${im.layers} layers` : '');
  }
  // Materials of the C++ generator alone.
  const T = table.materials;
  T.roof_red = { ...T.roof_tiles }; T.chimney = { ...T.roof_tiles, rough: 0.9 }; T.soot = { ...T.roof_tiles, mode: 'flat', color: [0.012, 0.011, 0.01], rough: 1 }; T.canopy = { ...T.roof_tiles, mode: 'flat', color: [0.62, 0.66, 0.67], rough: 0.5 };
  T.curbstone = { ...T.curb, su: 1, sv: 1 }; T.edging = { ...T.curbstone };
  // Fronts of tools/make-street.mjs: they lie behind the 48 props.
  T.phone_pink = { ...T.post_box, color: [0.76, 0.0, 0.17] };
  ['a', 'b', 'c', 'lit_a', 'lit_b', 'lit_c', 'lit_d'].forEach((k, i) => { T['street_' + k] = { ...T.vending_front, layer: 48 + i, rough: 0.45, ...(i < 3 ? { emit: 'none', emit_layer: 0, emit_color: [1, 1, 1], emit_day: 0, emit_night: 0 } : { emit: 'self', emit_layer: 0, emit_color: [1, 1, 1], emit_day: 0.05, emit_night: 0.6 }) }; });
  // Fences and nets (core/src/gen/scenery.cpp): the pattern, `layer`, is drawn by surface.gdshaderinc.
  [['chain_link', [0.38, 0.4, 0.4], 0.5], ['rod_mesh', [0.035, 0.05, 0.045], 0], ['railing', [0.03, 0.03, 0.032], 0], ['net', [0.8, 0.8, 0.78], 0]].forEach(([k, color, metal], i) => { T[k] = { ...T.fence, pass: 'cut', mode: 'net', layer: i, color, rough: 0.5, metal }; });
  T.fence_dark = { ...T.fence, color: [0.035, 0.05, 0.045], rough: 0.5 }; T.fence_black = { ...T.fence, color: [0.03, 0.03, 0.032], rough: 0.5 };
  T.footpath = { ...T.path_paved };
  for (const k of ['ad_poster', 'ad_board']) T[k] = { ...T.curb, rough: 0.45, wet: [0.4, 0, 0, 0.6, 0], unit: false, emit: 'self', emit_color: [1, 1, 1], emit_day: 0.04, emit_night: 0.75 };
  writeFileSync(join(out, 'materials.json'), JSON.stringify(table, null, 1).replace(/\[\s+([^\]{]*?)\s+\]/g, (_, s) => `[${s.replace(/\s+/g, ' ')}]`) + '\n');
  console.log(Object.keys(table.materials).length, 'materials');
} finally { await browser.close(); server.close(); }

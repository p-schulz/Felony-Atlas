// Smoke test of the web export: serves it without special headers (as GitHub Pages does),
// starts the smallest map, walks, and checks the console and the picture.
// Usage: node tools/web-smoke.mjs [build/web] [screenshot.png] [--phone] [--map=stuttgart-small] [--make]
// --make: no baked map; the page fetches a place (mocked Overpass) and generates it.
import { createServer } from 'node:http';
import { createReadStream, existsSync, readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { extname, join } from 'node:path';
const { chromium, devices } = createRequire(import.meta.url)('playwright');

const flags = process.argv.slice(2).filter(a => a.startsWith('--')), [dir = 'build/web', shot] = process.argv.slice(2).filter(a => !a.startsWith('--'));
const phone = flags.includes('--phone'), map = flags.find(f => f.startsWith('--map='))?.slice(6) ?? 'test-town';
const TYPE = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };
const server = createServer((q, r) => {
  const f = join(dir, q.url === '/' ? 'index.html' : decodeURIComponent(q.url.split('?')[0]));
  if (!existsSync(f)) { r.writeHead(404); r.end(); return; }
  r.writeHead(200, { 'content-type': TYPE[extname(f)] ?? 'application/octet-stream' });
  createReadStream(f).pipe(r);
});
await new Promise(ok => server.listen(0, '127.0.0.1', ok));
const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const ctx = await browser.newContext(phone ? devices['Pixel 7'] : { viewport: { width: 1000, height: 640 } });
const page = await ctx.newPage(), log = [], errors = [];
page.on('console', m => { log.push(m.text()); if (/error|exception/i.test(m.text()) && !/GL Driver Message|swiftshader/i.test(m.text())) errors.push(m.text()); });
page.on('pageerror', e => errors.push(e.message));
if (flags.includes('--make')) await ctx.route(/overpass/, r => r.fulfill({ status: 200, contentType: 'application/json', headers: { 'access-control-allow-origin': '*' },
  body: readFileSync(new URL('../web/tests/fixtures/synthetic.json', import.meta.url)) }));
const seen = async (re, ms) => { for (const t = Date.now(); Date.now() - t < ms;) { const l = log.find(s => re.test(s)); if (l) return l; await page.waitForTimeout(200); } return null; };
const t0 = Date.now(), secs = () => ((Date.now() - t0) / 1000).toFixed(1);
await page.goto(`http://127.0.0.1:${server.address().port}/#${flags.includes('--make') ? 'place=48.137,11.575' : 'map=' + map}`);
const menu = await seen(/^Felony Atlas ready/, 60000);
console.log(menu ? `menu after ${secs()} s` : 'no menu');
const playing = menu && await seen(/^Playing/, 60000);
console.log(playing ? `${playing} after ${secs()} s` : 'no game');
let moved = false;
// Holds until the player got somewhere: software rendering can be as slow as a frame a second.
const walked = async () => { for (let i = 0; i < 45; i++) { await page.waitForTimeout(1000); if (JSON.parse(await page.evaluate(() => window.felony?.()) ?? '{}').walked > 1) return; } };
if (playing) {
  if (phone) {
    const cdp = await ctx.newCDPSession(page), T = (type, pts) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints: pts });
    await T('touchStart', [{ x: 110, y: 640, id: 1 }]);
    for (let i = 1; i < 5; i++) await T('touchMove', [{ x: 110, y: 640 - 20 * i, id: 1 }]);
    await walked();
    await T('touchEnd', []);
  } else { await page.keyboard.down('w'); await walked(); await page.keyboard.up('w'); }
  await page.waitForTimeout(500);
  const at = await page.evaluate(() => window.felony?.());
  console.log('state', at);
  moved = JSON.parse(at ?? '{}').walked > 1;
}
// Only for people to look at: a machine without a graphics card may be too slow for it.
if (shot) await page.screenshot({ path: shot, timeout: 90000 }).catch(e => console.log('no picture:', e.message.split('\n')[0]));
await browser.close(); server.close();
if (errors.length) console.log([...new Set(errors)].slice(0, 12).join('\n'));
if (!playing) console.log(log.slice(-15).join('\n'));
console.log(playing && moved && !errors.length ? 'ok' : 'FAILED');
process.exit(playing && moved && !errors.length ? 0 : 1);

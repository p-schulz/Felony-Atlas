// The map service of Felony Atlas: hands out OpenStreetMap data for squares of city and finds places
// by name. It keeps every answer, so one town is asked for once a month and not once per player.
//
//   node server/map-server.mjs [config.json]        Node 20 or newer, no packages needed
//
//   GET /v1/map?lat=48.77&lon=9.18&half=500&q=1     Overpass JSON, gzipped; q: which queries/<q>.txt
//   GET /v1/search?text=Tuebingen&lang=de           {"lat":..,"lon":..,"title":..,"country":..} or {}
//   GET /v1/name?lat=48.77&lon=9.18&lang=de         the same for what lies there
//   GET /v1/tile/15/17222/11268                     a map picture (PNG), for choosing a place
//   GET /v1/health                                  counters
//
// Behind it: any number of Overpass, Nominatim and tile servers, tried in order. Each may have "area"
// (what it knows of the world: [south, west, north, east], or a .poly file beside config.json, such as
// Geofabrik has one for each of its extracts), "perDay" (requests; for
// servers of others), "gapMs" (pause between requests) and "parallel" (so many at a time, usually 1). See docs/map-server.md.
import { createServer } from 'node:http';
import { createHash } from 'node:crypto';
import { readFileSync, readdirSync, mkdirSync } from 'node:fs';
import { readFile, writeFile, rename, stat, unlink, readdir, utimes } from 'node:fs/promises';
import { gzip, gunzipSync } from 'node:zlib';
import { promisify } from 'node:util';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const file = process.argv[2] ?? join(here, 'config.json');
const C = { port: 8790, host: '127.0.0.1', cache: './cache', cacheDays: 30, cacheGB: 20, behindProxy: false, mapsPerHour: 30, searchesPerHour: 120, tilesPerHour: 4000, contact: '', overpass: [], nominatim: [], tiles: [], ...JSON.parse(readFileSync(file, 'utf8')) };
const CACHE = resolve(dirname(file), C.cache);
mkdirSync(CACHE, { recursive: true });
const QUERIES = Object.fromEntries(readdirSync(join(here, 'queries')).filter(f => /^\d+\.txt$/.test(f)).map(f => [f.slice(0, -4), readFileSync(join(here, 'queries', f), 'utf8')]));
const SIZES = [300, 500, 1000, 1500, 2000];      // m, half the side of what is fetched
const STEP = 0.002, MARGIN = 150;                 // degrees between the middles, and m around for what that is off
const AGENT = 'felony-atlas-map-server' + (C.contact ? ` (${C.contact})` : '');
const pack = promisify(gzip);
const count = { since: new Date().toISOString(), maps: 0, searches: 0, tiles: 0, cached: 0, stale: 0, fetched: 0, failed: 0, refused: 0 };
const log = s => console.log(new Date().toISOString(), s);
class Refusal extends Error { constructor(code, text, wait) { super(text); this.code = code; this.wait = wait; } }

// ---------- what others are asked ----------
const OTHERS = [...C.overpass, ...C.nominatim, ...C.tiles];
for (const u of OTHERS) Object.assign(u, { day: '', used: 0, last: 0, turn: 0, tails: Array(u.parallel ?? 1).fill(Promise.resolve()) });
// The borders of an extract: rings of [lon, lat]; those that begin with "!" are holes.
function readPoly(name) {
  const rings = [];
  let ring = null;
  for (const l of readFileSync(resolve(dirname(file), name), 'utf8').split('\n').slice(1).map(l => l.trim())) {
    if (!l) continue;
    if (l === 'END') { if (!ring) break; rings.push(ring); ring = null; }
    else if (!ring) ring = [];
    else { const p = l.split(/\s+/).map(Number); if (p.length !== 2 || !p.every(Number.isFinite)) throw new Error(`${name}: not a .poly file`); ring.push(p); }
  }
  if (!rings.length) throw new Error(`${name}: no borders in it`);
  return rings;
}
// Even-odd over all rings: a hole takes itself out.
function inside(rings, lat, lon) {
  let yes = false;
  for (const r of rings) for (let i = 0, j = r.length - 1; i < r.length; j = i++)
    if (r[i][1] > lat !== r[j][1] > lat && lon < (r[j][0] - r[i][0]) * (lat - r[i][1]) / (r[j][1] - r[i][1]) + r[i][0]) yes = !yes;
  return yes;
}
for (const u of OTHERS) if (typeof u.area === 'string') u.rings = readPoly(u.area);
// Does it know all of the box? Borders are looked at in 5 x 5 points: a square of city is small.
function knows(u, [s, w, n, e]) {
  if (!u.area) return true;
  if (!u.rings) return s >= u.area[0] && w >= u.area[1] && n <= u.area[2] && e <= u.area[3];
  for (let i = 0; i < 5; i++) for (let k = 0; k < 5; k++) if (!inside(u.rings, s + (n - s) * i / 4, w + (e - w) * k / 4)) return false;
  return true;
}
// One request at a time per server (or "parallel" of them), with its pause, and never more a day than agreed.
function ask(u, url, options, seconds) {
  const run = async () => {
    const day = new Date().toISOString().slice(0, 10);
    if (u.day !== day) { u.day = day; u.used = 0; }
    if (u.perDay && u.used >= u.perDay) throw new Error('daily share used up');
    const wait = u.last + (u.gapMs ?? 0) - Date.now();
    if (wait > 0) await new Promise(r => setTimeout(r, wait));
    u.used++;
    try {
      const r = await fetch(url, { ...options, headers: { 'User-Agent': AGENT, ...options.headers }, signal: AbortSignal.timeout(seconds * 1000) });
      if (!r.ok) throw new Error('HTTP ' + r.status);
      return Buffer.from(await r.arrayBuffer());
    } finally { u.last = Date.now(); }
  };
  const i = u.turn++ % u.tails.length, p = u.tails[i].then(run, run);
  u.tails[i] = p.catch(() => {});
  return p;
}
async function firstOf(servers, what) {
  const why = [];
  for (const u of servers) try { return await what(u); } catch (e) { const s = `${new URL(u.url).host}: ${e.name === 'TimeoutError' ? 'no answer in time' : e.message}`; why.push(s); log('! ' + s); }
  throw new Refusal(503, why.join('; ') || 'nobody to ask for this part of the world', 600);
}

// ---------- what is kept ----------
const pending = new Map();
// The answer kept under `key`, else what `make` brings (once, however many wait for it). When that
// fails, an old answer is better than none.
async function kept(key, make) {
  const f = join(CACHE, key);
  let old = null;
  try { old = await stat(f); } catch { /* none yet */ }
  if (old && Date.now() - old.mtimeMs < C.cacheDays * 864e5) { count.cached++; return readFile(f); }
  if (!pending.has(key)) pending.set(key, (async () => {
    try {
      const data = await pack(await make(), { level: 6 });
      await writeFile(f + '.part', data); await rename(f + '.part', f);
      count.fetched++; if (Date.now() - pruned > 6e5) { pruned = Date.now(); prune().catch(e => log('! prune: ' + e.message)); }
      return data;
    } catch (e) {
      count.failed++;
      if (!old) throw e;
      count.stale++;
      const soon = new Date(Date.now() - C.cacheDays * 864e5 + 6 * 36e5);
      await utimes(f, soon, soon);          // asked again in six hours
      return readFile(f);
    } finally { pending.delete(key); }
  })());
  return pending.get(key);
}
let pruned = 0;                                  // not with every tile: it looks at all that is kept
const OURS = /^(map|place|tile)-[\w.-]+\.gz$/;
async function prune() {
  const l = [];
  for (const n of await readdir(CACHE)) if (OURS.test(n)) { const s = await stat(join(CACHE, n)); l.push({ n, size: s.size, at: s.mtimeMs }); }
  let sum = l.reduce((a, q) => a + q.size, 0);
  l.sort((a, b) => a.at - b.at);
  for (const q of l) { if (sum <= C.cacheGB * 1e9) break; await unlink(join(CACHE, q.n)); sum -= q.size; }
}

// ---------- the questions ----------
// Everyone near the same place gets the same square: a middle on a grid, one of a few sizes.
function square(lat, lon, half) {
  const a = Math.round(lat / STEP) * STEP, o = Math.round(lon / STEP) * STEP, size = SIZES.find(s => s >= half);
  const m = size + MARGIN, phi = a * Math.PI / 180, w = 1 - 0.00669437999 * Math.sin(phi) ** 2;
  const dLat = m / (6378137 * (1 - 0.00669437999) / w ** 1.5) * 180 / Math.PI, dLon = m / (6378137 / Math.sqrt(w) * Math.cos(phi)) * 180 / Math.PI;
  const around = k => [a - k * dLat, o - k * dLon, a + k * dLat, o + k * dLon];
  return { key: `${a.toFixed(3)}_${o.toFixed(3)}_${size}`, box: around(1), wide: around(3) };         // wide: names of districts
}
const list = b => b.map(v => v.toFixed(7)).join(',');
function map(p) {
  const lat = Number(p.get('lat') ?? NaN), lon = Number(p.get('lon') ?? NaN), half = Number(p.get('half') ?? NaN), q = p.get('q') ?? '1';
  if (!(Math.abs(lat) <= 85 && Math.abs(lon) <= 180 && half > 0 && half <= SIZES.at(-1))) throw new Refusal(400, 'lat, lon and half (m, up to 2000) are needed');
  if (!Object.hasOwn(QUERIES, q)) throw new Refusal(400, 'this server is older than the game');
  const { key, box, wide } = square(lat, lon, half);
  const able = C.overpass.filter(u => knows(u, box));
  return () => kept(`map-${q}-${key}.gz`, () => firstOf(able, async u => {
    const t = Date.now();
    const b = await ask(u, u.url, { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body: 'data=' + encodeURIComponent(QUERIES[q].replaceAll('{bbox}', list(box)).replaceAll('{wide}', list(wide))) }, 200);
    // Overpass reports a failure at the end of an answer that looks fine.
    if (b.subarray(0, 200).toString().trimStart()[0] !== '{' || /"remark".*(runtime error|timed out|out of memory)/i.test(b.subarray(-2000).toString())) throw new Error('server overloaded');
    // A database of one region says "nothing" of every other place. The next one may know better.
    if (u !== able.at(-1) && !/"type":\s*"way"/.test(b)) throw new Error(`knows nothing of ${key}`);
    log(`map ${key}: ${new URL(u.url).host}, ${(b.length / 1e6).toFixed(1)} MB in ${((Date.now() - t) / 1000).toFixed(1)} s`);
    return b;
  }));
}
function search(p) {
  const text = (p.get('text') ?? '').trim().replace(/\s+/g, ' '), lang = /^[a-z]{2}$/.test(p.get('lang') ?? '') ? p.get('lang') : 'en';
  if (!text || text.length > 120) throw new Refusal(400, 'text is needed, up to 120 letters');
  const key = createHash('sha256').update(lang + '|' + text.toLowerCase()).digest('hex').slice(0, 32);
  return () => kept(`place-${key}.gz`, () => firstOf(C.nominatim, async u => {
    const l = JSON.parse(await ask(u, `${u.url}?format=jsonv2&limit=1&addressdetails=1&accept-language=${lang}&q=${encodeURIComponent(text)}`, {}, 20));
    const r = l[0];
    // A server of one region finds nothing elsewhere: the next one may.
    if (!r && u !== C.nominatim.at(-1)) throw new Error('not known there');
    return found(r && { ...r, name: '' });
  }));
}

const found = r => Buffer.from(JSON.stringify(r?.lat ? { lat: +r.lat, lon: +r.lon, title: String(r.name || r.display_name).split(',')[0], country: r.address?.country_code ?? null } : {}));
// The quarter or village around a point (zoom 12: no street), for a place that was pointed at. Rounded to some 100 m.
function name(p) {
  const lat = Number(p.get('lat') ?? NaN), lon = Number(p.get('lon') ?? NaN), lang = /^[a-z]{2}$/.test(p.get('lang') ?? '') ? p.get('lang') : 'en';
  if (!(Math.abs(lat) <= 85 && Math.abs(lon) <= 180)) throw new Refusal(400, 'lat and lon are needed');
  const a = lat.toFixed(3), o = lon.toFixed(3);
  return () => kept(`place-at-${lang}_${a}_${o}.gz`, () => firstOf(C.nominatim, async u =>
    found(JSON.parse(await ask(u, `${u.url.replace(/search$/, 'reverse')}?format=jsonv2&zoom=12&addressdetails=1&accept-language=${lang}&lat=${a}&lon=${o}`, {}, 20)))));
}
// Pictures for the map one chooses a place on: only what somebody looks at, kept for cacheDays.
function tile(way) {
  const [z, x, y] = way.split('/').slice(1).map(Number);
  if (z > 18 || x >= 2 ** z || y >= 2 ** z) throw new Refusal(404, 'no such tile');
  return () => kept(`tile-${z}_${x}_${y}.gz`, () => firstOf(C.tiles, async u => {
    const b = await ask(u, u.url.replace('{z}', z).replace('{x}', x).replace('{y}', y), {}, 15);
    if (b.readUInt32BE(0) !== 0x89504e47) throw new Error('no PNG');
    return b;
  }));
}

// ---------- who asks ----------
// So many requests an hour per address, refilled steadily. Addresses are kept in memory only.
const buckets = new Map();
function allow(kind, ip, perHour) {
  const now = Date.now(), k = kind + ip, b = buckets.get(k) ?? { left: perHour, at: now };
  b.left = Math.min(perHour, b.left + (now - b.at) / 36e5 * perHour); b.at = now;
  buckets.set(k, b);
  if (b.left < 1) throw new Refusal(429, 'too many requests, try again later', Math.ceil((1 - b.left) * 3600 / perHour));
  b.left--;
}
setInterval(() => { for (const [k, b] of buckets) if (Date.now() - b.at > 36e5) buckets.delete(k); }, 6e5).unref();

const server = createServer(async (req, res) => {
  const send = (code, body, head = {}) => { res.writeHead(code, { 'Content-Type': 'application/json; charset=utf-8', 'X-Content-Type-Options': 'nosniff', ...head }); res.end(req.method === 'HEAD' ? undefined : body); };
  try {
    if (req.method !== 'GET' && req.method !== 'HEAD') throw new Refusal(405, 'GET only');
    const url = new URL(req.url, 'http://x'), way = url.pathname.match(/\/v1\/(map|search|name|health|tile(?:\/\d{1,8}){3})(?:\.png)?$/)?.[1];
    // The last entry is the one our own proxy wrote; what stands before it anyone can claim.
    const ip = C.behindProxy && req.headers['x-forwarded-for']?.split(',').at(-1).trim() || req.socket.remoteAddress;
    if (way === 'health') return send(200, JSON.stringify({ ok: true, queries: Object.keys(QUERIES), ...count, today: OTHERS.map(u => ({ host: new URL(u.url).host, used: u.used, perDay: u.perDay ?? null })) }));
    if (!way) throw new Refusal(404, 'nothing here');
    const kind = way.startsWith('tile') ? 'tile' : way === 'map' ? 'map' : 'search';
    const get = kind === 'tile' ? tile(way) : way === 'map' ? map(url.searchParams) : way === 'name' ? name(url.searchParams) : search(url.searchParams);
    allow(kind, ip, { map: C.mapsPerHour, search: C.searchesPerHour, tile: C.tilesPerHour }[kind]);
    count[{ map: 'maps', search: 'searches', tile: 'tiles' }[kind]]++;
    const data = await get();
    if (kind === 'tile') return send(200, gunzipSync(data), { 'Content-Type': 'image/png', 'Cache-Control': `public, max-age=${Math.min(C.cacheDays, 7) * 86400}` });
    if (/\bgzip\b/.test(req.headers['accept-encoding'] ?? '')) send(200, data, { 'Content-Encoding': 'gzip', 'Content-Length': data.length, Vary: 'Accept-Encoding' });
    else send(200, gunzipSync(data), { Vary: 'Accept-Encoding' });
  } catch (e) {
    if (e instanceof Refusal) { count.refused++; send(e.code, JSON.stringify({ error: e.message }), e.wait ? { 'Retry-After': String(e.wait) } : {}); }
    else { log('! ' + (e.stack ?? e)); if (!res.headersSent) send(500, '{"error":"server error"}'); else res.destroy(); }
  }
});
server.requestTimeout = 30000;
if (!C.contact && OTHERS.some(u => u.perDay)) log('! "contact" is empty: public servers want to know whom to write to');
server.listen(C.port, C.host, () => log(`listening on ${C.host}:${C.port}, ${CACHE}`));
for (const s of ['SIGINT', 'SIGTERM']) process.on(s, () => { server.close(() => process.exit(0)); setTimeout(() => process.exit(0), 3000).unref(); });

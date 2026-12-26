// Fetches the cities that come with the game as OpenStreetMap data (godot/cities/<id>.osm.gz and
// cities.json). The game builds a map from them when one is chosen: seconds, and no network.
//
//   node tools/fetch-cities.mjs [--server http://127.0.0.1:8790] [id ...]
//
// The data comes from a map server (server/map-server.mjs), one city after the other.
import { writeFileSync, mkdirSync } from 'node:fs';
import { gzipSync } from 'node:zlib';
import { fileURLToPath } from 'node:url';

const HALF = 500;      // m; phones build no more than that
const CITIES = [       // id, title, country, latitude, longitude
  ['amsterdam', 'Amsterdam', 'nl', 52.3731, 4.8926], ['barcelona', 'Barcelona', 'es', 41.3900, 2.1650], ['berlin', 'Berlin', 'de', 52.5215, 13.4110], ['hamburg', 'Hamburg', 'de', 53.5462, 9.9880], ['karlsruhe', 'Karlsruhe', 'de', 49.0073, 8.4190],
  ['london', 'London', 'gb', 51.5115, -0.1260], ['munich', 'Munich', 'de', 48.1374, 11.5755], ['new-york', 'New York', 'us', 40.7075, -74.0090], ['paris', 'Paris', 'fr', 48.8650, 2.3300],
  ['rome', 'Rome', 'it', 41.8955, 12.4823], ['san-francisco', 'San Francisco', 'us', 37.7950, -122.4050], ['sydney', 'Sydney', 'au', -33.8650, 151.2090], ['tokyo', 'Tokyo', 'jp', 35.6595, 139.7005],
  ['tuebingen', 'Tübingen', 'de', 48.5203, 9.0553], ['vienna', 'Vienna', 'at', 48.2085, 16.3721], ['zurich', 'Zurich', 'ch', 47.3725, 8.5410]];
// What the generator never looks at, and what is nobody's business.
const DROP = /^(phone|fax|email|website|url|image|source|note|fixme|description|inscription|wikidata|wikipedia|operator|check_date|survey|created_by|contact|payment|brand|toilets|diet|internet_access|old_name|alt_name|official_name|short_name|loc_name|addr|name:(?!en$|de$).*)(:|$)/;
const KEEP = /^addr:street$/;

const args = process.argv.slice(2), at = args.indexOf('--server'), server = at < 0 ? 'http://127.0.0.1:8790' : args.splice(at, 2)[1];
const dir = fileURLToPath(new URL('../godot/cities/', import.meta.url));
mkdirSync(dir, { recursive: true });
for (const [id, title, country, lat, lon] of CITIES.filter(c => !args.length || args.includes(c[0]))) {
  const r = await fetch(`${server}/v1/map?lat=${lat}&lon=${lon}&half=${HALF}&q=1`);
  if (!r.ok) { console.error(id, r.status, await r.text()); process.exitCode = 1; continue; }
  const m = await r.json();
  for (const e of m.elements) {
    if (e.tags) { for (const k of Object.keys(e.tags)) if (DROP.test(k) && !KEEP.test(k)) delete e.tags[k]; if (!Object.keys(e.tags).length) delete e.tags; }
    if (e.lat) { e.lat = +e.lat.toFixed(7); e.lon = +e.lon.toFixed(7); }
  }
  const b = gzipSync(JSON.stringify({ osm3s: m.osm3s && { timestamp_osm_base: m.osm3s.timestamp_osm_base, copyright: m.osm3s.copyright }, elements: m.elements }), { level: 9 });
  writeFileSync(dir + id + '.osm.gz', b);
  console.log(id, m.elements.length, 'things,', Math.round(b.length / 1024), 'KB');
}
writeFileSync(dir + 'cities.json', '[\n' + CITIES.map(([id, title, country, lat, lon]) => '  ' + JSON.stringify({ id, title, country, lat, lon, half: HALF })).join(',\n') + '\n]\n');

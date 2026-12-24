// Paints what walls collect: node tools/make-graffiti.mjs
// Writes tools/paint/graffiti.png, 4 x 4 pictures of 256 px on nothing: ten graffiti, six walls of torn
// posters. Then run tools/paint-textures.py, which packs them behind the street furniture; the walls are
// surface.gdshaderinc's business. All names are made up.
import { createRequire } from 'node:module';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
const { chromium } = createRequire(import.meta.url)('playwright');
let seed = 11;
const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647, of = l => l[Math.floor(rnd() * l.length)];
const face = (n, f) => `@font-face{font-family:${n};src:url(data:font/woff2;base64,${readFileSync(new URL(`../godot/assets/fonts/${f}.woff2`, import.meta.url)).toString('base64')})}`;
const css = [face('B', 'bangers'), face('P', 'signs/pacifico'), face('L', 'signs/lobster'), face('R', 'signs/righteous'), face('S', 'signs/alfa-slab-one'), face('T', 'signs/bebas-neue')].join('');
const drips = (c, x0, x1, y, n) => Array.from({ length: n }, () => { const x = x0 + rnd() * (x1 - x0), l = 12 + rnd() * 46; return `<path d="M${x} ${y} v${l}" stroke="${c}" stroke-width="${2 + rnd() * 2.5}" stroke-linecap="round"/><circle cx="${x}" cy="${y + l}" r="2.6" fill="${c}"/>`; }).join('');
const mist = (c, n) => Array.from({ length: n }, () => `<circle cx="${20 + rnd() * 216}" cy="${50 + rnd() * 160}" r="${0.6 + rnd() * 1.4}" fill="${c}" opacity="0.7"/>`).join('');
// Letters one by one, each a little off.
const word = (t, font, size, draw, gap) => { const w = gap * (t.length - 1); return [...t].map((ch, i) => `<g transform="translate(${128 - w / 2 + i * gap} ${150 + (rnd() - 0.5) * 22}) rotate(${(rnd() - 0.5) * 22})">${draw(ch, font, size)}</g>`).join(''); };
const throwUp = (t, a, b, line, gap) => mist(a, 60) + word(t, 'B', 96, (ch, f, s) => `<text font-family="${f}" font-size="${s}" text-anchor="middle" stroke="${line}" stroke-width="17" stroke-linejoin="round" fill="${line}" dx="5" dy="6">${ch}</text>`, gap)
  + word(t, 'B', 96, (ch, f, s) => `<text font-family="${f}" font-size="${s}" text-anchor="middle" stroke="${line}" stroke-width="13" stroke-linejoin="round" paint-order="stroke" fill="url(#${a.slice(1)}${b.slice(1)})">${ch}</text>`, gap) + drips(line, 50, 206, 158, 5);
const grads = [['#ff4fa0', '#ffd23f'], ['#36d1dc', '#2a5bd7'], ['#c7f464', '#1f9e6b'], ['#f2f2f2', '#9aa4b0'], ['#ff7b2e', '#d6202c']];
const tag = (t, f, s, c, r) => `<g transform="rotate(${r} 128 128)"><text x="128" y="150" text-anchor="middle" font-family="${f}" font-size="${s}" fill="${c}" stroke="${c}" stroke-width="2.5">${t}</text><path d="M${40 + rnd() * 20} ${172 + rnd() * 8} q80 ${-14 + rnd() * 28} 168 -6" stroke="${c}" stroke-width="6" fill="none" stroke-linecap="round"/></g>` + drips(c, 60, 196, 156, 4) + mist(c, 26);
const G = [
  throwUp('MOTZ', ...grads[0], '#1a1020', 54), throwUp('KRAM', ...grads[1], '#0c1330', 54), throwUp('SUV', ...grads[2], '#0f2018', 68), throwUp('OMA', ...grads[3], '#15171b', 72),
  throwUp('NEIN', ...grads[4], '#fff4e0', 52), tag('Zoff', 'P', 78, '#15151a', -9), tag('no brakes', 'L', 50, '#c51f2a', -5), tag('RUHE', 'T', 104, '#e8e8e2', 4),
  tag('kaputt.', 'P', 56, '#2447b8', -12), tag('EAT THE SUVs', 'T', 54, '#101014', -3) + tag('ok', 'P', 40, '#d0432f', 14),
];
const sheet = (x, y, w, h, r, bg, ink, big, small, font) => { let d = `M0 0`; for (let i = 1; i <= 8; i++) d += ` L${w * i / 8} ${rnd() < 0.3 ? rnd() * 14 : rnd() * 3}`; for (let i = 1; i <= 8; i++) d += ` L${w - rnd() * 4} ${h * i / 8}`; for (let i = 7; i >= 0; i--) d += ` L${w * i / 8} ${h - (rnd() < 0.45 ? rnd() * h * 0.28 : rnd() * 3)}`;
  return `<g transform="translate(${x} ${y}) rotate(${r})"><path d="${d} Z" fill="#fff9" transform="translate(-3 -3)"/><path d="${d} Z" fill="${bg}"/><g clip-path="inset(0)"><circle cx="${w * 0.5}" cy="${h * 0.62}" r="${w * 0.3}" fill="${ink}" opacity="0.28"/><text x="${w / 2}" y="${h * 0.3}" font-family="${font}" font-size="${w * 0.3}" textLength="${w * 0.84}" lengthAdjust="spacingAndGlyphs" text-anchor="middle" fill="${ink}">${big}</text><text x="${w / 2}" y="${h * 0.45}" font-family="T" font-size="${w * 0.13}" text-anchor="middle" fill="${ink}">${small}</text></g>${rnd() < 0.7 ? `<path d="M${w * 0.55} ${h} L${w * (0.7 + 0.2 * rnd())} ${h * (0.4 + 0.3 * rnd())} L${w} ${h * (0.5 + 0.3 * rnd())} L${w} ${h} Z" fill="#cfc7b4"/>` : ''}</g>`; };
const BILLS = [['BASS', 'fri · cellar', 'S'], ['LOST CAT', 'answers to no one', 'T'], ['CIRCUS', 'one elephant (retired)', 'L'], ['TECHNO', 'sat 23:00 till tue', 'R'], ['FLOHMARKT', 'every sunday', 'S'], ['VOTE', 'for somebody', 'T'], ['JAZZ', 'bring a chair', 'L'], ['WRESTLING', 'horst vs. gravity', 'B']];
const INKS = [['#d9482b', '#fff3d6'], ['#f0c93a', '#1a1a1a'], ['#24406e', '#f4ead2'], ['#e9e2d0', '#a3202a'], ['#1f1f24', '#ff5fb4'], ['#3c8a63', '#fff7dc'], ['#e9e2d0', '#1c1c22']];
for (let k = 0; k < 6; k++) {
  let s = ''; const n = 3 + Math.floor(rnd() * 2);
  for (let j = 0; j < 2; j++) for (let i = 0; i < n; i++) { if (j === 0 && rnd() < 0.35) continue; const w = 236 / n, [b, i_] = of(INKS), [t, u, f] = of(BILLS); s += sheet(10 + i * w + (rnd() - 0.5) * 8, j ? 130 : 24 + rnd() * 10, w * (0.94 + 0.12 * rnd()), 104 + rnd() * 10, (rnd() - 0.5) * 7, b, i_, t, u, f); }
  G.push(s);
}
const defs = grads.map(([a, b]) => `<linearGradient id="${a.slice(1)}${b.slice(1)}" x1="0" y1="0" x2="0" y2="1"><stop offset=".25" stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient>`).join('');
const browser = await chromium.launch();
try {
  const page = await browser.newPage({ viewport: { width: 1024, height: 1024 } });
  await page.setContent(`<style>${css} body{margin:0;background:transparent}</style><svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024"><defs>${defs}</defs>${G.map((s, i) => `<svg x="${i % 4 * 256}" y="${Math.floor(i / 4) * 256}" width="256" height="256" viewBox="0 0 256 256" fill="none">${s}</svg>`).join('')}</svg>`);
  await page.evaluate(() => document.fonts.ready);
  await page.screenshot({ path: fileURLToPath(new URL('./paint/graffiti.png', import.meta.url)), omitBackground: true });
} finally { await browser.close(); }

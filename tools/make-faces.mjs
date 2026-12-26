// Draws the portraits of the dialog box: node tools/make-faces.mjs [folder]
// Vector drawings in ink, flat colour, one hard shadow and dots, lit from the left; the folder is
// godot/assets/faces unless given. A PNG painted by hand can replace any of them.
import { mkdirSync } from 'node:fs';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
const { chromium } = createRequire(import.meta.url)('playwright');

const out = process.argv[2] || fileURLToPath(new URL('../godot/assets/faces', import.meta.url));
const INK = '#15110f';
const line = (d, w = 4, c = INK) => `<path d="${d}" fill="none" stroke="${c}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"/>`;
const fill = (d, c, w = 4) => `<path d="${d}" fill="${c}"${w ? ` stroke="${INK}" stroke-width="${w}" stroke-linejoin="round"` : ''}/>`;
const both = (f) => f + `<g transform="translate(256 0) scale(-1 1)">${f}</g>`;

/** Head: half width at the temples, at the jaw, of the chin; where the chin ends. */
const head = (w, jaw, chin, end) => `M128 46 C${128 - w * 0.7} 46 ${128 - w} 66 ${128 - w} 102 C${128 - w} 126 ${128 - jaw} 138 ${128 - jaw * 0.9} 152 C${128 - jaw * 0.75} ${end - 6} ${128 - chin} ${end} 128 ${end} C${128 + chin} ${end} ${128 + jaw * 0.75} ${end - 6} ${128 + jaw * 0.9} 152 C${128 + jaw} 138 ${128 + w} 126 ${128 + w} 102 C${128 + w} 66 ${128 + w * 0.7} 46 128 46 Z`;
/** The body below the head, `w` half the width of the shoulders. */
const chest = (w, y = 204) => `M${128 - w} 262 C${128 - w} ${y + 22} ${128 - w + 14} ${y + 10} 100 ${y} L156 ${y} C${128 + w - 14} ${y + 10} ${128 + w} ${y + 22} ${128 + w} 262 Z`;

function person(p) {
  const h = head(...p.head), end = p.head[3], w = p.head[0];
  const ey = 110, ex = p.eyes?.x ?? 21, open = p.eyes?.open ?? 7, iris = p.eyes?.iris ?? '#3a2a1c';
  const eye = (x, s) => {
    const l = x - 13, r = x + 13, lid = `M${l} ${ey + 2} Q${x - 2 * s} ${ey - open * 1.5} ${r} ${ey + (s > 0 ? -1 : 1)}`;
    return fill(`${lid} Q${x} ${ey + open} ${l} ${ey + 2} Z`, s > 0 ? '#cfc7bd' : '#f3ede2', 0)
      + `<circle cx="${x}" cy="${ey - 1}" r="${Math.min(6, open)}" fill="${iris}"/><circle cx="${x}" cy="${ey - 1}" r="2.8" fill="${INK}"/><circle cx="${x - 2}" cy="${ey - 3}" r="1.7" fill="#fff"/>`
      + line(lid, 4.5) + line(`M${l + 5} ${ey + open - 1} Q${x} ${ey + open + 2} ${r - 5} ${ey + open - 2}`, 1.8);
  };
  const brow = p.brow ?? { c: p.hair, w: 7, d: [2, -4, 1] };
  const b = (s) => `M${128 + s * (ex - 14)} ${92 + brow.d[0]} Q${128 + s * ex} ${90 + brow.d[1]} ${128 + s * (ex + 16)} ${93 + brow.d[2]}`;
  return (p.behind ?? '')
    + fill(`M103 150 L100 214 L156 214 L153 150 Z`, p.skin[1]) + fill(`M103 ${end - 10} Q128 ${end + 18} 153 ${end - 10} L154 ${end + 14} Q128 ${end + 30} 102 ${end + 4} Z`, p.skin[2], 0)
    + p.clothes
    + both(fill(`M${128 - w + 3} 100 C${128 - w - 13} 90 ${128 - w - 12} 124 ${128 - w + 5} 130 Z`, p.skin[1]))
    + fill(h, p.skin[0])
    + `<clipPath id="face"><path d="${h}"/></clipPath><g clip-path="url(#face)">`
    + fill(`M134 40 L142 82 L136 96 L141 124 L148 134 L138 142 L143 152 L134 162 L132 200 L220 200 L220 40 Z`, p.skin[1], 0)
    + fill(`M${128 + w - 9} 60 C${128 + w - 14} 110 ${128 + w * 0.62} 140 140 ${end - 3} L150 200 L230 200 L230 60 Z`, p.skin[2], 0)
    + (p.skinMarks ?? '') + '</g>'
    + eye(128 - ex, -1) + eye(128 + ex, 1)
    + line(b(-1), brow.w, brow.c) + line(b(1), brow.w, brow.c)
    + fill(`M130 104 L${141 + (p.nose ?? 0)} 131 L128 135 Z`, p.skin[2], 0) + line(`M${118 - (p.nose ?? 0)} 130 Q120 136 127 135 Q136 137 ${139 + (p.nose ?? 0)} 129`, 3)
    + p.mouth + (p.lines ?? '') + `<path d="${h}" fill="none" stroke="${INK}" stroke-width="4.5"/>` + (p.front ?? '');
}

const PEOPLE = {
  // Rosa Lindt: a headset, reading glasses, no illusions.
  dispatch: { bg: ['#c9694d', '#7d3322'], art: person({
    head: [46, 38, 15, 172], skin: ['#efc3a2', '#cf9474', '#a4664d'], hair: '#8f8a88',
    behind: fill('M128 8 C104 6 98 28 108 40 L150 40 C158 26 152 8 128 8 Z', '#c9c5c2') + line('M112 20 Q128 30 146 18 M110 31 Q128 38 148 29', 2.5) + fill('M72 112 C66 56 92 32 128 32 C164 32 190 56 184 112 L172 134 L84 134 Z', '#b9b4b1'),
    clothes: fill(chest(84), '#8c3f2d') + fill('M100 204 L128 246 L156 204 L148 198 L128 222 L108 198 Z', '#f0e6d4') + line('M84 226 L96 262 M172 226 L160 262', 3),
    eyes: { open: 6, iris: '#4d6b7a' }, brow: { c: '#6d6664', w: 5, d: [3, -4, 5] },
    mouth: line('M111 152 Q128 147 146 153', 4) + line('M118 160 Q128 163 138 160', 2.5) + line('M108 149 l-4 5 M149 150 l4 6', 2),
    lines: line('M100 136 Q103 146 98 154 M156 136 Q153 146 159 154', 2.2) + line('M112 74 Q128 70 146 75 M116 66 Q128 63 140 67', 2) + line('M83 108 l-5 -4 M83 113 l-6 2 M173 108 l5 -4', 1.8),
    front: fill('M80 98 C78 66 98 42 130 40 C160 42 180 66 176 98 C172 76 158 60 138 56 C112 58 88 72 80 98 Z', '#d6d2cf') + line('M92 74 Q104 54 128 48 M164 74 Q154 56 138 49', 2.5)
      + `<g fill="#ffffff30" stroke="#2b2326" stroke-width="4.5"><rect x="88" y="99" width="36" height="25" rx="8"/><rect x="132" y="99" width="36" height="25" rx="8"/></g>` + line('M124 107 Q128 103 132 107 M88 106 L80 103 M168 106 L176 103', 4, '#2b2326')
      + line('M78 104 C70 26 186 26 178 104', 7) + line('M78 102 C72 30 184 30 178 102', 2.5, '#777') + fill('M66 96 h16 v34 h-16 q-6 -17 0 -34 Z', '#33363d') + fill('M190 96 h-16 v34 h16 q6 -17 0 -34 Z', '#22242a') + line('M73 128 C74 152 88 162 106 160', 4.5) + fill('M102 154 h13 q4 5 0 11 h-13 Z', '#33363d', 3),
  }) },
  // Otto Kessler: flat cap, moustache, oil.
  garage: { bg: ['#5b8cce', '#22426f'], art: person({
    head: [50, 47, 24, 176], skin: ['#e6ab88', '#c07c5c', '#8f5240'], hair: '#c9c4bd', nose: 5,
    behind: fill('M76 116 L74 76 L182 76 L180 116 Z', '#a9a49e'),
    clothes: fill(chest(100, 200), '#2f5891') + fill('M98 202 L128 232 L158 202 L150 194 L128 214 L106 194 Z', '#d9d2c2') + fill('M62 216 L86 206 L102 262 L78 262 Z', '#3f70b3') + fill('M194 216 L170 206 L154 262 L178 262 Z', '#264a7c') + '<circle cx="90" cy="242" r="5" fill="#d8b24a" stroke="#15110f" stroke-width="2.5"/><circle cx="166" cy="242" r="5" fill="#b08c34" stroke="#15110f" stroke-width="2.5"/>',
    eyes: { open: 5, iris: '#3f5c74' }, brow: { c: '#d5d0c9', w: 9, d: [5, -2, 3] },
    skinMarks: fill('M84 128 q12 -4 17 4 q-2 10 -10 8 q-9 0 -7 -12 Z', '#3a2c28', 0) + line('M96 142 l9 5', 3, '#3a2c28'),
    mouth: line('M116 161 Q128 164 142 160', 3.5),
    lines: line('M92 122 Q98 126 104 123 M152 123 Q160 126 165 121', 2) + line('M99 134 Q94 144 97 156 M158 134 Q163 144 160 156', 2.2),
    front: fill('M128 138 C116 134 98 140 90 160 C102 164 118 160 128 153 C138 160 154 164 167 160 C158 140 140 134 128 138 Z', '#e4dfd8') + fill('M128 138 C140 134 158 140 167 160 C154 164 138 160 128 153 Z', '#b3ada5', 0) + line('M104 154 L112 146 M152 154 L144 146 M118 152 L121 144', 2)
      + fill('M68 86 C62 40 92 22 134 22 C176 22 196 48 188 84 Z', '#55606b') + fill('M140 22 C176 24 196 48 188 84 L150 84 Z', '#3c454e', 0) + fill('M64 88 C80 72 176 72 192 88 C184 100 160 90 128 90 C96 90 72 100 64 88 Z', '#454f59') + line('M128 24 L126 72 M98 30 L94 74 M160 30 L164 74', 2.2),
  }) },
  // Dex Okoro: racing jacket, goggles, a grin that has already won.
  runner: { bg: ['#6fc06f', '#22572a'], art: person({
    head: [45, 38, 17, 174], skin: ['#8f5a3c', '#6a3d28', '#46261a'], hair: '#1b1412', nose: 4,
    clothes: fill(chest(90), '#2f8a3c') + fill('M158 206 L200 220 L216 262 L128 262 L128 240 Z', '#1f6229', 0) + fill('M92 262 L96 208 L104 200 L120 262 Z', '#f1ead9') + fill('M98 200 L92 186 L108 190 L128 226 L148 190 L164 186 L158 200 L130 250 Z', '#1d1f22') + line('M128 230 V262', 4, '#c9c9c9'),
    eyes: { open: 8, iris: '#2a1710' }, brow: { c: '#130d0b', w: 7, d: [4, -5, -3] },
    mouth: fill('M107 146 Q128 154 152 141 Q148 163 128 163 Q112 161 107 146 Z', '#f6f0e6', 3.5) + line('M106 146 l-4 -3 M153 141 l4 -4', 3) + line('M120 169 Q128 171 137 168', 2.2),
    skinMarks: line('M160 84 l8 6 M157 88 l8 6', 2, '#8f5a3c'),
    front: fill('M81 92 C72 48 92 20 128 20 C166 20 184 48 175 92 C172 76 168 68 160 64 C140 58 114 58 96 64 C88 70 84 78 81 92 Z', '#1b1412') + ['92 48', '104 36', '118 29', '134 28', '149 34', '162 46', '110 50', '128 44', '146 50'].map((q) => `<circle cx="${q.split(' ')[0]}" cy="${q.split(' ')[1]}" r="6" fill="none" stroke="#4d3a33" stroke-width="2.5"/>`).join('')
      + fill('M80 60 C96 52 160 52 176 60 L178 78 C160 70 96 70 78 78 Z', '#20242a') + fill('M92 54 Q108 48 125 53 Q126 72 108 74 Q92 72 92 54 Z', '#ffb52e') + fill('M164 54 Q148 48 131 53 Q130 72 148 74 Q164 72 164 54 Z', '#e08a12') + line('M99 66 L109 55 M138 66 L148 55', 3.5, '#fff3cf')
      + '<circle cx="81" cy="133" r="4" fill="#ffd34d" stroke="#15110f" stroke-width="2"/>',
  }) },
  // Mira Aurel: a pencil behind the ear, no sleep.
  mira: { bg: ['#a594c9', '#4a3d66'], art: person({
    head: [43, 34, 12, 172], skin: ['#f0cdb6', '#cd9c8a', '#94695f'], hair: '#2c2130', nose: -2,
    behind: fill('M66 172 C54 96 66 30 128 28 C192 30 202 98 190 174 C176 182 166 176 162 164 L94 164 C88 178 78 182 66 172 Z', '#33263a'),
    clothes: fill(chest(78, 208), '#57467a') + fill('M97 190 Q128 206 159 190 L162 216 Q128 232 94 216 Z', '#6d5a96') + line('M106 200 V218 M120 204 V222 M136 204 V222 M150 200 V218', 2),
    eyes: { open: 8, iris: '#5b7f63' }, brow: { c: '#2c2130', w: 5, d: [-1, -3, 4] },
    skinMarks: `<g fill="#8d5f6b" opacity=".55"><ellipse cx="107" cy="121" rx="13" ry="5"/><ellipse cx="149" cy="121" rx="13" ry="5"/></g>`,
    mouth: fill('M115 151 Q123 146 128 149 Q134 146 142 151 Q129 160 115 151 Z', '#a3565a', 2.5) + line('M113 151 Q128 153 144 151', 2.5),
    lines: line('M96 122 Q107 128 117 121 M139 121 Q149 128 160 121', 1.8),
    front: fill('M72 124 C68 66 88 34 128 34 C172 34 188 70 182 124 C176 100 170 84 152 70 C138 80 116 84 100 80 C92 92 80 100 72 124 Z', '#3d2e46') + line('M100 80 C112 70 122 58 126 44 M152 70 C146 60 138 50 132 44 M84 90 C84 74 90 62 98 54', 2.5, '#6b5478') + line('M96 82 L90 104 M154 72 L166 98', 3)
      + `<g transform="translate(34 4) rotate(-40 150 92)"><rect x="138" y="87" width="68" height="9" fill="#f0b62f" stroke="#15110f" stroke-width="3"/><path d="M138 87 l-13 4.5 l13 4.5 Z" fill="#f3dcb5" stroke="#15110f" stroke-width="3"/><rect x="198" y="87" width="9" height="9" fill="#d8605a" stroke="#15110f" stroke-width="3"/></g>`,
  }) },
  // Ilse Brandt: collar up, badge, patience.
  ilse: { bg: ['#7e72d6', '#241d57'], art: Array.from({ length: 7 }, (_, i) => `<rect x="0" y="${8 + i * 26}" width="256" height="9" fill="#120e33" opacity=".5"/>`).join('') + person({
    head: [43, 38, 16, 173], skin: ['#ecc9b4', '#c09385', '#865f5c'], hair: '#b99b5e',
    behind: fill('M74 150 C62 90 72 34 128 32 C186 34 194 92 182 150 L166 156 L90 156 Z', '#a98a4e'),
    clothes: fill(chest(92), '#3b3a4a') + fill('M100 202 L128 234 L156 202 L150 196 L128 216 L106 196 Z', '#e9e6ea') + fill('M122 222 h12 l6 40 h-24 Z', '#2b2468') + fill('M98 186 L70 206 L96 262 L122 262 Z', '#55536a') + fill('M158 186 L186 206 L160 262 L134 262 Z', '#33313f')
      + fill('M84 228 l11 -4 l9 6 l-2 14 l-9 8 l-9 -9 Z', '#e8c04a', 3),
    eyes: { open: 5, iris: '#7f98b5' }, brow: { c: '#8f733c', w: 4.5, d: [2, -5, 0] },
    mouth: fill('M112 152 Q122 147 128 150 Q136 147 146 150 Q130 159 112 152 Z', '#8e2f3c', 2.5) + line('M110 152 Q128 154 148 149', 2.5),
    lines: line('M96 120 Q107 127 117 120 M139 120 Q149 127 160 120', 2) + line('M102 137 Q100 145 103 152 M154 137 Q156 145 154 150', 2),
    front: fill('M76 146 C64 84 78 36 122 34 C170 30 192 78 181 146 C176 112 172 84 150 64 C128 60 108 64 98 72 C86 90 84 116 76 146 Z', '#d9bd7c') + fill('M150 64 C172 84 176 112 181 146 C190 92 178 46 140 35 Z', '#a98a4e', 0) + line('M98 72 C104 58 116 46 134 38 M150 64 C146 54 140 46 134 38 M84 104 C84 82 90 64 104 50', 2.5) + '<circle cx="82" cy="134" r="4" fill="#f2eee6" stroke="#15110f" stroke-width="2"/>',
  }) },
  // Viktor Aurel: beige, rimless, certain.
  viktor: { bg: ['#dcbf5c', '#77601a'], art: [0, 1, 2, 3, 4].map((i) => line(`M-10 ${40 + i * 34} C40 ${10 + i * 34} 60 ${80 + i * 26} 120 ${40 + i * 30} S220 ${70 + i * 34} 270 ${20 + i * 40}`, 2.5, '#5b470f88')).join('') + line('M30 0 V256 M226 0 V256', 1.5, '#5b470f66') + person({
    head: [42, 34, 14, 180], skin: ['#ecd0b5', '#c39c80', '#8b6853'], hair: '#eeeae2', nose: 1,
    clothes: fill(chest(88), '#cdb78b') + fill('M158 206 L198 222 L216 262 L134 262 Z', '#a48f66', 0) + fill('M100 202 L128 238 L156 202 L148 192 L128 214 L108 192 Z', '#fbf7ee') + fill('M122 218 h12 l7 44 h-26 Z', '#6d5a22') + fill('M98 198 L82 214 L110 262 L122 262 Z', '#dcc89f') + fill('M158 198 L174 214 L146 262 L134 262 Z', '#b7a175') + line(chest(88).slice(0, -2), 4),
    eyes: { open: 6, iris: '#6d8ea3' }, brow: { c: '#f3efe7', w: 6, d: [2, -5, 2] },
    skinMarks: fill('M88 128 Q102 136 104 156 L92 150 Z', '#c39c80', 0),
    mouth: line('M112 156 Q128 159 145 154', 3.5) + line('M119 164 Q128 167 137 164', 2.2),
    lines: line('M110 74 Q128 70 146 74 M112 66 Q128 62 143 66', 2) + line('M102 138 Q98 150 103 160 M154 138 Q158 150 153 160', 2.4),
    front: fill('M82 104 C72 60 88 28 132 26 C172 28 186 62 174 104 C172 84 166 70 154 60 C134 52 112 52 100 62 C88 74 86 86 82 104 Z', '#f4f0e8') + fill('M154 60 C166 70 172 84 174 104 C182 66 172 38 146 28 Z', '#c3bdb2', 0) + line('M100 62 C104 46 118 36 134 32 M112 56 C118 46 130 40 146 40 M154 60 C156 52 154 46 150 40', 2.5)
      + `<g fill="#ffffff38" stroke="#3a3428" stroke-width="3.5"><circle cx="106" cy="111" r="16"/><circle cx="150" cy="111" r="16"/></g>` + line('M122 109 Q128 105 134 109 M90 109 L84 106 M166 109 L172 106', 3.5, '#3a3428') + line('M97 119 L110 101', 4, '#ffffffcc'),
  }) },
  // Mika Falk: courier's cap, hood, the strap of the bag.
  self: { bg: ['#ffa04d', '#9c3f05'], art: person({
    head: [44, 38, 17, 173], skin: ['#e9b793', '#bd8364', '#865645'], hair: '#3a2820',
    behind: fill('M74 134 C66 70 84 40 128 40 C172 40 190 70 182 134 L170 140 L86 140 Z', '#33231c') + fill('M66 212 C62 160 88 148 128 148 C168 148 194 160 190 212 Z', '#3d434b'),
    clothes: fill(chest(88), '#5a626d') + fill('M158 206 L200 220 L216 262 L136 262 Z', '#434a53', 0) + fill('M98 200 C92 186 100 182 106 186 L128 222 L150 186 C156 182 164 186 158 200 L130 248 Z', '#6d7682') + line('M114 226 V250 M142 226 V246', 4, '#f1eadb') + fill('M60 212 L78 206 L190 262 L160 262 Z', '#ff7a1a') + line('M82 222 L170 262', 2.2, '#8c3d05'),
    eyes: { open: 7, iris: '#5a4128' }, brow: { c: '#2f2019', w: 7, d: [4, -3, 1] },
    skinMarks: fill('M84 142 Q100 150 110 145 Q128 138 146 145 Q158 150 172 140 L172 190 L84 190 Z', '#6b483a', 0).replace('/>', ' opacity=".28"/>'),
    mouth: line('M112 153 Q126 156 145 149', 4) + line('M120 161 Q128 164 137 160', 2.2) + line('M146 149 l4 -3', 3),
    front: fill('M91 128 h17 v7 h-17 Z', '#f0dcb8', 2.2).replace('<path', '<path transform="rotate(12 99 131)"')
      + fill('M74 84 C68 40 94 18 130 18 C168 18 190 42 182 84 Z', '#ff7a1a') + fill('M140 19 C170 22 190 44 182 84 L152 84 Z', '#c4530a', 0) + fill('M70 86 C92 66 164 66 186 86 C182 98 160 88 128 88 C96 88 74 98 70 86 Z', '#d95f0e') + fill('M112 36 h32 v24 h-32 Z', '#f6efe0', 3) + line('M118 53 l7 -10 l6 7 l5 -8 l3 10', 3) + '<circle cx="130" cy="18" r="4" fill="#c4530a" stroke="#15110f" stroke-width="2.5"/>',
  }) },
  // Any passenger: a hat, a scarf, a watch to look at.
  fare: { bg: ['#e0c060', '#6b5312'], art: person({
    head: [45, 38, 15, 172], skin: ['#d9a583', '#b27c5c', '#865540'], hair: '#4a3628', nose: 5,
    clothes: fill(chest(86), '#4b4f63') + fill('M88 196 Q128 226 170 194 L176 214 Q128 244 82 216 Z', '#b0413a') + fill('M142 222 L170 212 L176 262 L148 262 Z', '#8d2f2a') + line('M96 262 V230 M108 208 Q128 218 152 206', 3),
    eyes: { open: 6, iris: '#4b5b3a' }, brow: { c: '#3a2a20', w: 6, d: [4, -4, 2] },
    mouth: line('M112 154 Q128 151 145 156', 3.5) + line('M120 162 Q128 164 136 162', 2.2),
    lines: line('M99 136 Q102 146 97 154 M157 136 Q154 146 160 154', 2.2),
    front: fill('M82 92 C82 72 94 66 128 66 C162 66 174 72 175 92 C166 80 150 76 128 76 C106 76 92 80 82 92 Z', '#4a3628') + fill('M84 70 C80 26 100 16 128 18 C158 16 178 28 173 70 Z', '#33343c') + fill('M84 58 H174 V72 H84 Z', '#8c6a2c') + fill('M58 74 C86 62 170 62 200 74 C196 86 164 80 128 80 C92 80 62 86 58 74 Z', '#26272e'),
  }) },
  // The head elf: a green cap with a bell, ears, no patience.
  elf: { bg: ['#d9483a', '#5c1512'], art: person({
    head: [44, 34, 11, 170], skin: ['#efc4a0', '#c48c6a', '#8c5a44'], hair: '#b5562a', nose: 7,
    behind: fill('M88 100 L40 74 Q46 116 90 128 Z', '#efc4a0') + fill('M168 100 L216 74 Q210 116 166 128 Z', '#c48c6a'),
    clothes: fill(chest(82), '#2f8f4a') + fill('M158 206 L196 222 L210 262 L136 262 Z', '#1c5c30', 0) + fill('M80 206 L104 194 L116 214 L128 200 L140 214 L152 194 L176 206 L164 232 L146 218 L128 238 L110 218 L92 232 Z', '#f2ead8') + '<circle cx="128" cy="248" r="6" fill="#e6b93a" stroke="#15110f" stroke-width="3"/>',
    eyes: { open: 6, iris: '#3f7a4a' }, brow: { c: '#9c4520', w: 8, d: [6, -5, -2] },
    mouth: line('M112 152 Q128 147 146 152', 4) + line('M120 160 Q128 163 137 160', 2.2),
    lines: line('M100 134 Q102 144 98 150 M156 134 Q154 144 159 150', 2.2) + line('M124 84 l3 8 M133 84 l-2 8', 2.6),
    front: fill('M82 86 C78 40 104 12 150 18 C190 22 214 48 220 92 C204 70 192 64 176 66 L174 86 Z', '#2f8f4a') + fill('M150 18 C190 22 214 48 220 92 C204 70 192 64 176 66 L174 86 L156 86 C164 60 160 36 150 18 Z', '#1c5c30', 0) + fill('M76 72 C100 60 156 60 180 72 L178 94 C156 82 100 82 78 94 Z', '#f2ead8') + '<circle cx="220" cy="98" r="10" fill="#e6b93a" stroke="#15110f" stroke-width="4"/>',
  }) },
  // The buyer: silver hair, tinted glasses, a list.
  buyer: { bg: ['#4fb0a8', '#123f3c'], art: person({
    head: [46, 40, 18, 174], skin: ['#c98f6c', '#9c6546', '#744630'], hair: '#d8d5cf', nose: 6,
    clothes: fill(chest(94), '#e9e2d0') + fill('M60 214 L104 200 L122 262 L56 262 Z', '#1f3f4a') + fill('M196 214 L152 200 L134 262 L200 262 Z', '#142c34') + line('M128 214 V262', 3) + '<circle cx="128" cy="222" r="5" fill="#d8b24a" stroke="#15110f" stroke-width="2.5"/>',
    eyes: { open: 4, iris: '#20201c' }, brow: { c: '#b9b5ae', w: 8, d: [3, -2, 3] },
    mouth: line('M112 156 Q130 160 148 151', 3.5) + line('M148 151 l5 -4', 3),
    lines: line('M96 138 Q93 148 98 158 M160 138 Q163 148 158 158', 2.2),
    front: fill('M80 96 C70 44 98 22 132 22 C168 22 188 50 176 96 C174 78 164 64 150 56 C130 62 100 56 90 66 C84 74 82 84 80 96 Z', '#dedbd5') + line('M96 58 Q116 34 150 32 M108 60 Q130 44 164 48', 2.5) + fill('M88 102 H124 Q124 126 106 126 Q90 126 88 102 Z', '#5a3a1ccc') + fill('M132 102 H168 Q166 126 150 126 Q132 126 132 102 Z', '#5a3a1ccc') + line('M124 106 Q128 103 132 106 M88 104 L80 101 M168 104 L176 101', 4.5, '#c9a24a') + line('M95 108 l10 10 M139 108 l10 10', 3, '#ffe9b8'),
  }) },
  // A voice on the line: a hood, a receiver, the light of a street lamp on one edge.
  tipster: { bg: ['#8d949e', '#272b32'], art: fill('M24 262 C26 214 56 196 74 184 C52 96 78 22 128 20 C180 22 204 96 182 184 C200 196 230 214 232 262 Z', '#2f343d') + fill('M150 24 C196 40 202 110 182 184 C200 196 230 214 232 262 L150 262 Z', '#1f232a', 0)
    + fill('M128 46 C96 48 84 92 92 136 C98 168 114 184 128 184 C142 184 158 168 164 136 C172 92 160 48 128 46 Z', '#0d0e12') + fill('M97 122 C98 152 110 172 126 176 C116 160 110 146 112 132 Z', '#a8816c', 0) + line('M108 152 Q116 157 124 154', 3, '#4a332b')
    + `<g>${line('M101 113 Q110 106 119 114', 4, '#e8e2d4')}<circle cx="110" cy="113" r="3.4" fill="#f4efdf"/>${line('M138 114 Q147 107 155 113', 3, '#8e8a80')}<circle cx="147" cy="113" r="2.8" fill="#b9b4a6"/></g>`
    + line('M70 178 C50 98 76 28 122 24', 5, '#c8ced6') + line('M36 244 C42 216 58 204 74 194', 4, '#c8ced6')
    + fill('M176 90 C192 84 202 92 200 104 C194 128 186 150 172 172 C164 184 148 182 146 172 C146 162 156 160 162 158 C170 142 176 126 178 112 C172 108 168 96 176 90 Z', '#4b515c') + line('M193 100 C188 126 178 148 168 164', 3, '#8b93a0') + fill('M150 186 C152 170 176 158 186 168 C194 178 190 200 176 210 L154 206 Z', '#8e6b59') + line('M158 180 L178 176 M158 190 L180 188 M160 199 L176 199', 2.5) },
  scanner: { bg: ['#5f80ff', '#14235e'], art: `<circle cx="70" cy="66" r="62" fill="#ff3b3b" opacity=".55"/><circle cx="200" cy="80" r="70" fill="#7fb0ff" opacity=".45"/>` + fill('M158 8 h14 v80 h-14 Z', '#23262c') + fill('M80 74 h26 v-16 h-26 Z', '#3a3f48') + fill('M70 78 Q70 70 78 70 H178 Q186 70 186 78 V262 H70 Z', '#363b45') + fill('M156 70 H178 Q186 70 186 78 V262 H156 Z', '#22262d', 0)
    + fill('M86 90 h84 v44 h-84 Z', '#a9d86e') + line('M94 112 h8 l5 -12 l7 24 l7 -30 l7 30 l6 -18 l4 6 h24', 4, '#22371a') + [0, 1, 2, 3, 4].map((i) => line(`M92 ${154 + i * 13} H164`, 5.5)).join('') + '<circle cx="98" cy="234" r="9" fill="#ff4a3a" stroke="#15110f" stroke-width="4"/><circle cx="128" cy="234" r="9" fill="#ffc23a" stroke="#15110f" stroke-width="4"/><circle cx="158" cy="234" r="9" fill="#5f6875" stroke="#15110f" stroke-width="4"/>' + line('M70 78 Q70 70 78 70 H178 Q186 70 186 78 V262 M76 86 V256', 4.5) + line('M196 30 q14 14 0 30 M212 18 q26 28 0 54 M134 30 q-14 14 0 30 M118 18 q-26 28 0 54', 6, '#fff') },
  phone: { bg: ['#e6c04c', '#7c5a10'], art: fill('M52 262 L62 150 Q66 128 88 128 H168 Q190 128 194 150 L204 262 Z', '#c23a2c') + fill('M150 128 H168 Q190 128 194 150 L204 262 H160 Z', '#8d2419', 0) + line('M52 262 L62 150 Q66 128 88 128 H168 Q190 128 194 150 L204 262', 4.5) + fill('M96 116 h14 v18 h-14 Z M146 116 h14 v18 h-14 Z', '#8d2419')
    + '<circle cx="128" cy="204" r="44" fill="#f3ead8" stroke="#15110f" stroke-width="5"/><circle cx="128" cy="204" r="15" fill="#c23a2c" stroke="#15110f" stroke-width="4"/>' + Array.from({ length: 9 }, (_, i) => { const a = -2.4 + i * 0.6; return `<circle cx="${128 + Math.cos(a) * 30}" cy="${204 + Math.sin(a) * 30}" r="5.5" fill="${INK}"/>`; }).join('')
    + `<g transform="rotate(-9 128 90)">` + fill('M44 112 C34 66 74 52 128 52 C182 52 222 66 212 112 Q210 122 198 122 H172 Q162 122 162 110 V98 C150 90 106 90 94 98 V110 Q94 122 84 122 H58 Q46 122 44 112 Z', '#d9483a') + line('M58 92 C64 72 96 66 134 66', 5, '#ff9c8d') + '</g>'
    + line('M24 52 L40 64 M44 22 L56 42 M84 10 L88 30 M232 52 L216 64 M212 22 L200 42 M172 10 L168 30', 7, '#fff7dc') },
};

// People fill the frame; the two devices are drawn to its size.
const svg = ({ bg, art }, who) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${who === 'phone' || who === 'scanner' ? '0 0 256 256' : '23 4 210 210'}" width="256" height="256"><defs>
<radialGradient id="g" cx=".32" cy=".3" r=".95"><stop offset="0" stop-color="${bg[0]}"/><stop offset="1" stop-color="${bg[1]}"/></radialGradient>
<pattern id="d" width="10" height="10" patternUnits="userSpaceOnUse" patternTransform="rotate(38)"><circle cx="5" cy="5" r="2.6" fill="${bg[1]}"/></pattern>
<linearGradient id="f" x1="0" y1="0" x2="1" y2=".7"><stop offset=".25" stop-color="#000"/><stop offset="1" stop-color="#fff"/></linearGradient><mask id="m"><rect width="256" height="256" fill="url(#f)"/></mask></defs>
<rect width="256" height="256" fill="url(#g)"/><rect width="256" height="256" fill="url(#d)" mask="url(#m)"/>${art}</svg>`;

mkdirSync(out, { recursive: true });
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 256, height: 256 } });
for (const [who, p] of Object.entries(PEOPLE)) {
  await page.setContent(`<style>body{margin:0}svg{display:block}</style>${svg(p, who)}`);
  await page.screenshot({ path: `${out}/${who}.png` });
}
await browser.close();
console.log(`${Object.keys(PEOPLE).length} portraits in ${out}`);

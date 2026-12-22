// Bundles the map generator of web/ into the one script the game runs for places that have no
// baked package: node tools/bundle-generator.mjs   (run `npm install` in tools/ once)
import { build } from 'esbuild';
import { fileURLToPath } from 'node:url';

const at = f => fileURLToPath(new URL(f, import.meta.url));
await build({
  entryPoints: [at('lib/generator-entry.mjs')], outfile: at('../godot/assets/generator/generator.js'),
  bundle: true, minify: true, format: 'iife', target: 'es2022', charset: 'utf8', legalComments: 'none',
  plugins: [{ name: 'png-by-godot', setup(b) {             // the game hands over decoded tiles
    b.onLoad({ filter: /web\/src\/png\.js$/ }, () => ({ contents: 'export const decodePNG = async x => x;' }));
  } }],
});

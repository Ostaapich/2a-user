// node pack_mobile.mjs <Flutter app root>
import {copyFile, mkdir, readFile, writeFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import {join, resolve} from 'node:path';
import {fileURLToPath} from 'node:url';

if (process.argv.length !== 3 || !process.argv[2].trim()) {
  throw new Error('Usage: node pack_mobile.mjs <Flutter app root>');
}

const source = fileURLToPath(new URL('.', import.meta.url));
const workspace = resolve(source, '../../..');
const require = createRequire(import.meta.url);
const {build} = require(join(workspace, '2a-logistic-backend/node_modules/esbuild'));
const three = join(workspace, '2a-logistic-site/node_modules/three');
const output = resolve(process.argv[2], 'assets/korobysh');

async function bundle(page) {
  const filename = page + '.html';
  let html = await readFile(join(source, filename), 'utf8');
  html = html.replace(/<script type="importmap">[\s\S]*?<\/script>/, '');
  const script = html.match(/<script type="module">([\s\S]*?)<\/script>/);
  if (!script) throw new Error(`Missing module in ${filename}`);

  // The viewer dynamically imports OrbitControls with a top-level await.
  // The stage has static imports and must stay at module scope for bundling.
  const contents = page === 'viewer' ? `(async () => {\n${script[1]}\n})();` : script[1];
  const result = await build({
    stdin: {contents, sourcefile: page + '.js', resolveDir: source},
    alias: {
      three: join(three, 'build/three.module.js'),
      'three/addons': join(three, 'examples/jsm'),
    },
    bundle: true,
    define: {KOROBYSH_BUNDLED: 'true'},
    format: 'iife',
    target: ['safari15', 'chrome90'],
    minify: true,
    write: false,
  });

  html = html.replace('<meta charset="utf-8">', `$&
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src 'self' blob: data:; connect-src 'self' blob: data:">`);
  if (!html.includes('name="viewport"')) {
    html = html.replace('<meta charset="utf-8">', `$&
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">`);
  }
  // An inline classic script executes immediately, unlike the deferred module.
  const body = html.includes('<body') ? '' : '<body>\n';
  html = html.replace(script[0], () => `${body}<script>/*KOROBYSH_BOOT*/</script>
<script>${result.outputFiles[0].text}</script>`);
  await writeFile(join(output, filename), html);
}

await mkdir(output, {recursive: true});
await Promise.all(['stage', 'viewer'].map(bundle));
for (const name of ['warehouse', 'visit', 'dragon']) {
  await copyFile(join(source, name + '.glb'), join(output, name + '.glb'));
  await copyFile(join(source, name + '.png'), join(output, name + '.png'));
}
await copyFile(join(source, 'helped.png'), join(output, 'helped.png'));
await copyFile(join(three, 'LICENSE'), join(output, 'THREE-LICENSE.txt'));
const catalog = await readFile(join(source, 'catalog_images.dart'), 'utf8');
const atlas = catalog.match(/'([A-Za-z0-9+/=]+)'/);
if (!atlas) throw new Error('Missing catalog atlas');
await writeFile(join(output, 'catalog.webp'), Buffer.from(atlas[1], 'base64'));

for (const asset of ['zones.webp', 'hud.webp']) {
  const atlasPath = join(source, '../../assets/korobysh', asset);
  const targetPath = join(output, asset);
  if (resolve(atlasPath) !== targetPath) await copyFile(atlasPath, targetPath);
}

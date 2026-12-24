// Pack all camera passes into a single cached texture. Coordinates are shared
// with _WindowPainter in korobysh_window.dart. Run after window.py.
import {createRequire} from 'node:module';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';

const require = createRequire(import.meta.url);
const sharp = require(require.resolve('sharp', {
  paths: [process.cwd(), fileURLToPath(new URL('../../../2a-logistic-backend/', import.meta.url))]
}));
const folder = process.argv[2];
const layers = [];
async function tile(name, left, top, width, height, blur = 0) {
  const img = sharp(join(folder, name + '.png')).resize(width, height);
  if (blur) img.blur(blur);
  layers.push({input: await img.png().toBuffer(), left, top});
}
await tile('aisle', 0, 0, 1280, 320, 2.5);
for (let i = 0; i < 9; i++) {
  await tile('look' + i, (i % 4)*320, 320 + Math.floor(i/4)*284, 320, 284);
}
await tile('parcels', 320, 888, 960, 320);
await sharp({create: {width: 1280, height: 1208, channels: 4, background: '#00000000'}})
  .composite(layers)
  .webp({quality: 87, effort: 5})
  .toFile(fileURLToPath(new URL('../../assets/korobysh/window.webp', import.meta.url)));

// From 2a-user, after packing the scene: node prototypes/korobysh/professions.mjs
// Render straight from the shipping portrait stage so rig, materials, camera
// and layered outfits always match the character seen in the warehouse.
import {readFile, writeFile} from 'node:fs/promises';

const workspace = new URL('../../../', import.meta.url);
const assets = new URL('../../assets/korobysh/', import.meta.url);
const {chromium} = await import(process.env.PLAYWRIGHT_MODULE ||
  new URL('2a-logistic-backend/node_modules/playwright/index.mjs', workspace));
const roles = ['buyer','keeper','photographer','packer','driver','china','gold'];
const cell = 220;
const [stage,dragon] = await Promise.all([
  readFile(new URL('stage.html',assets),'utf8'),
  readFile(new URL('dragon.glb',assets),'base64'),
]);
const browser = await chromium.launch({
  channel:'chrome',headless:true,
  args:['--enable-unsafe-swiftshader','--use-angle=swiftshader','--disable-background-networking'],
});
try {
  // The native bridge supplies local model bytes. No origin or server needed.
  const page = await browser.newPage({viewport:{width:cell*3,height:cell*3},offline:true});
  await page.setContent(stage.replace('/*KOROBYSH_BOOT*/',`
    window.korobyshModel = 'dragon';
    window.korobyshBytes = {dragon:'${dragon}'};
    window.Korobysh = {postMessage:message=>window.status=message};
  `));
  await page.waitForFunction(()=>window.status==='stage-ready',null,{timeout:10000});
  const png = await page.evaluate(({roles,cell})=>{
    const canvas=document.querySelector('canvas');
    const sheet=document.createElement('canvas');
    sheet.width=cell*roles.length;
    sheet.height=cell;
    const ctx=sheet.getContext('2d',{willReadFrequently:true});
    ctx.imageSmoothingQuality='high';
    for(const [i,profession] of roles.entries()){
      window.receiveState({profession,motionDisabled:true});
      ctx.drawImage(canvas,i*cell,0,cell,cell);
      const {data}=ctx.getImageData(i*cell,0,cell,cell);
      let pixels=0;
      for(let j=0;j<cell*cell;j++){
        if (!data[j*4+3]) continue;
        const x=j%cell, y=Math.floor(j/cell);
        if (x<3||x>=cell-3||y<3||y>=cell-3) throw Error('Clipped '+profession);
        pixels++;
      }
      if(pixels<cell*cell*.15) throw Error('Empty portrait: '+profession);
    }
    return sheet.toDataURL('image/png').split(',')[1];
  },{roles,cell});
  await writeFile(new URL('professions.png',assets),Buffer.from(png,'base64'));
} finally {
  await browser.close();
}

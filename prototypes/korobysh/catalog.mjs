// Start serve.py first, then run node prototypes/korobysh/catalog.mjs.
// Uses the same mesh, paint choices and lighting as the WebGL scene.
import {writeFile} from 'node:fs/promises';

const {chromium} = await import(process.env.PLAYWRIGHT_MODULE || 'playwright');
const browser = await chromium.launch({
  channel: 'chrome',
  headless: true,
  args: ['--enable-webgl','--enable-unsafe-swiftshader']
});
try {
  const page = await browser.newPage({reducedMotion: 'reduce'});
  page.on('pageerror', error => console.error(error.message));
  await page.goto('http://127.0.0.1:58249/');
  const result = await page.evaluate(async () => {
    const [T, {GLTFLoader}, {daylight,rigDragon,wardrobe,equipment,decorate,mergeStatic}] =
      await Promise.all([
        import('three'), import('three/addons/loaders/GLTFLoader.js'), import('/motion.js')
      ]);
    const loader = new GLTFLoader();
    const [{scene:person},{scene:warehouse}] = await Promise.all([
      loader.loadAsync('/dragon.glb'),loader.loadAsync('/warehouse.glb')
    ]);
    const width=380, height=250, columns=5, rows=9;
    const atlas=document.createElement('canvas');
    atlas.width=columns*width;
    atlas.height=rows*height;
    const ctx=atlas.getContext('2d');
    ctx.imageSmoothingQuality='high';
    const renderer=new T.WebGLRenderer({alpha:true,antialias:true,preserveDrawingBuffer:true});
    renderer.setSize(2*width,2*height,false);
    renderer.shadowMap.enabled=true;
    renderer.setClearColor(0,0);
    const scene=new T.Scene();
    const sun=new T.DirectionalLight(0xffe4ce,2.4);
    const edge=new T.DirectionalLight(0xb1d6ff,2.1);
    edge.position.set(3,6,-8);
    scene.add(sun,sun.target,edge,new T.HemisphereLight(0xfff5e5,0x9aabbb,1.5));
    daylight(renderer,scene,sun);
    sun.castShadow=true;
    sun.shadow.mapSize.set(1536,1536);
    sun.shadow.bias=-.00024;
    const camera=new T.OrthographicCamera(-1,1,1,-1,.01,80);
    const portrait=[
      // Focus height, field height, viewing azimuth, elevation.
      [1.28,1.18,.14,.10], [1.477,1.00,.22,.09],
      [1.63,1.04,.26,.17], [.761,.95,.14,.12],
      [1.483,1.138,.60,.09], [.538,.81,.09,.14]
    ];
    const actor=person.getObjectByName('Dragon');
    const rig=rigDragon(actor);
    rig.update(0);
    const wear=wardrobe(actor,rig);
    const gear=equipment();
    // Close up the two separate beacons only for the isolated product shot.
    const beacon=gear[9];
    beacon.traverse(mesh=>{
      if(!mesh.isMesh)return;
      const p=mesh.geometry.attributes.position;
      for(let i=0;i<p.count;i++)p.setX(i,p.getX(i)-Math.sign(p.getX(i))*1.28);
      p.needsUpdate=true;
      mesh.geometry.computeBoundingSphere();
    });
    const paint=decorate(warehouse);
    mergeStatic(warehouse);
    const counts=[];
    const viewBounds=new T.Box3();
    function draw(index,model,direction,focus,frameHeight) {
      scene.add(model);
      model.updateMatrixWorld(true);
      model.traverseVisible(mesh=>{
        if(mesh.isMesh && !mesh.material.transparent)mesh.castShadow=mesh.receiveShadow=true;
      });
      const bounds=new T.Box3().setFromObject(model,true);
      const center=focus ?? bounds.getCenter(new T.Vector3());
      camera.position.copy(center).addScaledVector(direction.normalize(),26);
      camera.lookAt(center);
      camera.updateMatrixWorld();
      // Measure the actual projected vertices so the thin shelves, angled
      // fan and broad warehouse have the same breathing room in each tile.
      viewBounds.makeEmpty();
      const matrix=new T.Matrix4(), p=new T.Vector3();
      model.traverseVisible(mesh=>{
        if(!mesh.isMesh)return;
        matrix.multiplyMatrices(camera.matrixWorldInverse,mesh.matrixWorld);
        const attr=mesh.geometry.attributes.position;
        for(let i=0;i<attr.count;i++){
          viewBounds.expandByPoint(p.fromBufferAttribute(attr,i).applyMatrix4(matrix));
        }
      });
      const box=viewBounds.getSize(new T.Vector3());
      const offset=focus ? new T.Vector3() : viewBounds.getCenter(new T.Vector3());
      const h=frameHeight || Math.max(box.y,box.x*height/width)*1.12;
      const w=h*width/height;
      Object.assign(camera,{
        left:offset.x-w/2,right:offset.x+w/2,top:offset.y+h/2,bottom:offset.y-h/2
      });
      camera.updateProjectionMatrix();
      const extent=bounds.getSize(new T.Vector3()).length()*.65;
      sun.position.copy(center).add(new T.Vector3(-7,14,9));
      sun.target.position.copy(center);
      sun.shadow.normalBias=extent*.00145;
      Object.assign(sun.shadow.camera,{left:-extent,right:extent,bottom:-extent,top:extent});
      sun.shadow.camera.updateProjectionMatrix();
      renderer.render(scene,camera);
      const x=(index%columns)*width,y=Math.floor(index/columns)*height;
      ctx.drawImage(renderer.domElement,x,y,width,height);
      const pixels=ctx.getImageData(x,y,width,height).data;
      let visible=0;
      for(let i=3;i<pixels.length;i+=4)if(pixels[i]>127)visible++;
      if(visible<width*height*.028||visible>=width*height*.97)throw Error('Empty or opaque card '+index);
      counts.push(visible);
      scene.remove(model);
    }
    for(let i=0;i<24;i++){
      const [y,h,yaw,elevation]=portrait[Math.floor(i/4)];
      wear([i]);
      draw(i,person,new T.Vector3(Math.sin(yaw),elevation,Math.cos(yaw)),
        new T.Vector3(0,y,.08),h);
    }
    for(const [i,item] of gear.entries()){
      // Wall fixtures face east in the room. Photograph the front of each.
      item.rotation.y=0;
      item.position.set(0,0,0);
      const direction=new T.Vector3(.52,[.41,.55,.66,.22,.35,.50,.64,.23,.18,.41][i],1);
      draw(i+24,item,direction);
    }
    for(let i=0;i<10;i++){
      paint(i);
      draw(i+34,warehouse,new T.Vector3(7,13,18));
    }
    renderer.dispose();
    const data=atlas.toDataURL('image/webp',.94);
    if(!data.startsWith('data:image/webp;base64,'))throw Error('WebP unavailable');
    return {b64:data.split(',')[1],counts};
  });
  const target=new URL('catalog_images.dart',import.meta.url);
  await writeFile(target,"// Generated by catalog.mjs.\nconst String catalogImages =\n    '"+result.b64+"';\n");
  console.log(result.counts.length+' cards, '+Buffer.byteLength(result.b64,'base64')+' bytes, 1900 × 2250.');
} finally {
  await browser.close();
}

// node prototypes/korobysh/zones.mjs
// Isolate the actual GLB workstations and photograph them at button scale.
// Cell order follows Zone.values, with the common gate in the final cell.
import {writeFile} from 'node:fs/promises';
import {fileURLToPath} from 'node:url';

const workspace = new URL('../../../', import.meta.url);
const three = new URL('2a-logistic-site/node_modules/three/', workspace);
const {chromium} = await import(process.env.PLAYWRIGHT_MODULE ||
  new URL('2a-logistic-backend/node_modules/playwright/index.mjs', workspace));
const browser = await chromium.launch({
  channel: 'chrome',
  headless: true,
  args: ['--enable-webgl', '--enable-unsafe-swiftshader']
});
try {
  const page = await browser.newPage();
  // Serve only these files from memory. No HTTP server or external downloads.
  const sources = new Map([
    ['/motion.js', new URL('motion.js', import.meta.url)],
    ['/workshop.mjs', new URL('workshop.mjs', import.meta.url)],
    ['/development.mjs', new URL('development.mjs', import.meta.url)],
    ['/warehouse.glb', new URL('warehouse.glb', import.meta.url)],
    ['/dragon.glb', new URL('dragon.glb', import.meta.url)],
    ...['build/three.module.js', 'build/three.core.js', 'examples/jsm/loaders/GLTFLoader.js',
      'examples/jsm/geometries/RoundedBoxGeometry.js',
      'examples/jsm/utils/BufferGeometryUtils.js'].map(path => ['/' + path, new URL(path, three)])
  ]);
  await page.route('**/*', route => {
    const path = new URL(route.request().url()).pathname;
    if (path === '/') return route.fulfill({
      contentType: 'text/html',
      body: '<script type="importmap">{"imports":{"three":"/build/three.module.js","three/addons/":"/examples/jsm/"}}</script>'
    });
    if (!sources.has(path)) return route.abort();
    return route.fulfill({path: fileURLToPath(sources.get(path))});
  });
  await page.goto('http://localhost/');
  const result = await page.evaluate(async () => {
    const [T, {GLTFLoader}, {RoundedBoxGeometry}, {daylight}] = await Promise.all([
      import('three'), import('three/addons/loaders/GLTFLoader.js'),
      import('three/addons/geometries/RoundedBoxGeometry.js'), import('/motion.js')
    ]);
    const loader = new GLTFLoader();
    const {scene: warehouse} = await loader.loadAsync('/warehouse.glb');
    const renderer = new T.WebGLRenderer({alpha: true, antialias: true, preserveDrawingBuffer: true});
    renderer.shadowMap.enabled = true;
    const scene = new T.Scene();
    const sun = new T.DirectionalLight(0xfff0dd, 3.2);
    const rim = new T.DirectionalLight(0xbde7ff, 3.4);
    rim.position.set(2, 5, -7);
    scene.add(sun, sun.target, rim, new T.HemisphereLight(0xfff6e7, 0xa7bfbf, .9));
    daylight(renderer, scene, sun);
    renderer.toneMappingExposure = 1;
    sun.castShadow = true;
    sun.shadow.mapSize.set(1024, 1024);
    sun.shadow.bias = -.0001;
    // Emphasise the edges and distinguish paper, timber and steel at 40dp.
    const paint = {
      '296e69': 0x009f8a, '43515a': 0x4e6f89, '28343b': 0x365775, '284051': 0x193859,
      'ab502f': 0xf04e23, 'f5a338': 0xff9700, 'adbdbe': 0xc6e2ec, 'b48259': 0xb7642c,
      'be8650': 0xd8863e, 'eac182': 0xffcd73, 'e6e1cf': 0xfff6dc
    };
    warehouse.traverse(node => {
      if (paint[node.material?.name]) node.material.color.setHex(paint[node.material.name]);
    });

    function pick(predicate) {
      const group = new T.Group();
      for (const part of warehouse.children) {
        const {x,y,z} = part.position;
        if (predicate(x,y,z,part.name)) group.add(part.clone());
      }
      return group;
    }
    function part(name) {
      return warehouse.getObjectByName(name).clone();
    }
    function pack(group, x, y, z, scale) {
      const box = part('PackingBox');
      box.position.set(x, y, z);
      box.scale.setScalar(scale);
      group.add(box);
    }
    function van() {
      const truck = part('Van');
      for (let i=0; i<6; i++) {
        block(truck,.045,.73,.089,0xdbcdb0,1,1.83,-1.64+i*.36);
      }
      for (const [x,w] of [[-.46,.18],[-.23,.066]]) {
        block(truck,w,.51,.018,0x375876,x,1.51,1.705).rotation.z = -.46;
      }
      return truck;
    }
    function mesh(group, geometry, color, x, y, z) {
      const obj = new T.Mesh(geometry, new T.MeshStandardMaterial({color}));
      obj.position.set(x, y, z);
      group.add(obj);
      return obj;
    }
    function block(group, w, h, d, color, x, y, z, radius = .04) {
      return mesh(group, new RoundedBoxGeometry(w,h,d,3,radius), color, x,y,z);
    }
    function atlas(W,H,columns,rows) {
      const sheet = document.createElement('canvas');
      sheet.width = W * columns;
      sheet.height = H * rows;
      const ctx = sheet.getContext('2d', {willReadFrequently:true});
      ctx.imageSmoothingQuality = 'high';
      renderer.setSize(W * 2, H * 2, false);
      return {
        draw: (index, group, x, y, z=1) => shot(ctx, W,H,columns, index,group,x,y,z),
        encode: () => sheet.toDataURL('image/webp',.97)
      };
    }
    function shot(ctx, W,H,columns, index, group, x, y, z) {
      scene.add(group);
      group.updateMatrixWorld(true);
      const bounds = new T.Box3().setFromObject(group, true);
      const center = bounds.getCenter(new T.Vector3());
      const extent = bounds.getSize(new T.Vector3()).length() * .55;
      const camera = new T.OrthographicCamera(-1,1,1,-1,.01,80);
      camera.position.copy(center).addScaledVector(new T.Vector3(x,y,z).normalize(), 25);
      camera.lookAt(center);
      camera.updateMatrixWorld();
      // All four edges are measured after projection to centre asymmetrical objects.
      const frame = new T.Box3(), mx = new T.Matrix4(), v = new T.Vector3();
      group.traverse(obj => {
        if (!obj.isMesh) return;
        obj.castShadow = obj.receiveShadow = true;
        mx.multiplyMatrices(camera.matrixWorldInverse, obj.matrixWorld);
        const p = obj.geometry.attributes.position;
        for (let i = 0; i < p.count; ++i) frame.expandByPoint(v.fromBufferAttribute(p,i).applyMatrix4(mx));
      });
      const size = frame.getSize(v);
      const h = Math.max(size.y, size.x * H/W) * .53;
      const w = h * W/H;
      const c = frame.getCenter(v);
      Object.assign(camera, {left:c.x-w, right:c.x+w, top:c.y+h, bottom:c.y-h});
      camera.updateProjectionMatrix();
      sun.position.copy(center).add(new T.Vector3(-8, 13, 7));
      sun.target.position.copy(center);
      sun.shadow.normalBias = extent * .002;
      Object.assign(sun.shadow.camera, {left:-extent, right:extent, top:extent, bottom:-extent});
      sun.shadow.camera.updateProjectionMatrix();
      renderer.render(scene,camera);
      const u = index % columns * W, t = Math.floor(index / columns) * H;
      ctx.drawImage(renderer.domElement, u, t, W, H);
      const pixels = ctx.getImageData(u, t, W, H).data;
      let opaque = 0;
      for (let i = 0; i < W*H; i++) {
        if (pixels[i*4+3] === 0) continue;
        if (i < 2*W || i >= (H-2)*W || i%W < 2 || i%W >= W-2) throw Error('Clipped tile ' + index);
        if (pixels[i*4+3] > 127) opaque++;
      }
      if (opaque < W * H * .12) throw Error('Empty tile ' + index);
      scene.remove(group);
    }

    // Coordinates from studio.py, converted to the exported Y-up scene.
    const zones = atlas(270,200,4,2);
    const intake = pick((x,y,z) => x > -3 && x < -.5 && z > 2.8 && y > .06 &&
      !(x > -1.3 && y > 1));
    pack(intake, -1.07, 1.01, 3.44, .91);
    zones.draw(0, intake, .53, .43);

    const sort = pick((x,y,z,name) => name === 'Conveyor' ||
      (x > -2.8 && x < -.8 && z < 1.65 && z > -1.65 && y > .06));
    zones.draw(1, sort, 1.6, 1.02);

    const rack = pick((x,y,z) => x > -3 && x < 3 && z < -3 && z > -4.4 && y > .06);
    rack.scale.x = .73;
    zones.draw(2, rack, .42, .38);

    // The in-game camera faces the photo backdrop. Turn it around and enlarge
    // its lens and leg sections so it stays recognisable at tab size.
    const tripod = new T.Group();
    const body = part('CameraHead');
    body.position.set(0,0,0);
    for (const part of body.children) {
      if (part.material.name==='152129') part.material = new T.MeshStandardMaterial({color:0x224267});
    }
    body.rotation.y = Math.PI;
    body.scale.set(1.16, .91, .86);
    body.position.y = .43;
    tripod.add(body);
    for (const x of [-.22,0,.22]) {
      const leg = mesh(tripod,new T.CylinderGeometry(.024,.024,.4,16),0x57748d,x/2,.15,x ? 0 : -.08);
      leg.rotation.z = Math.atan(x / .32);
    }
    mesh(tripod,new T.BoxGeometry(.22,.07,.15),0x415167,0,.61,0);
    block(tripod,.16,.04,.025,0xc0f9ff,0,.613,.077);
    mesh(tripod,new T.BoxGeometry(.09,.04,.07),0xfc6726,-.22,.6,0);
    for (const [r, z, color] of [[.15,.17,0x7f9caf],[.14,.24,0x192734],[.132,.29,0x00b3a6],
      [.128,.31,0x1b3144],[.109,.32,0x080e2c],[.078,.33,0x245ea5]]) {
      mesh(tripod,new T.CylinderGeometry(r,r,.07,48),color,0,.44,z).rotation.x = Math.PI/2;
    }
    mesh(tripod,new T.SphereGeometry(.029),0xb8fff9,-.029,.47,.358);
    zones.draw(3, tripod, -.6, .27);

    const packing = pick((x,y,z) => x > 3.5 && x < 6.7 && z > 0 && z < 1 && y>.06);
    packing.getObjectByName('PackingBox').scale.setScalar(1.27);
    zones.draw(4, packing, .52, .5);
    zones.draw(5, part('Shipment'), .58, .56);

    const returns = pick((x,y,z) => x>1 && x<2.6 && z>2.75 && z<4.1 && y>.06);
    returns.getObjectByName('ReturnLid').rotation.x = -.5;
    block(returns,1.11,.04,.86,0x451605,1.88,.894,3.49);
    block(returns,.63,.05,.48,0xffe4b0,1.97,.96,3.67).rotation.x = -.28;
    for (let i=0; i<12; ++i) {
      mesh(returns,new T.BoxGeometry(i%3===0 ? .032:.013,.122,.02),
        0x23374a, 1.63+i*.045,.59,4.018);
    }
    zones.draw(6, returns, .58, .42);
    zones.draw(7, van(), 1.22, .71);

    // Square HUD pieces: warehouse, dragon, shop, truck, currency, rank.
    const hud = atlas(192,192,6,1);
    const cream = 0xffebb9, teal = 0x04bcab, blue = 0x016a8f, iron = 0x23364b;
    const gold = 0xffae0b, orange = 0xff5110;
    rim.intensity = 4.6;
    const hangar = new T.Group();
    block(hangar,1.88,.16,1.45,0x709b9d,0,.08,0);
    block(hangar,1.73,1.16,1.24,cream,0,.7,0);
    for (const s of [-1,1]) {
      block(hangar,1.11,.16,1.55,0x06a7a6,s*.49,1.45,0).rotation.z = -s*.39;
      block(hangar,1.14,.1,1.6,blue,s*.49,1.39,0).rotation.z = -s*.39;
      for (let i = -1; i<=1; i++) {
        block(hangar,1.085,.055,.057,0x019698,s*.512,1.525,i*.416).rotation.z = -s*.39;
      }
      for (let i = 0; i<4; i++) {
        block(hangar,.045,1.02,.055,0xdec88e,s*.87,.73,-.46+i*.3);
      }
    }
    const attic = new T.Shape();
    attic.moveTo(-.89,1.22);
    attic.lineTo(0,1.6);
    attic.lineTo(.89,1.22);
    mesh(hangar,new T.ExtrudeGeometry(attic,{depth:1.24,bevelEnabled:false}),cream,0,0,-.62);
    block(hangar,1.28,1.03,.13,blue,0,.65,.63);
    block(hangar,1.09,1.01,.14,iron,0,.59,.65);
    block(hangar,1.39,.14,.25,gold,0,1.15,.67);
    pack(hangar,-.1,.11,.88,.72);
    pack(hangar,.48,.11,.99,.56);
    hud.draw(0,hangar,.6,.52);

    const {scene:dragon} = await loader.loadAsync('/dragon.glb');
    const portrait = dragon.getObjectByName('Dragon');
    const faceTones = {
      'Verdigris':0x00b99d,'Celadon':0x51e7b5,'Pine':0x06687a,'Deep teal':0x034666,
      'Antique bronze':0xffad33,'Vermilion':0xff6731,'Madder':0xe83314,'Ocher':0xed973c
    };
    for (const item of [...portrait.children]) {
      if (/^(Belly|Brass|Claw|Finger|Foot|Haunch|Hock|Paw|Sleeve|Spine|Sweeping|Tail|Thumb|Toe|Ventral|Wrist|Scarfend)/.test(item.name)) {
        portrait.remove(item);
      } else {
        const tone = faceTones[item.material.name.split(' • ')[1]];
        if (tone) item.material.color.setHex(tone);
      }
    }
    hud.draw(1,portrait,.23,.055);

    const shop = new T.Group();
    block(shop,1.75,.15,1.38,0xee994b,0,.08,.04);
    block(shop,1.59,1.36,1.11,cream,0,.8,0);
    block(shop,1.37,.93,.09,iron,0,.83,.56);
    block(shop,1.69,.49,.36,teal,0,.34,.63);
    for (let i=0;i<4;i++) {
      block(shop,.055,.43,.025,0x029b95,-.51+i*.34,.34,.812);
    }
    block(shop,1.79,.12,.5,0xffbd61,0,.61,.66);
    for (let i=-3; i<=3; ++i) {
      const stripe = i%2 ? orange : 0xffefdb;
      block(shop,.269,.16,1.64,stripe,i*.269,1.57,.1).rotation.x = .21;
      block(shop,.269,.25,.17,stripe,i*.269,1.34,.865,.086);
    }
    block(shop,.85,.28,.12,iron,0,1.753,.31);
    for (let i=-1; i<=1; ++i) {
      mesh(shop,new T.SphereGeometry(.058),gold,i*.21,1.76,.372);
      pack(shop,i*.38,.66,.69,.33);
    }
    hud.draw(2,shop,-.46,.39);

    const truck = van();
    block(truck,1.49,.15,.08,gold,0,.74,2.055);
    hud.draw(3,truck,.57,.52);

    // Extrusion with a rounded relief bevel keeps the star legible at 26dp.
    function badge(group, points, radius, color, z, bevel) {
      const path = new T.Shape(points.map(([x,y]) => new T.Vector2(x*radius,y*radius)));
      const shape = new T.ExtrudeGeometry(path, {
        depth:.06, bevelSize:bevel, bevelThickness:bevel, bevelSegments:4
      });
      return mesh(group,shape,color,0,0,z);
    }
    const star = Array.from({length:10}, (_,i) => {
      const angle = Math.PI * i / 5, r = i%2 ? .49 : 1;
      return [Math.sin(angle)*r,Math.cos(angle)*r];
    });
    function jewel(base) {
      badge(base,star,.566,0xa74100,.22,.052);
      badge(base,star,.546,0xffde57,.295,.047);
      // A raised centre and ten facets catch the key light on alternating points.
      const points = [];
      for (let i=0; i<star.length; i++) {
        points.push(0,0,.54, ...star[(i+1)%10].map(v => v*.546),.402, ...star[i].map(v => v*.546),.402);
      }
      const facets = new T.BufferGeometry();
      facets.setAttribute('position',new T.Float32BufferAttribute(points,3));
      facets.computeVertexNormals();
      mesh(base,facets,0xffdb47,0,0,0);
    }
    const coin = new T.Group();
    const round = Array.from({length:80}, (_,i) => [Math.cos(i*Math.PI/40),Math.sin(i*Math.PI/40)]);
    badge(coin,round,.92,0xba5004,-.14,.08);
    badge(coin,round,.92,gold,-.015,.08);
    badge(coin,round,.804,0xffdf57,.09,.055);
    badge(coin,round,.735,0xe26a00,.14,.038);
    jewel(coin);
    hud.draw(4,coin,.23,.19);
    const rank = new T.Group();
    const shield = [[0,1],[.85,.69],[.77,-.26],[.59,-.61],[0,-1],[-.59,-.61],[-.77,-.26],[-.85,.69]];
    badge(rank,shield,1,0xc25a09,-.02,.092);
    badge(rank,shield,.96,0xffda62,.06,.081);
    badge(rank,shield,.823,0x035873,.14,.05);
    badge(rank,shield,.73,teal,.192,.046);
    jewel(rank);
    hud.draw(5,rank,-.102,.05);
    renderer.dispose();
    return {zones:zones.encode(),hud:hud.encode()};
  });
  for (const [name,data] of Object.entries(result)) {
    if (!data.startsWith('data:image/webp;base64,')) throw Error('Missing WebP encoder');
    const bytes = Buffer.from(data.split(',')[1], 'base64');
    await writeFile(new URL('../../assets/korobysh/' + name + '.webp', import.meta.url), bytes);
    console.log(name + ': ' + bytes.length + ' bytes');
  }
} finally {
  await browser.close();
}

import * as T from 'three';
import {dressLessons} from './workshop.mjs';
export {prepareWorkshop} from './workshop.mjs';
export {warehouseDevelopment} from './development.mjs';
import {mergeGeometries} from 'three/addons/utils/BufferGeometryUtils.js';

// Floor, steel columns, carrier, bay markings, high beams and shelf rails.
const colours = [
  [0x7781a8,0x434174,0x6b4cd6,0x79ccff,0x283454,0xc4a4ff],
  [0xd1ab95,0x644338,0xf47246,0xfed685,0x502f48,0xb94837],
  [0xc0d5ae,0x2c6861,0x77b713,0xffc426,0x18403f,0x508314],
  [0xbda5c5,0x693567,0xc44283,0xfda874,0x48254c,0x863983],
  [0xbddbea,0x3b6284,0x428ed3,0xeefafd,0x244565,0x6095b8],
  [0xf0bea9,0x844653,0xf04647,0x78b6b9,0x503344,0xbc4833],
  [0x91b4c5,0x1d5162,0x07728c,0xff9b23,0x193447,0x1585ad],
  [0xd7b880,0x885c2e,0xfaa111,0xffe5ab,0x483632,0xcf7221],
  [0xa8b99a,0x395947,0x306840,0xffdf6c,0x203e33,0xa97643],
  [0xe2dad0,0x889591,0x636c89,0xc3905c,0x536464,0xa07b51],
];
export function decorate(model) {
  const names = ['919996','43515a','296e69','f5a338','28343b','ab502f'];
  const finishes = new Map();
  const baseCoats={
    '28343b':0x315472, '43515a':0x52748a, '296e69':0x00897a,
    '284051':0x24466b, '536568':0x4e6e79,'919996':0xa4b7bc,
    'ab502f':0xdb4821, 'b48259':0xb8733a, 'be8650':0xd6883f,
    'f5a338':0xff9700, 'eac182':0xffcc77, 'e6e1cf':0xfff5d7,
  };
  model.traverse(node=>{
    const m=node.material, i=names.indexOf(m?.name);
    if (baseCoats[m?.name] && !finishes.has(m)) m.color.setHex(baseCoats[m.name]);
    if (i>=0) finishes.set(m,[i,m.color.clone()]);
  });
  return index => {
    for (const [material,[i,base]] of finishes) {
      if(colours[index]) material.color.setHex(colours[index][i]);
      else material.color.copy(base);
    }
  };
}

// Batch the opaque, untextured parts of a single rigid body. Child groups
// (e.g. a forepaw or a moving pallet) keep their own coordinate systems.
export function mergeStatic(model) {
  const batches = new Map();
  for (const mesh of model.children) {
    if (!mesh.isMesh || mesh.material.transparent) continue;
    if (!batches.has(mesh.material)) batches.set(mesh.material, []);
    batches.get(mesh.material).push(mesh);
  }
  for (const [material, meshes] of batches) {
    if (meshes.length < 2) continue;
    const parts = meshes.map(mesh => {
      mesh.updateMatrix();
      const part = mesh.geometry.clone().applyMatrix4(mesh.matrix);
      // Only the cylinders have UVs. The studio uses solid colours.
      part.deleteAttribute('uv');
      return part;
    });
    const geometry = mergeGeometries(parts);
    if (!geometry) continue;
    const batch = new T.Mesh(geometry, material);
    batch.castShadow = meshes[0].castShadow;
    batch.receiveShadow = meshes[0].receiveShadow;
    model.remove(...meshes);
    model.add(batch);
  }
}

const {sin, PI} = Math;
const smooth = T.MathUtils.smoothstep;
function pulse(time, start, end, attack, decay) {
  return smooth(time, start, start + attack) * (1 - smooth(time, end - decay, end));
}

// dragon.py authors every part in the same frame. Build the joints in
// glTF's Y-up coordinates, keeping the feet planted and the bind pose intact.
export function rigDragon(root, phase = 0) {
  const parts = root.children.slice();
  function bind(parent, part) {
    part.position.sub(parent.position);
    parent.add(part);
  }
  function joint(pivot, names, side = 0) {
    const group = new T.Group();
    group.position.set(...pivot);
    for (const part of parts) {
      const name = (part.userData.name || part.name).split('.')[0];
      if (!names.includes(name)) continue;
      if (side && Math.sign(part.geometry.boundingBox.min.x) !== side) continue;
      bind(group, part);
    }
    mergeStatic(group);
    root.add(group);
    return group;
  }
  const chest = joint([0,.36,0], ['Spine','Ventral scales','Belly ridge','Scarf','Toggle','Inset']);
  const head = joint([0,1.29,.02], [
    'Skull','Muzzle','Crown','Antler','Tine','Horn base',
    'Cheek ruff','Brow','Nostril','Freckle'
  ]);
  const eyes = joint([0,1.477,0], ['Socket']);
  const gaze = joint([0,1.477,0], ['Iris','Pupil','Catchlight','Glint']);
  bind(eyes,gaze);
  bind(head, eyes);
  const jaw = joint([0,1.29,.23], ['Chin','Mouth']);
  bind(head, jaw);
  const ears = [];
  let paw, left;
  for (const side of [-1,1]) {
    const ear = joint([side*.29,1.545,-.023], ['Ear','Inner ear'], side);
    ears.push(ear);
    bind(head, ear);
    const arm = joint([side*.195,.95,-.026],
      ['Sleeve','Wrist guard','Brass cuff','Paw','Finger','Thumb'], side);
    bind(chest, arm);
    if (side > 0) paw = arm;
    else left = arm;
  }
  const whiskers = joint([0,1.342,.553], ['Whisker']);
  bind(head, whiskers);
  bind(chest, head);
  const scarf = joint([-.19,1.08,-.078], ['Scarf end']);
  bind(chest, scarf);
  const tail = joint([0,.51,-.18], ['Sweeping tail','Tail scute']);
  const plume = joint([.82,.42,-.23], ['Tail plume']);
  bind(tail, plume);
  mergeStatic(root);

  // Small lifted scales, cast horn rings and inlaid glints are attached to
  // the head joint. They follow the muzzle even during a large nod.
  const details=parts.find(mesh=>mesh.material?.name.includes('Burnished edge'))?.material;
  if(details) {
    for(const s of [-1,1]){
      const ring=new T.Mesh(new T.TorusGeometry(.059,.009,6,18),details);
      ring.position.set(s*.268,.499,-.104);
      ring.rotation.set(Math.PI*.347,0,-s*.376);
      head.add(ring);
      for(let i=0;i<3;i++) {
        const scale=new T.Mesh(new T.SphereGeometry(1,10,6),details);
        scale.scale.set(.014,.018-i*.002,.024);
        scale.position.set(s*(.387+i*.008),.203-i*.027,.146-i*.039);
        scale.rotation.z=s*.32;
        head.add(scale);
      }
    }
    mergeStatic(head);
  }
  let greeting = -Infinity;
  let look = .26;
  return {
    joints: {chest, head, left, right:paw, scarf, tail, eyes, ears, jaw},
    cancelGreeting() { greeting = -Infinity; },
    greet(seconds, yaw = .26) {
      if (seconds - greeting < 1.85) return;
      greeting = seconds;
      look = T.MathUtils.clamp(yaw, -.6, .6);
    },
    update(seconds, bored = false, hungry = false) {
      const t = seconds + phase;
      const since = seconds - greeting;
      const hello = pulse(since, 0, 1.85, .34, .46);
      const nod = pulse(since, .05, .65, .25, .3);
      const breath = sin(t * 1.85);
      const cycle = t % 11.7;
      const glance = .32 * pulse(cycle, .95, 3.7, .72, .64)
        - .41 * pulse(cycle, 5.5, 9.7, .94, .66);
      const blink = Math.max(
        pulse(cycle, 1.02, 1.24, .077, .122), pulse(cycle, 5.63, 5.87, .08, .135),
        pulse(cycle, 8.9, 9.14, .08, .135), pulse(since, .15, .52, .11, .16)
      );
      // Begin from the bind pose. Gesture and walking layers may have
      // modified all of these joints on the preceding frame.
      left.rotation.set(0,0,0);
      chest.rotation.set(0,0,0);
      chest.position.y = .36;
      jaw.rotation.x = .085*hello;
      chest.scale.y = 1 + .017 * breath;
      chest.scale.z = 1 + .022 * breath;
      head.rotation.set(
        .045 * sin(t * 1.25) + .21 * nod - .085 * hello +
          (1-hello) * (bored ? .17 * pulse(cycle,2,6,1,.8) : 0),
        T.MathUtils.lerp(glance + .055 * sin(t * .74), look, hello),
        .22 * glance + .024 * sin(t * 2.1) - .115 * hello, 'YXZ'
      );
      eyes.scale.y = (1 - .94 * blink) * (1 - (bored ? .28 * pulse(cycle,2,6,1,.8)*(1-hello) : 0));
      // Quick saccades precede the slower head turn. The catchlights and
      // pupil ride the eyeball, and the whole group blinks together.
      gaze.position.x=.012*pulse(cycle,.68,3.34,.114,.17)
        -.013*pulse(cycle,5.28,9.38,.11,.173);
      gaze.position.y=.007*hello+.005*sin(t*1.31);
      const flick = pulse(cycle, 3.79, 4.17, .10, .25);
      ears[0].rotation.z = .18 * flick - .13 * nod;
      ears[1].rotation.z = .15 * nod - .04 * sin(t * 3.6);
      whiskers.rotation.x = .07 * sin(t * 2.6) + .15 * nod;
      const wave = hello ? sin((since - .3) * 4 * PI) : 0;
      paw.rotation.set(-.13 * hello, .42 * hello,
        .04 * breath + hello * (.77 + .20 * wave) -
          (hungry ? .42 * pulse(cycle,7,10,.65,.65)*(1-hello) : 0), 'YXZ');
      scarf.rotation.z = .075 * sin(t * 2.75) + .075 * nod;
      scarf.rotation.y = .12 * sin(t * 1.87);
      tail.rotation.y = .14 * sin(t * 1.44) + .085 * hello * sin(t * 6);
      plume.rotation.z = .17 * sin(t * 2.88) + .12 * hello;
    }
  };
}

// Render small scenes at screen density. Bound the extra GPU work on large
// surfaces without dropping below one physical pixel per CSS pixel.
export function sizeScene(renderer, width, height, density = window.devicePixelRatio) {
  if (!(width > 0 && height > 0)) return false;
  const scale = Math.min(density || 1, 3, Math.max(1, Math.sqrt(2_000_000 / (width * height))));
  const w = Math.max(1, Math.round(width * scale));
  const h = Math.max(1, Math.round(height * scale));
  const canvas = renderer.domElement;
  // CSS handles layout. Resize the backing buffer only when necessary.
  if (canvas.width !== w || canvas.height !== h) renderer.setDrawingBufferSize(w,h,1);
  return true;
}

// A soft daylight environment for the reflective steel, glass and scales.
export function daylight(renderer,scene,sun) {
  renderer.toneMapping = T.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.13;
  renderer.shadowMap.type = T.PCFShadowMap;
  sun.shadow.intensity = .74;
  sun.shadow.radius = 3;
  const bounce = new T.DirectionalLight(0xffefd7,.53);
  bounce.position.set(2,3,8);
  scene.add(bounce);
  const sky = document.createElement('canvas');
  sky.width = 512;
  sky.height = 256;
  const ctx = sky.getContext('2d');
  const gradient = ctx.createLinearGradient(0,0,0,256);
  for(const [p,c] of [[0,'#f8fcff'],[.43,'#bed6e7'],[.51,'#83979a'],[1,'#e5c4a2']]){
    gradient.addColorStop(p,c);
  }
  ctx.fillStyle = gradient;
  ctx.fillRect(0,0,512,256);
  ctx.fillStyle = '#ffffff';
  for(let i=24;i<500;i+=128) ctx.fillRect(i,60,56,55);
  const map = new T.CanvasTexture(sky);
  map.mapping = T.EquirectangularReflectionMapping;
  map.colorSpace = T.SRGBColorSpace;
  scene.environment = map;
  scene.environmentIntensity = .28;
}

function rigConveyor(model) {
  const belt = model.getObjectByName('Conveyor');
  if (!belt) return { update() {} };
  mergeStatic(belt);
  const origin = belt.position.z;
  const beam = new T.Mesh(new T.BoxGeometry(1.27,1.09,.016),
    new T.MeshBasicMaterial({
      color:0x61ffe2, transparent:true, opacity:0, depthWrite:false,
      blending:T.AdditiveBlending
    }));
  beam.position.set(-1.81,1.36,-.68);
  model.add(beam);
  return {
    update(seconds) {
      const distance = 1.29 * pulse(seconds,0,2.75,1.15,1.25);
      belt.position.z = origin - distance;
      const scan = Math.max(pulse(distance, .25, .79, .07, .09),
                            pulse(distance, 1.05, 1.28, .055, .08));
      beam.visible = scan > 0;
      beam.material.opacity = .31 * scan;
    }
  };
}

// A roll-up shutter in the existing opening. The moving section is a single
// rigid leaf with horizontal slats. Its upper edge disappears behind the
// lintel; the same clip plane applies to the sun's shadow map.
function dockDoor(model) {
  const frame=new T.Group(), leaf=new T.Group();
  frame.name='DockDoor';
  leaf.name='Shutter';
  frame.position.set(-4.97,0,-4.84);
  frame.add(leaf);
  model.add(frame);
  const headroom=new T.Plane(new T.Vector3(0,-1,0),3.01);
  const metal=color=>new T.MeshStandardMaterial({
    color,roughness:.44,metalness:.26,clippingPlanes:[headroom],clipShadows:true
  });
  const midnight=metal(0x163348), enamel=metal(0x32728c);
  const steel=metal(0x93c1cb), gold=metal(0xff9414);
  const glass=metal(0x16303c), shine=metal(0x9ee6ef);
  shine.emissive.setHex(0x448e9c);
  function box(group,mat,x,y,z,w,h,d) {
    const mesh=new T.Mesh(new T.BoxGeometry(w,h,d),mat);
    mesh.position.set(x,y,z);
    mesh.receiveShadow=mesh.castShadow=true;
    group.add(mesh);
    return mesh;
  }
  // The lower black seal touches the top of the marked lane at y=.012.
  box(leaf,midnight,0,1.512,0,3.02,3,.085);
  for (let i=0;i<8;i++) {
    const y=.434+i*.347;
    box(leaf,enamel,0,y,.057,2.988,.319,.055);
    box(leaf,steel,0,y+.148,.091,2.986,.018,.015);
  }
  for (const x of [-.935,0,.935]) {
    box(leaf,midnight,x,2.19,.105,.838,.52,.054);
    box(leaf,glass,x,2.19,.136,.734,.39,.025);
    box(leaf,shine,x,2.294,.154,.71,.151,.01);
    box(leaf,shine,x-.128,2.164,.156,.066,.258,.01).rotation.z=-.43;
  }
  box(leaf,gold,0,.17,.087,3,.192,.113);
  for (let i=-5;i<=5;i++) {
    box(leaf,midnight,i*.269,.17,.154,.115,.214,.013).rotation.z=-.62;
  }
  box(leaf,gold,0,2.818,.109,2.98,.163,.058);
  for (const side of [-1,1]) {
    box(frame,midnight,side*1.512,1.51,.128,.101,3,.144);
    box(frame,steel,side*1.512,1.51,.206,.047,3,.017);
  }
  // Keep the status strip above the van so the state is readable at 320dp.
  const signal=new T.MeshBasicMaterial();
  box(frame,new T.MeshStandardMaterial({color:0x0b2228}),0,3.46,.295,1.64,.32,.182);
  box(frame,signal,0,3.46,.392,1.437,.171,.032);
  mergeStatic(frame);
  mergeStatic(leaf);
  let from=0, to=0, begin=0, duration=0, closed=0, known=false;
  function sample(t) {
    if (!duration || t>=begin+duration) return to;
    return T.MathUtils.lerp(from,to,smooth(t,begin,begin+duration));
  }
  return {
    frame,
    set(open,t,instant=false) {
      const next=open ? 0 : 1;
      if (!known || instant) {
        from=to=next;
        duration=0;
        known=true;
      } else if (next!==to) {
        from=sample(t);
        to=next;
        begin=t;
        duration=1.35*Math.sqrt(Math.abs(to-from));
      }
      return Math.max(0,begin+duration-t);
    },
    update(t) {
      const value=sample(t);
      if (value!==closed || !signal.name) {
        closed=value;
        leaf.visible=closed>0;
        leaf.position.y=3*(1-closed);
        signal.name=closed===0 ? 'open' : closed===1 ? 'closed' : 'moving';
        signal.color.setHex(closed===0 ? 0x50ffb9 : closed===1 ? 0xff5722 : 0xffcf47);
      }
      return closed;
    }
  };
}

// One shot per tap. At rest all moving parts return to their authored pose.
export function rigStations(model) {
  const belt = rigConveyor(model);
  function part(name) {
    const group = model.getObjectByName(name);
    mergeStatic(group);
    return group;
  }
  const stock = [1,4,7].map(n=>part('Stock'+n));
  const camera = part('CameraHead'), turntable = model.getObjectByName('Turntable');
  // The two discs sit below the sample on the exported turntable. Keep the
  // sample in its own batch so the lesson can exchange it for the order.
  const sample = new T.Group();
  sample.name='Photo sample';
  sample.add(...turntable.children.filter(child=>child.position.y>.1));
  mergeStatic(sample);
  turntable.add(sample);
  mergeStatic(turntable);
  const shipments = [part('Shipment'),part('ShipmentB')];
  const lid = part('ReturnLid'), van = part('Van'), carton = part('PackingBox');
  const parked = van.position.z;
  // The north door opens at the edge of the cutaway, z = -5.1. Clip only
  // the van and its shadow, leaving shared paint on walls and props alone.
  const threshold = new T.Plane(new T.Vector3(0,0,1),5.1);
  van.traverse(mesh => {
    if (!mesh.isMesh) return;
    const surface = mesh.material.clone();
    surface.clippingPlanes = [threshold];
    surface.clipShadows = true;
    mesh.material = surface;
  });
  let departure = null, lastTrip = 0, gateOpen, door=null;
  function gate(open,seconds,reduced=false) {
    const unknown=gateOpen===undefined;
    gateOpen=typeof open==='boolean' ? open : undefined;
    if (gateOpen===undefined) return;
    door ??= dockDoor(model);
    door.set(gateOpen || !!departure,seconds,reduced || unknown);
  }
  function park(seconds,reduced) {
    van.position.z = parked;
    van.visible = true;
    departure = null;
    if (gateOpen!==undefined) door.set(gateOpen,seconds,reduced);
  }
  function drive(seconds, reduced) {
    const elapsed = seconds - departure.start;
    if (reduced || elapsed >= 4.75) {
      park(reduced ? seconds : departure.start+4.75,reduced);
      return;
    }
    // Reverse through the door along the existing lane. The van's front
    // bumper extends 2.04 m ahead of its origin. Hide it once fully outside.
    const outside = -7.2;
    van.visible = elapsed < 1.9 || elapsed > 2.8;
    van.position.z = elapsed < 1.9
      ? T.MathUtils.lerp(departure.from,outside,smooth(elapsed,.1,1.9))
      : T.MathUtils.lerp(outside,parked,smooth(elapsed,2.8,4.75));
  }
  const glow = new T.PointLight(0xffd671,0,4.5);
  model.add(glow);
  const lamp = new T.PointLight(0xfff8e6,0,3.4);
  lamp.position.set(5.12,2.1,-2.64);
  model.add(lamp);
  function detail(color,w,h,d,metal=false) {
    const surface = metal ? new T.MeshStandardMaterial({color}) :
      new T.MeshBasicMaterial({color,transparent:true,depthWrite:false});
    const mesh = new T.Mesh(new T.BoxGeometry(w,h,d),surface);
    mesh.visible = false;
    model.add(mesh);
    return mesh;
  }
  const label = detail(0xfffaf1,.47,.024,.66,true);
  const tape = detail(0xffce79,.98,.034,.16,true);
  const roll = detail(0x24786e,.18,.24,.32,true);
  const card = detail(0xfff4db,.78,.51,.045,true);
  const print = new T.Group();
  model.add(print);
  for (const [color,w,h,z] of [[0xfffaf1,.83,.85,0],[0x106e71,.71,.59,.03],[0xffbc5b,.36,.38,.05]]) {
    const mesh = detail(color,w,h,.034,true);
    mesh.visible = true;
    mesh.position.set(0,z ? .061 : 0,z);
    print.add(mesh);
  }
  print.visible = false;
  const reader = detail(0x63ffdb,1.05,.025,.04);
  const guides = shipments.map(()=>detail(0x86fff2,1.4,.02,.08));
  const positions = {
    gate:[-4.95,1.38,-.14], receiving:[-1.43,1.84,3.63], sorting:[-1.8,2,-.4],
    storage:[0,2.4,-2.75], photo:[4.5,2.5,-2.6], packing:[5.4,2.15,.34],
    dispatch:[4.85,1.86,3.47], returns:[1.88,1.54,3.6],
  };
  let zone = '', start = -Infinity, speed = 1, lessonPhoto=false;
  return {
    gate,
    cancel() {
      if (!zone) return;
      start = -Infinity;
    },
    // A monotone counter belongs to the saved game. Hydration may supply
    // its initial value with reduced=true to establish a silent baseline.
    depart(seconds,tripId=lastTrip+1,reduced=false) {
      if (!Number.isSafeInteger(tripId) || tripId<=lastTrip || !Number.isFinite(seconds)) return false;
      if (departure && !reduced) return false;
      lastTrip = tripId;
      if (zone==='gate') start=seconds-3;
      if (reduced) {
        park(seconds,reduced);
        return false;
      }
      const clearance=gateOpen===undefined ? 0 : door.set(true,seconds);
      departure = {start:seconds+clearance,from:van.position.z};
      return true;
    },
    play(id,seconds,fast=false,capture=false) {
      if (!Object.hasOwn(positions,id) || (id==='gate' && departure)) return;
      zone = id;
      start = seconds;
      lessonPhoto=id==='photo' && capture;
      speed = lessonPhoto ? 3.7 : fast && id === 'sorting' ? 1.45 : 1;
      glow.position.set(...positions[zone]);
    },
    update(seconds,reduced=false) {
      if (departure) drive(seconds,reduced);
      let closed=0;
      if (door) {
        const {frame}=door;
        frame.visible=gateOpen!==undefined;
        if (frame.visible) {
          if (reduced) door.set(gateOpen,seconds,true);
          closed=door.update(seconds);
        }
        // Pull the parked van just forward of the shutter, clear of the
        // optional parcel cart. A real departure owns the van until parking.
        if (!departure) van.position.z=parked+1.24*closed;
      }
      if (!zone) return;
      if (reduced) start = -Infinity;
      const t = (seconds-start)*speed;
      const at = name => zone === name && t >= 0 ? t : 5;
      const active = name => at(name)<2.75;
      glow.intensity = t < 0 ? 0 : 3.6*pulse(t,0,2.75,.22,.68);
      belt.update(at('sorting'));
      // Print the intake slip and scan its barcode.
      const entry = at('receiving');
      label.visible = reader.visible = active('receiving');
      const paper = pulse(entry,0,2.5,.56,.5);
      label.scale.z = Math.max(.001,paper);
      label.position.set(-1.17,1.25,3.44+.33*paper);
      reader.position.set(-1.17,1.29,3.46+.55*smooth(entry,.56,1.85));
      reader.material.opacity = pulse(entry,.54,2.1,.12,.22);
      // Sliding shelf positions light up in sequence.
      stock.forEach((box,i)=>{
        const lift = pulse(at('storage')-.27*i,0,1.67,.57,.61);
        box.position.z = -3.66 + .65*lift;
        box.position.y = 2.01 + .105*lift;
      });
      const photo = at('photo');
      // The turntable rotates into position, the shutter clicks and a
      // small framed print floats up over the camera for inspection.
      const shutter = lessonPhoto ? pulse(photo,0,.94,.13,.72) : pulse(photo,.77,1.32,.09,.4);
      lamp.intensity = 5*pulse(photo,0,2.56,.5,.66)+21*shutter;
      turntable.rotation.y = lessonPhoto ? 0 : 2*PI*smooth(photo,.04,2.38);
      camera.rotation.x = -.11*pulse(photo,.07,1.39,.5,.4)+.108*shutter;
      camera.rotation.y = -.18*pulse(photo,.02,.82,.29,.42);
      const reveal = lessonPhoto ? 0 : pulse(photo,1,2.7,.41,.38);
      print.visible = reveal>0;
      print.position.set(5.1,1.6+1.04*reveal,-2.26);
      print.rotation.set(-.39,.48,.32-.56*reveal);
      print.scale.setScalar(reveal);
      // A handheld tape dispenser rolls across the top seam.
      const pack = at('packing'), strip = smooth(pack,.28,1.52);
      const seal = pulse(pack,0,2.55,.27,.48);
      tape.visible = roll.visible = active('packing') && seal>0;
      tape.position.set(4.99+.49*strip,1.7,.49);
      tape.scale.set(Math.max(.001,strip),seal,1);
      roll.position.set(4.99+.98*strip,1.84+.24*(1-seal),.49);
      roll.scale.setScalar(seal);
      carton.rotation.y = .15*pulse(pack,1.45,2.72,.44,.56);
      if (pack>1.45) {
        tape.rotation.y = carton.rotation.y;
        roll.visible = false;
      } else tape.rotation.y = 0;
      shipments.forEach((load,i)=>{
        const out = at('dispatch')-i*.35;
        const travel = pulse(out,0,2.32,.87,.92);
        load.position.z = 3.56 + .88*travel;
        guides[i].visible = travel>0;
        guides[i].position.set(load.position.x,.068,load.position.z+.54);
        guides[i].material.opacity = travel;
      });
      const back = at('returns');
      lid.rotation.x = -1.24*pulse(back,0,2.7,.48,.52);
      const receipt = pulse(back,.43,2.19,.53,.59);
      card.visible = receipt>0;
      card.position.set(1.88,.55+1.06*receipt,3.54);
      card.rotation.y = -.35*receipt;
      if (!departure) van.position.z = parked + 1.24*closed + (1-closed)*.87*pulse(at('gate'),0,2.7,1.12,1.02);
      if (t>=2.76) zone='';
    },
  };
}

// One wardrobe per dragon. Geometry stays attached to its joint. Changing a
// colour costs a material update, including on the scarf's two loose ends.
// Costumes only override conflicting slots for the duration of the lesson.
// In particular, a camera strap or a clipboard needs an unobstructed front.
const costumes = {
  buyer: [4,12],
  keeper: [9,13],
  photographer: [10,15],
  packer: [13,20],
  driver: [8,12,16],
  china: [1,13],
  gold: [2,14],
};
function dressed(wear,profession) {
  if (!Object.hasOwn(costumes,profession)) return wear;
  const outfit = costumes[profession];
  return [...outfit,...wear.filter(slot => {
    const kind=Math.floor(slot/4);
    if (kind===2 && ['gold','china'].includes(profession)) return false;
    if (kind===5 && ['buyer','photographer','china'].includes(profession)) return false;
    return !outfit.some(id=>Math.floor(id/4)===kind);
  })];
}

export function wardrobe(actorRoot, rig) {
  const {chest,head} = rig.joints;
  const palette = [0x2675e4,0xf47621,0x41cc9d,0x9970e5];
  const slots = new Map();
  let uniform = '';
  const equipped = Array(6).fill(-1);
  const scarf = new Map();
  actorRoot.traverse(mesh => {
    if (!mesh.isMesh || !/Madder|Vermilion/.test(mesh.material.name)) return;
    const source = mesh.material;
    if (!scarf.has(source)) scarf.set(source,source.clone());
    mesh.material = scarf.get(source);
  });

  const material = (color,roughness=.6,metalness=0) =>
    new T.MeshStandardMaterial({color,roughness,metalness});
  const graphite = material(0x14212e,.42,.15);
  const ivory = material(0xffe9bb,.45);
  const brass = material(0xd99f4b,.28,.6);
  const lens = material(0x91e1ff,.15);
  Object.assign(lens,{transparent:true,opacity:.12,depthWrite:false});

  function build(kind) {
    const mount = kind <= 2 || kind === 4 || ['driver','china','gold'].includes(kind) ? head : chest;
    const group = new T.Group();
    group.name = ['','Frames','Beanie','Vest','Headset','Satchel'][kind] ?? 'Costume '+kind;
    // Work in the original dragon.py mesh space. Subtract the bind pivot,
    // not the live transform, so equipping a nodding dragon is also safe.
    group.position.set(0,mount === head ? -1.29 : -.36,mount === head ? -.02 : 0);
    const fabric = material(0xffffff,kind === 1 ? .29 : .65);
    const trim = material(0xffffff,.38);
    function part(geometry,surface,x=0,y=0,z=0) {
      const mesh = new T.Mesh(geometry,surface);
      mesh.position.set(x,y,z);
      mesh.castShadow = mesh.receiveShadow = !surface.transparent;
      group.add(mesh);
      return mesh;
    }
    function oval(surface,x,y,z,a,b,c) {
      const mesh = part(new T.SphereGeometry(1,22,14),surface,x,y,z);
      mesh.scale.set(a,b,c);
      return mesh;
    }
    function tube(surface,radius,points) {
      const path = new T.CatmullRomCurve3(points.map(point=>new T.Vector3(...point)));
      return part(new T.TubeGeometry(path,(points.length-1)*6,radius,8,false),surface);
    }
    // Elliptical tailored panels. Each ring gives height, half-width,
    // half-depth and the centre of the cross section along the spine.
    function shell(surface,rings) {
      const vertices = [], indices = [], count = 36;
      for (const [i,[y,rx,rz,z]] of rings.entries()) {
        for (let j=0; j<count; j++) {
          const a = 2*PI*j/count;
          vertices.push(rx*sin(a),y,z+rz*Math.cos(a));
          if (i === 0) continue;
          const u = (i-1)*count+j, v = (i-1)*count+(j+1)%count;
          indices.push(u,v,u+count,v,v+count,u+count);
        }
      }
      const geometry = new T.BufferGeometry();
      geometry.setAttribute('position',new T.Float32BufferAttribute(vertices,3));
      geometry.setIndex(indices);
      geometry.computeVertexNormals();
      part(geometry,surface);
    }
    if (kind === 1) {
      // Angled acetate rims wrap around the muzzle. Clear centres retain the
      // iris highlights and leave the eye meshes free to blink underneath.
      for (const s of [-1,1]) {
        const rim = part(new T.TorusGeometry(.133,.017,9,40),fabric,s*.282,1.49,.463);
        rim.scale.y = .91;
        rim.rotation.y = s*.54;
        const glass = oval(lens,s*.282,1.49,.463,.127,.113,.009);
        glass.rotation.y = rim.rotation.y;
        tube(fabric,.014,[[s*.39,1.506,.397],[s*.43,1.525,.28],[s*.41,1.57,.09],[s*.35,1.54,-.036]]);
        oval(brass,s*.401,1.513,.402,.019,.019,.019);
      }
      tube(trim,.016,[[-.17,1.512,.533],[-.09,1.542,.54],[0,1.546,.54],[.09,1.542,.54],[.17,1.512,.533]]);
    } else if (kind === 2) {
      // Ribbed watch cap with a turned cuff and a folded brass badge.
      shell(fabric,[[1.662,.31,.348,.025],[1.75,.304,.322,.019],
        [1.84,.242,.266,.009],[1.909,.149,.17,0],[1.943,.005,.006,0]]);
      shell(trim,[[1.629,.289,.339,.03],[1.64,.33,.364,.03],
        [1.723,.322,.36,.029],[1.74,.299,.332,.024]]);
      for (let i=0;i<24;i++) {
        const a = i*PI/12;
        tube(fabric,.005,[[.33*sin(a),1.65,.03+.364*Math.cos(a)],
          [.323*sin(a),1.716,.029+.36*Math.cos(a)]]);
      }
      oval(trim,0,1.94,0,.045,.021,.045);
      oval(graphite,0,1.683,.399,.06,.052,.014);
      part(new T.BoxGeometry(.047,.047,.012),brass,0,1.683,.414).rotation.z=PI/4;
    } else if (kind === 3) {
      // Padded utility vest with a zip, reflective piping and cargo pockets.
      shell(fabric,[[.48,.306,.329,-.024],[.51,.344,.353,-.024],
        [.639,.351,.362,-.028],[.814,.315,.31,-.024],[.94,.317,.289,-.017],
        [1.015,.276,.267,-.017]]);
      shell(trim,[[.749,.337,.34,-.025],[.798,.323,.323,-.024]]);
      shell(ivory,[[.773,.333,.34,-.025],[.79,.33,.335,-.025]]);
      tube(graphite,.015,[[0,.49,.316],[0,.642,.339],[0,.785,.322],[0,.944,.277],[0,1.01,.258]]);
      part(new T.BoxGeometry(.034,.068,.021),brass,0,.898,.299);
      for (const s of [-1,1]) {
        oval(trim,s*.155,.635,.293,.115,.086,.043).rotation.y=s*.46;
        tube(ivory,.008,[[s*.079,.664,.33],[s*.16,.664,.333],[s*.245,.664,.292]]);
      }
    } else if (kind === 4) {
      // The headband runs behind the antlers to avoid the cap and ears.
      tube(graphite,.039,[[-.439,1.439,.119],[-.479,1.528,-.17],[-.305,1.748,-.288],
        [0,1.843,-.316],[.305,1.748,-.288],[.479,1.528,-.17],[.439,1.439,.119]]);
      tube(fabric,.029,[[-.431,1.645,-.253],[-.28,1.793,-.31],[0,1.872,-.337],
        [.28,1.793,-.31],[.431,1.645,-.253]]);
      for (const s of [-1,1]) {
        oval(graphite,s*.418,1.448,.102,.087,.167,.145);
        oval(fabric,s*.484,1.45,.109,.089,.147,.125);
        oval(trim,s*.545,1.45,.115,.035,.113,.095);
        oval(graphite,s*.576,1.45,.115,.009,.07,.06);
        for (let i=-1;i<=1;i++) {
          part(new T.BoxGeometry(.008,.065-.024*Math.abs(i),.009),ivory,s*.584,1.45,.115+i*.021);
        }
      }
    } else if (kind === 5) {
      shell(graphite,[[.466,.319,.333,-.013],[.538,.36,.366,-.014]]);
      shell(trim,[[.49,.342,.354,-.013],[.519,.355,.365,-.014]]);
      oval(graphite,.044,.492,.33,.258,.153,.107);
      oval(fabric,.044,.492,.365,.25,.144,.108);
      oval(trim,.044,.473,.432,.208,.088,.056);
      tube(graphite,.011,[[-.146,.514,.443],[-.064,.539,.47],[.055,.545,.479],[.152,.538,.467],[.238,.507,.436]]);
      part(new T.BoxGeometry(.027,.057,.012),brass,.162,.514,.477).rotation.z=-.27;
      part(new T.BoxGeometry(.075,.034,.012),ivory,.013,.462,.492);
      for (const s of [-1,1]) {
        part(new T.BoxGeometry(.053,.082,.041),brass,s*.258,.51,.255).rotation.y=s*.72;
      }
    }
    if (kind==='buyer') {
      // A clipped order pad and two checked lines.
      part(new T.BoxGeometry(.29,.37,.065),graphite,0,.729,.369);
      part(new T.BoxGeometry(.248,.31,.014),ivory,0,.725,.407);
      part(new T.BoxGeometry(.13,.056,.035),brass,0,.883,.412);
      for (const y of [.65,.75]) {
        part(new T.BoxGeometry(.112,.018,.009),graphite,.029,y,.418);
        tube(trim,.01,[[-.1,y,.42],[-.079,y-.013,.42],[-.049,y+.022,.42]]);
      }
      trim.color.setHex(0x008978);
    } else if (kind==='keeper') {
      // Handheld scanner with a mint status light and a flared hood.
      part(new T.BoxGeometry(.105,.23,.088),graphite,.148,.697,.345).rotation.z=-.17;
      part(new T.BoxGeometry(.225,.15,.17),graphite,.163,.873,.347);
      part(new T.BoxGeometry(.185,.082,.016),trim,.163,.873,.44);
      part(new T.BoxGeometry(.14,.019,.017),ivory,.163,.873,.45);
      trim.color.setHex(0x31dba4);
    } else if (kind==='photographer') {
      for (const s of [-1,1]) tube(graphite,.019,[[s*.199,1.01,.202],[s*.174,.905,.308],[s*.137,.812,.365]]);
      part(new T.BoxGeometry(.391,.225,.134),graphite,0,.734,.386);
      part(new T.BoxGeometry(.117,.06,.099),brass,-.098,.862,.376);
      for (const [r,z,mat] of [[.109,.457,brass],[.093,.48,graphite],[.067,.501,trim]]) {
        part(new T.CylinderGeometry(r,r,.028,24),mat,0,.734,z).rotation.x=PI/2;
      }
      trim.color.setHex(0x2374af);
      oval(ivory,-.022,.752,.517,.017,.017,.005);
    } else if (kind==='packer') {
      // Roll of packing tape on the work apron.
      part(new T.TorusGeometry(.081,.043,10,22),fabric,-.165,.755,.361);
      part(new T.TorusGeometry(.048,.011,8,22),ivory,-.165,.755,.39);
      part(new T.BoxGeometry(.074,.195,.019),fabric,-.251,.679,.356).rotation.z=-.31;
      fabric.color.setHex(0xf8bd37);
    } else if (kind==='driver') {
      oval(fabric,0,1.664,.396,.319,.029,.199);
      fabric.color.setHex(0x1854b5);
      tube(brass,.011,[[-.29,1.667,.463],[0,1.67,.586],[.29,1.667,.463]]);
    } else if (kind==='china') {
      shell(fabric,[[1.68,.32,.365,.02],[1.81,.303,.317,.02],
        [1.91,.154,.147,.02],[1.93,.01,.01,.02]]);
      shell(brass,[[1.664,.326,.368,.021],[1.717,.325,.364,.02]]);
      oval(brass,0,1.947,.02,.062,.064,.062);
      part(new T.BoxGeometry(.111,.111,.028),brass,0,1.771,.37).rotation.z=PI/4;
      fabric.color.setHex(0xb51b28);
    } else if (kind==='gold') {
      shell(brass,[[1.682,.327,.369,.02],[1.816,.323,.367,.02]]);
      for (let i=0;i<8;i++) {
        const a=i*PI/4;
        part(new T.ConeGeometry(.129,.272,5),brass,.306*sin(a),1.901,.02+.334*Math.cos(a));
        oval(trim,.309*sin(a),1.747,.02+.372*Math.cos(a),.041,.051,.042);
      }
      trim.color.setHex(0x00907b);
    }
    if (kind===3) {
      // Sewn loops, two brass snaps and the enamel identity patch.
      for (const side of [-1,1]) {
        oval(brass,.155*side,.648,.339,.016,.016,.012);
        part(new T.BoxGeometry(.041,.062,.02),graphite,.206*side,.842,.214).rotation.y=.64*side;
      }
      part(new T.BoxGeometry(.136,.078,.018),ivory,-.127,.874,.252).rotation.y=-.441;
      part(new T.BoxGeometry(.067,.02,.011),graphite,-.11,.88,.276).rotation.y=-.441;
    }
    mergeStatic(group);
    mount.add(group);
    return {group,fabric,trim};
  }

  return function wear(activeArray,profession='') {
    const role=Object.hasOwn(costumes,profession) ? profession : '';
    if (role!==uniform) {
      if (uniform) slots.get(uniform).group.visible=false;
      if (role && !slots.has(role)) slots.set(role,build(role));
      if (role) slots.get(role).group.visible=true;
      uniform=role;
    }
    const current=dressed(activeArray,role);
    for (let kind=0;kind<equipped.length;kind++) {
      const selected = current.find(id=>Number.isInteger(id) && Math.floor(id/4)===kind) ?? -1;
      if (selected===equipped[kind]) continue;
      equipped[kind]=selected;
      const tint = palette[selected%4];
      if (kind===0) {
        for (const [source,copy] of scarf) {
          if (selected<0) copy.color.copy(source.color);
          else copy.color.setHex(tint).multiplyScalar(source.name.includes('Madder') ? .69 : 1.18);
        }
        continue;
      }
      if (!slots.has(kind)) slots.set(kind,build(kind));
      const {group,fabric,trim}=slots.get(kind);
      group.visible=selected>=0;
      if (!group.visible) continue;
      fabric.color.setHex(tint);
      trim.color.copy(fabric.color).lerp(ivory.color,.23);
    }
  };
}

// Shop catalogue in installation order. Each group has a bottom-centred
// local origin, so it can also be framed on its own in a product preview.
export function equipment() {
  const finish = (color,metalness=.22,roughness=.39,emissive=0) =>
    new T.MeshStandardMaterial({color,metalness,roughness,emissive});
  const frame=finish(0x2b404c,.48), steel=finish(0xb6c6ca,.72,.31);
  const rubber=finish(0x12212a,.05,.61), paint=finish(0xee8b2e);
  const green=finish(0x208780), paper=finish(0xfff0cd,.02,.73);
  const kraft=finish(0xc88a52,.01,.8), gold=finish(0xfcc46f);
  const mint=finish(0x95fff2,.05,.21,0x3cbba9);
  const amber=finish(0xffb442,.08,.22,0xf4670f);
  const warm=finish(0xffe3ad,.1,.29,0xffc77d);
  const sign=[-1,1], items=[];
  let group;
  function place(name,x,y,z,yaw=0) {
    group=new T.Group();
    group.name=name;
    group.position.set(x,y,z);
    group.rotation.y=yaw;
    items.push(group);
  }
  function part(geometry,material,x,y,z) {
    const mesh=new T.Mesh(geometry,material);
    mesh.position.set(x,y,z);
    mesh.castShadow=mesh.receiveShadow=true;
    group.add(mesh);
    return mesh;
  }
  const box=(mat,x,y,z,w,h,d)=>part(new T.BoxGeometry(w,h,d),mat,x,y,z);
  function drum(mat,x,y,z,r,h,axis='y',top=r) {
    const mesh=part(new T.CylinderGeometry(top,r,h,24),mat,x,y,z);
    if (axis==='x') mesh.rotation.z=-PI/2;
    if (axis==='z') mesh.rotation.x=PI/2;
    return mesh;
  }
  function label(x,y,z,w,h) {
    box(paper,x,y,z,w,h,.008);
    for(const i of [-4,-3,-1,1,2,4])
      box(rubber,x+i*w*.09,y,z+.005,w*.048,h*.68,.004);
  }
  // Detach the animated part before batching the fixed frame by material.
  function mechanism(x,y,z,parts) {
    const movable=new T.Group();
    movable.name='Actuator';
    movable.position.set(x,y,z);
    for (const part of parts) {
      part.position.sub(movable.position);
      movable.add(part);
    }
    mergeStatic(movable);
    group.add(movable);
  }

  // The existing sorter lintel terminates at 2.10 m.
  place('Optical reader',-1.81,2.10,-.70);
  box(frame,0,.04,0,.74,.08,.24);
  box(paint,0,.195,.023,.62,.23,.32);
  box(frame,0,.208,.184,.52,.153,.034);
  for (const s of sign) {
    drum(rubber,s*.13,.21,.22,.068,.062,'z');
    drum(mint,s*.13,.21,.254,.041,.01,'z');
    box(steel,s*.332,.112,0,.04,.139,.095);
  }
  box(green,0,.33,.02,.45,.04,.22);
  box(mint,0,.355,.02,.37,.013,.055);
  mechanism(0,.195,0,group.children.slice(1));

  // Parked beside the inbound pallet, clear of the van's travel.
  place('Parcel cart',-4.04,.019,1.49);
  for(const a of sign) for(const b of sign) {
    drum(rubber,a*.335,.112,b*.415,.112,.075,'x');
    drum(steel,a*.335,.112,b*.415,.059,.081,'x');
    box(frame,a*.31,.18,b*.415,.065,.132,.063);
  }
  box(frame,0,.258,0,.87,.085,1.23);
  box(green,0,.31,0,.84,.025,1.20);
  for(const s of sign) drum(steel,s*.34,.715,-.544,.032,.84);
  drum(paint,0,1.135,-.544,.053,.76,'x');
  for(const z of [-.22,.28]) {
    box(kraft,0,.534,z,.68,.42,.453);
    box(gold,0,.75,z,.12,.012,.455);
    label(.17,.56,z+.228,.185,.102);
  }

  // Low pallet deck and indicator in the free bay left of returns.
  place('Pallet scale',.32,0,3.66);
  for(const a of sign) for(const b of sign)
    drum(rubber,a*.54,.037,b*.47,.079,.074);
  box(frame,0,.114,0,1.38,.08,1.26);
  box(steel,0,.187,0,1.42,.066,1.31);
  for(const s of sign) {
    box(paint,s*.642,.224,0,.092,.011,1.26);
    for(let j=-2;j<=2;j++) box(rubber,s*.642,.233,.237*j,.093,.01,.047).rotation.y=.36;
  }
  drum(frame,-.50,.655,-.57,.042,.87);
  box(green,-.50,1.11,-.57,.39,.258,.135);
  box(rubber,-.50,1.135,-.499,.326,.135,.016);
  for(const j of [-1,0,1]) box(mint,-.5+j*.084,1.137,-.487,.049,.081,.012);

  // An overhead service rail cantilevers from the north beam, well above
  // the highest package when the stock animation lifts it off the rack.
  place('Pendant lights',.04,2.98,-3.62);
  box(frame,0,.947,0,4.55,.09,.097);
  for(const x of [-1.94,1.94]) {
    box(frame,x,.776,-1.18,.096,.342,.10);
    box(frame,x,.947,-.59,.096,.09,1.18);
  }
  for(const x of [-1.8,0,1.8]) {
    drum(steel,x,.596,0,.028,.64);
    drum(paint,x,.282,0,.119,.135);
    drum(frame,x,.147,0,.365,.188,'y',.122);
    drum(gold,x,.052,0,.37,.047);
    drum(warm,x,.015,0,.342,.03);
  }

  // Keep the path along the back of the photo bay clear.
  place('Bin rack',2.39,0,.095);
  for(const a of sign) for(const b of sign)
    box(frame,a*.616,.71,b*.308,.067,1.42,.065);
  for(const y of [.12,.739,1.358]) {
    box(steel,0,y,0,1.32,.069,.71);
    box(paint,0,y,.356,1.32,.068,.018);
    if(y>1)continue;
    for(const s of sign) {
      box(green,s*.283,y+.255,0,.513,.44,.55);
      box(frame,s*.283,y+.432,.276,.226,.063,.025);
      label(s*.283,y+.237,.277,.196,.108);
    }
  }

  // The gap between the kraft roll and the moving carton is 0.52 m.
  place('Thermal printer',4.695,1.008,.27);
  box(frame,0,.094,0,.377,.188,.339);
  box(green,0,.227,-.027,.37,.093,.285);
  drum(green,0,.223,-.141,.11,.372,'x');
  box(steel,0,.167,.174,.319,.041,.04);
  box(mint,.128,.242,.119,.052,.019,.018);
  box(paper,0,.143,.215,.214,.015,.086);
  label(0,.087,.257,.214,.127);
  mechanism(0,.143,.257,group.children.slice(-7));

  place('Roller table',5.09,0,1.515);
  for(const a of sign) for(const b of sign) {
    box(frame,a*1.11,.37,b*.164,.079,.74,.074);
    box(rubber,a*1.11,.03,b*.164,.133,.06,.119);
  }
  for(const s of sign) {
    box(paint,0,.735,s*.359,2.49,.138,.071);
    box(steel,0,.233,s*.164,2.255,.053,.052);
  }
  for(let j=-7;j<=7;j++) drum(steel,.158*j,.76,0,.071,.652,'z');

  // The east-facing fixtures fit between the left wall's vertical beams.
  place('Extractor',-6.845,1.325,-3.11,PI/2);
  box(frame,0,.67,.068,1.34,1.34,.136);
  drum(rubber,0,.67,.151,.617,.047,'z');
  for(let i=0;i<6;i++) {
    const a=i*PI/3;
    const blade=part(new T.SphereGeometry(1,14,8),green,.329*sin(a),.67+.329*Math.cos(a),.20);
    blade.scale.set(.15,.284,.034);
    blade.rotation.z=-a+.37;
  }
  mechanism(0,.67,.2,group.children.slice(-6));
  drum(paint,0,.67,.236,.154,.082,'z');
  for(const r of [.28,.436,.607])
    part(new T.TorusGeometry(r,.015,6,40),steel,0,.67,.278);
  for(const s of sign) box(steel,0,.67,.279,1.244,.021,.02).rotation.z=s*PI/4;

  place('Dispatch display',-6.845,1.31,0,PI/2);
  box(frame,0,.695,.067,2.46,1.39,.134);
  box(rubber,0,.695,.14,2.32,1.257,.027);
  box(mint,-.56,1.147,.162,.88,.066,.016);
  for(let i=0;i<4;i++) {
    const y=.91-.2*i;
    box(i===1?amber:mint,-.956,y,.164,.092,.092,.018);
    box(steel,-.61,y,.164,.404,.053,.018);
    box(frame,.28,y,.164,1.14,.059,.018);
    const w=[.92,.49,.74,.29][i];
    box(i===1?paint:green,w/2-.29,y,.18,w,.06,.014);
  }
  mechanism(-.29,.61,.18,group.children.filter(mesh=>mesh.position.z===.18));

  place('Entry beacons',-4.97,3.585,-4.8);
  for(const x of [-1.57,1.57]) {
    drum(frame,x,.067,0,.191,.134);
    drum(steel,x,.15,0,.162,.048);
    drum(amber,x,.278,0,.143,.22,'y',.134);
    part(new T.SphereGeometry(.134,18,10,0,2*PI,0,PI/2),amber,x,.388,0);
    for(const y of [.205,.349]) drum(gold,x,y,0,.145,.015);
  }
  for(const item of items) mergeStatic(item);
  return items;
}

// Coordinates in the XZ floor plane of studio.py after glTF export. The
// central aisle remains clear with the rental rack and all shop equipment.
export function walkDragon(dragon, actor) {
  const {chest,head,left,right,scarf,tail} = actor.joints;
  const home = dragon.position.clone(), initialTurn = dragon.rotation.y;
  const {sin,cos,atan2,PI,hypot,abs,min,max} = Math;
  const clamp = t => max(0,min(1,t));
  const ease = t => (t=clamp(t), t*t*(3-2*t));
  const angle = delta => atan2(sin(delta),cos(delta));

  // rigDragon batches the feet by material. Skin the small set of vertices
  // below each hip in place, so both planted feet and the outfit stay attached.
  const legs = dragon.children.filter(n => n.isMesh).map(mesh => {
    const position = mesh.geometry.getAttribute('position');
    const base = position.array.slice();
    const weight = new Float32Array(position.count);
    for (let i=0; i<position.count; i++) {
      weight[i] = 1-ease((base[3*i+1]-.14)/.31);
    }
    return {position,base,weight};
  });
  function stride(phase,amount) {
    const step = Math.asin(sin(phase))*.145*amount;
    const lift = cos(phase)*.127*amount;
    for (const {position,base,weight} of legs) {
      for (let i=0; i<weight.length; i++) {
        const k = i*3;
        const side = Math.sign(base[k]);
        position.array[k+1] = base[k+1]+weight[i]*max(0,side*lift);
        position.array[k+2] = base[k+2]+weight[i]*side*step;
      }
      position.needsUpdate = true;
    }
  }

  // A rooted path through free floor space. Each station is [x,z,parent,
  // look-at x,look-at z]. The 1.37 m lane to the van cannot be cut diagonally.
  const nodes = {
    home:[home.x,home.z],
    guide:[home.x,home.z,'home',1,3],
    intake:[-.42,2.18,'home'],
    receiving:[-1.22,2.18,'intake',-1.42,3.45],
    gate:[-2.97,2.18,'receiving',-4.95,-.14],
    terminal:[-2.97,2.18,'gate',-3.17,.61],
    noCode:[-2.97,2.18,'gate',-3.62,3.57],
    cart:[-2.97,2.18,'gate',-3.25,.67],
    sorting:[-.18,.1,'home',-1.8,-.42],
    // Pass in front of the rented shelf and behind the optional bin rack.
    // At the far end the aisle splits toward the stock and the tripod.
    north:[1.1,-.88,'home'],
    crossing:[2.18,-1.08,'north'],
    storage:[2.26,-2.18,'crossing',1.52,-3.4],
    photo:[4.04,-1.73,'crossing',5.13,-2.4],
    aisle:[1.58,1.64,'home'],
    returns:[1.91,1.88,'aisle',1.88,3.54],
    packing:[3.08,1.38,'aisle',5.48,.49],
    dispatch:[3.06,2.17,'packing',4.55,3.56],
  };
  const ancestors = id => {
    const names = [];
    while (id) { names.push(id); id = nodes[id][2]; }
    return names;
  };
  let edge = 'home', zone = '', route = [];
  let arrive = 0, depart = 0, end = 0;
  let previous = 0, phase = 0, pace = 0, turn = initialTurn, tuck = 0;
  let lean = 0, reach = 0, wave = 0, look = 0, pitch = 0, nod = 0;
  const at = () => [dragon.position.x,dragon.position.z];
  const distance = (a,b) => hypot(a[0]-b[0],a[1]-b[1]);

  function go(id,seconds,hold=0,stay=false) {
    if (!hold && (!Object.hasOwn(nodes,id) || nodes[id].length < 5)) return 0;
    const start = at(), target = ancestors(hold ? edge : id);
    // The current point lies on edge -> parent. Choose the end in the new
    // target's subtree. Never teleport to a node, even on a rapid reversal.
    const back = ancestors(edge);
    const split = back.findIndex(name => target.includes(name));
    const join = back[split];
    const path = hold ? [] : [
      ...back.slice(edge === join ? 0 : 1, split+1),
      ...target.slice(0,target.indexOf(join)).reverse(),
    ];
    let from = start, t = seconds, current = edge;
    route = [];
    function add(next) {
      const to = nodes[next], length = distance(from,to);
      if (length > .0001) {
        const bearing = atan2(to[0]-from[0],to[1]-from[1]);
        const before = route.at(-1)?.bearing ?? turn;
        const pivot = .077*abs(angle(bearing-before));
        const duration = length/2.65+.123;
        const segment = nodes[current][2] === next ? current : next;
        route.push({from,to,bearing,segment,start:t,pivot,duration});
        t += pivot+duration;
      }
      current = next;
      from = to;
    }
    for (const next of path) add(next);
    zone = hold ? 'pose' : id;
    previous = seconds;
    arrive = t + (hold ? 0 : .12);
    depart = stay ? Infinity : arrive + (hold || 2.55);
    t = depart;
    if (!stay) for (const next of target.slice(1)) add(next);
    end = t;
    return arrive-seconds;
  }

  function reset() {
    zone = '';
    edge = 'home';
    route.length = 0;
    dragon.position.copy(home);
    dragon.rotation.y = turn = initialTurn;
    chest.rotation.set(0,0,0);
    left.rotation.set(0,0,0);
    right.position.x = .195;
    scarf.scale.setScalar(1);
    tail.scale.setScalar(1);
    phase = pace = tuck = lean = wave = reach = pitch = look = nod = 0;
    stepPose(0,0);
    stride(0,0);
  }

  function stepPose(walk,bob) {
    chest.position.y = .36 + bob;
    chest.rotation.set(lean+.07*pace,.10*walk,.04*walk);
    left.rotation.set(.47*walk-.34*reach,0,-.21*reach);
  }

  function settle(id,seconds) {
    reset();
    const [x,z,_,lookX,lookZ]=nodes[id];
    zone = edge = id;
    arrive=seconds-3;
    previous=seconds;
    end=depart=Infinity;
    dragon.position.set(x,home.y,z);
    dragon.rotation.y=turn=lessonTurn(id,atan2(lookX-x,lookZ-z),3);
    tuck=1;
  }

  function lessonTurn(id,aim,elapsed) {
    // After operating the station, turn to the player to explain the result.
    const facing=id==='noCode' ? -.16 : id==='photo' ? .81 : .32;
    return aim+angle(facing-aim)*smooth(elapsed,1.92,2.79);
  }

  function update(seconds, state={}) {
    if (!zone) return;
    const dt = max(0,seconds-previous);
    previous = seconds;
    if (seconds >= end+.64) { reset(); return; }
    const dest = nodes[zone];
    const elapsed = seconds-arrive;
    const work = seconds >= arrive-.12 && seconds < depart;
    let aim = initialTurn, speed = 0;
    if (work && zone === 'pose') {
      // A greeting or reward takes over right here, including mid-step.
      // The original edge is still valid when we walk back to the aisle.
      aim = .36;
    } else if (work) {
      dragon.position.set(dest[0],home.y,dest[1]);
      edge = zone;
      aim = atan2(dest[3]-dest[0],dest[4]-dest[1]);
      if (zone==='photo') aim -= .92*smooth(elapsed,1.13,2.08);
      if (depart===Infinity) aim=lessonTurn(zone,aim,elapsed);
    } else if (seconds < end) {
      const segment = route.find(s => seconds < s.start+s.pivot+s.duration);
      if (segment) {
        edge = segment.segment;
        const {from,to,start,pivot,duration,bearing} = segment;
        const t = clamp((seconds-start-pivot)/duration);
        // Linear middle with small ease-in and ease-out ramps.
        const ramp = min(.35,.14/duration);
        const progress = (t < ramp ? t*t/(2*ramp) :
          t > 1-ramp ? 1-ramp-(1-t)*(1-t)/(2*ramp) : t-.5*ramp)/(1-ramp);
        const x = from[0]+(to[0]-from[0])*progress;
        const z = from[1]+(to[1]-from[1])*progress;
        const moved = hypot(x-dragon.position.x,z-dragon.position.z);
        dragon.position.set(x,home.y,z);
        speed = dt ? clamp(moved/(dt*2.45)) : pace;
        phase += moved*PI/.54;
        aim = bearing;
      }
    } else {
      edge = 'home';
      dragon.position.copy(home);
    }

    // Resolve the shortest turn, including on an interrupted journey.
    const blend = 1-Math.exp(-15*dt);
    turn += angle(aim-turn)*blend;
    dragon.rotation.y = turn;
    pace += (speed-pace)*blend;
    tuck += ((seconds < end ? 1 : 0)-tuck)*blend;
    tail.scale.set(1-.54*tuck,1,1-.45*tuck);
    const narrow = ease((dragon.position.z-1.62)/.49)*ease(-dragon.position.x/.4);
    right.position.x=.195-.075*narrow;
    scarf.scale.x=1-.23*narrow;
    const step = sin(phase)*pace;
    stride(phase,pace);

    const active = zone==='pose' ? 0 : ease(elapsed/.29)*ease((2.55-elapsed)/.28);
    const tap = (when,width) => ease(1-abs(elapsed-when)/width);
    let bow = 0, arm = 0, swing = 0, yaw = 0, tilt = 0, dip = 0;
    switch (zone) {
      case 'guide':
      case 'gate': // Flag down the courier.
        arm = .96; swing = .38*sin(10*elapsed); tilt = -.08;
        break;
      case 'terminal':
      case 'noCode':
      case 'receiving': // Accept the printed slip, then read it.
        bow = .16; arm = .35+.45*tap(.65,.48); tilt = .23; dip = .17*tap(1.65,.34);
        break;
      case 'sorting': // Follow the two parcels as they pass the scanner.
        yaw = .39*cos(2.5*elapsed); tilt = .35; arm = .3+.42*tap(1.07,.5);
        break;
      case 'storage': // Count the moving cartons on the high shelf.
        yaw = .5-.28*[.4,.89,1.39].filter(t=>elapsed>t).length;
        arm = .74; tilt = -.31; dip = .14*cos(elapsed*12);
        break;
      case 'photo': // Look into the viewfinder, press, then follow the print.
        tilt = .15-.57*ease((elapsed-1.06)/.54);
        arm = .97*tap(.79,.75)+.63*tap(1.82,.53);
        swing = -.29*tap(.87,.46); bow = .32*tap(.68,.61);
        break;
      case 'packing': // Press the strip down and draw the tape across.
        arm = .79; swing = .28-.53*ease((elapsed-.28)/1.21);
        tilt = .21; bow = .13+.16*tap(1.52,.37);
        break;
      case 'cart':
      case 'dispatch': // Send the two loads forward with a double signal.
        arm = .38+.57*(tap(.54,.46)+tap(1.42,.46));
        yaw = -.29+.58*ease((elapsed-.5)/1.2);
        break;
      case 'returns': // Lift the lid and look down into the bin.
        arm = .93*tap(.57,.57); bow = .31*tap(1.31,.86); tilt = .26;
        break;
    }
    const has = type => state.wear?.some(slot=>Math.floor(slot/4)===type);
    if (zone==='sorting' && state.scanner) {
      arm += .45*tap(.61,.3);
      yaw += .34*tap(1.37,.37);
    }
    if (has(1) && ['photo','storage','receiving'].includes(zone)) {
      // Adjust the frames before reading a label or taking a photograph.
      arm += .65*tap(.43,.41);
      tilt += .23*tap(.61,.45);
    }
    if (has(4) && ['gate','dispatch'].includes(zone)) {
      swing -= .6*tap(.66,.46);
      dip += .24*sin(elapsed*8);
    }
    if (has(5) && ['returns','packing'].includes(zone)) {
      arm -= .58*tap(.52,.39);
      tilt += .28*tap(.64,.41);
    }
    if (has(0)) scarf.rotation.z += .24*pace*sin(phase);
    if (has(2)) head.rotation.z += .15*active*sin(elapsed*4.9);
    if (has(3)) bow += .1*active*tap(1.5,.4);
    lean += (active*bow-lean)*blend;
    reach += (active*arm-reach)*blend;
    wave += (active*swing-wave)*blend;
    look += (active*yaw-look)*blend;
    pitch += (active*tilt-pitch)*blend;
    nod += (active*dip-nod)*blend;
    stepPose(step,.041*pace*sin(phase)*sin(phase));
    // actor.update() has already authored the idle, greeting and mood pose.
    right.rotation.x += -.42*step-.41*reach;
    right.rotation.y += -.55*reach+wave;
    right.rotation.z += .68*reach+wave;
    head.rotation.x += pitch+nod;
    head.rotation.y += look;
  }
  return {
    go,update,reset,settle,
    hold: (seconds,duration)=>go('',seconds,duration),
    get busy() { return Boolean(zone); },
    get done() { return end+.64; }
  };
}

// All activity here is local to the scene. Times use its simulation clock,
// which stands still when the app or the WebView is hidden.
const workSites = ['sorting','photo','receiving','packing','gate','storage','returns','dispatch'];
// A lesson is a temporary visit in the real warehouse. The vector identifies
// the centre of the final shot (world x,y,z); the last number is its zoom.
const lessons = {
  desk:      ['receiving',-1.528,1.298,2.898,4.105],
  tracking:  ['receiving',-1.51,1.21,3.06,3.8],
  terminal:  ['terminal',-3.53,1.007,1.23,3.82],
  receiving: ['receiving',-1.56,1.23,2.97,3.45],
  noCode:    ['noCode',-3.49,1.187,2.98,3.669],
  photo:     ['photo',4.936,1.219,-2.788,3.44],
  sorting:   ['sorting',-1.22,1.81,-.9,2.31],
  cart:      ['cart',-2.826,1.32,.176,2.378],
  storage:   ['storage',.95,1.34,-2.94,3.13],
  assembly:  ['storage',.87,1.39,-2.97,2.8],
  packing:   ['packing',4.79,1.23,.76,3.02],
  dispatch:  ['dispatch',4.33,1.115,2.98,3.035],
  road:      ['gate',-4.24,1.06,-.12,2.23],
  home:      ['guide',.648,.977,1.44,3.792],
};
const lessonOf = state => Object.hasOwn(lessons,state.lesson) ? state.lesson : '';

// The fittings are local to the training route. A borrowed cart shares
// geometry with the shop model but never moves or unlocks the player's one.
function lessonProps(model,cart) {
  const fixtures = new T.Group(), materials=new Map();
  fixtures.name='Training';
  model.add(fixtures);
  const frame=0x1b3640, inset=0x11242b, mint=0x6ef3ca, paper=0xfff7df;
  const teal=0x00776c, amber=0xffaf39, wood=0xb4682f, red=0xcb442d;
  function group(name,x,y,z) {
    const g=new T.Group();
    g.name=name;
    g.position.set(x,y,z);
    fixtures.add(g);
    return g;
  }
  function block(g,c,x,y,z,w,h,d) {
    if (!materials.has(c)) materials.set(c,new T.MeshStandardMaterial({
      color:c,roughness:.59,emissive:c===mint ? 0x137453 : 0,
    }));
    const mesh=new T.Mesh(new T.BoxGeometry(w,h,d),materials.get(c));
    mesh.position.set(x,y,z);
    mesh.castShadow=mesh.receiveShadow=true;
    g.add(mesh);
    return mesh;
  }
  const terminal=group('Courier terminal',-3.16,0,.24);
  block(terminal,frame,0,.064,0,.71,.12,.58);
  block(terminal,teal,0,.73,0,.42,1.35,.34);
  block(terminal,frame,0,1.44,0,.86,.81,.39);
  block(terminal,inset,0,1.51,.2,.74,.53,.023);
  for (let i=0;i<3;i++) {
    block(terminal,mint,-.254,1.65-i*.14,.222,.06,.06,.018);
    block(terminal,paper,-.04*i,1.65-i*.14,.222,.38-.08*i,.032,.018);
  }
  block(terminal,amber,0,1.14,.204,.66,.061,.03);
  block(terminal,paper,0,1.05,.252,.413,.17,.013).rotation.x=-.31;
  block(terminal,mint,0,1.86,0,.42,.049,.17);
  mergeStatic(terminal);
  const noCode=group('NO CODE',-3.68,0,3.54);
  block(noCode,frame,0,.49,0,1.46,.87,.87);
  for (const s of [-1,1]) {
    block(noCode,amber,s*.68,1,0,.063,.44,.91);
    block(noCode,red,0,1,s*.422,1.38,.37,.058);
    block(noCode,wood,s*.298,1.17,0,.523,.463,.656);
    block(noCode,paper,s*.298,1.409,0,.108,.018,.66);
  }
  block(noCode,amber,0,.67,.454,1.36,.42,.04);
  // Pixel lettering on the front plate. No fonts or DOM textures needed.
  const glyphs={N:[17,25,21,19,17],O:[14,17,17,17,14],C:[15,16,16,16,15],
    D:[30,17,17,17,30],E:[31,16,30,16,31]};
  for (const [index,letter] of [...'NOCODE'].entries()) {
    const x=(index-2.5)*.185+(index<2?-.033:.033);
    glyphs[letter].forEach((line,j)=>{
      for (let i=0;i<5;i++) if (line & (16>>i)) {
        block(noCode,inset,x+(i-2)*.031,.67+(2-j)*.054,.481,.032,.055,.015);
      }
    });
  }
  mergeStatic(noCode);

  const slots=group('Sorting bins',-1.68,0,-2.46);
  // Keep the lowest row clear of the optical reader, even with all upgrades.
  const rackFrame=group('Sorting stand',-1.68,0,-2.46);
  block(rackFrame,frame,0,.31,0,2.08,.62,.38);
  slots.position.y=.58;
  block(slots,frame,0,1.53,0,2.1,3,.41);
  const strokes=['abcdef','bc','abged','abgcd','fgbc','afgcd','afgecd','abc','abcdefg','abcdfg'];
  const bars=[[0,1],[1,.5],[1,-.5],[0,-1],[-1,-.5],[-1,.5],[0,0]];
  function digit(g,value,x,y,z,size) {
    for (const s of strokes[value]) {
      const [a,b]=bars[s.charCodeAt(0)-97];
      block(g,mint,x+.068*a*size,y+.133*b*size,z,(a ? .033 : .161)*size,(a ? .134 : .03)*size,.017);
    }
  }
  for (let i=0;i<9;i++) {
    const x=(i%3-1)*.68, y=2.686-Math.floor(i/3)*.63;
    block(slots,teal,x,y,.256,.625,.568,.13);
    block(slots,inset,x,y+.044,.333,.572,.393,.027);
    block(slots,amber,x,y-.201,.375,.59,.099,.125);
    digit(slots,i+1,x,y+.046,.355,1);
  }
  mergeStatic(slots);
  const cells=group('Storage cells',-.66,2.35,-3.04);
  const turntable=model.getObjectByName('Turntable');
  const sample=turntable.getObjectByName('Photo sample');
  const shoe=group('Training sneaker',0,.097,0);
  turntable.add(shoe);
  shoe.rotation.y=-.22;
  const trolley=cart.clone();
  trolley.name='Training cart';
  trolley.position.set(-3.23,.019,.15);
  trolley.rotation.y=PI;
  fixtures.add(trolley);

  // Bind the protective frame to the carton, including its final turn.
  const crate=group('Protective crate',0,0,0);
  model.getObjectByName('PackingBox').add(crate);
  for (const s of [-1,1]) {
    for (const y of [.12,.56]) {
      block(crate,wood,0,y,s*.396,1.133,.114,.071);
      block(crate,wood,s*.523,y,0,.069,.114,.743);
    }
    for (const x of [-.46,.46]) block(crate,0xe4af6b,x,.35,s*.45,.088,.68,.047);
  }
  mergeStatic(crate);
  const dress=dressLessons(model,fixtures,shoe);
  return (id,t,reduced,workshop) => {
    fixtures.visible=Boolean(id);
    terminal.visible=id==='terminal';
    noCode.visible=id==='noCode';
    slots.visible=id==='sorting' || id==='cart';
    rackFrame.visible=slots.visible;
    cells.visible=id==='storage' || id==='assembly';
    shoe.visible=id==='photo';
    sample.visible=!shoe.visible;
    trolley.visible=id==='cart';
    crate.visible=id==='packing';
    dress(id,t,reduced,workshop);
    if (crate.visible) crate.scale.y=reduced ? 1 : .03+.97*smooth(t,1.59,2.67);
    if (trolley.visible) trolley.position.z=.15-1.3*(reduced ? 1 : smooth(t,.28,2.79));
  };
}

// Use the same orthographic camera and lighting throughout. On longer walks
// widen the shot and track the hero before closing in on the next station.
export function lessonCamera(camera,model,hero,activity,cart) {
  const base=camera.position.clone();
  const origin=new T.Vector3(0,1.42,0);
  const from=new T.Vector3(), to=new T.Vector3(), moving=new T.Vector3();
  let id='', props, start=0, zoom=1, targetZoom=1, duration=0;
  return (seconds,reduced) => {
    if (id!==activity.lesson) {
      id=activity.lesson;
      start=seconds;
      from.copy(camera.position);
      zoom=camera.zoom;
      duration=.69;
      if (id) {
        props ??= lessonProps(model,cart);
        const [,x,y,z,scale]=lessons[id];
        to.set(x,y,z).sub(origin).add(base);
        targetZoom=scale;
        duration=Math.max(duration,activity.arrival-start+.47);
      } else {
        to.copy(base);
        targetZoom=1;
      }
    }
    if (!props || (!id && !duration)) return;
    props(id,seconds-activity.arrival,reduced,activity.workshop);
    if (!duration) return;
    const elapsed=reduced ? duration : seconds-start;
    if (duration>1.22 && elapsed<duration) {
      const follow=smooth(elapsed,0,.56), finish=smooth(elapsed,duration-.82,duration);
      moving.copy(hero.position).add(base);
      camera.position.copy(from).lerp(moving,follow).lerp(to,finish);
      camera.zoom=T.MathUtils.lerp(T.MathUtils.lerp(zoom,1.94,follow),targetZoom,finish);
    } else {
      const progress=smooth(elapsed,0,duration);
      camera.position.lerpVectors(from,to,progress);
      camera.zoom=T.MathUtils.lerp(zoom,targetZoom,progress);
    }
    if (elapsed>=duration) {
      camera.position.copy(to);
      camera.zoom=targetZoom;
      duration=0;
    }
    camera.updateProjectionMatrix();
  };
}
const gearSites = ['sorting','receiving','dispatch','storage','storage','packing','packing','photo','dispatch','gate'];
const gestures = ['food','meal','wear','upgrades','design','wash','clean','play'];

function gestureProps(root) {
  // Pool the small transient meshes; for the close-up portrait they share the
  // dragon's coordinates, so the same arcs work at both authored scales.
  const group = new T.Group(), toy = new T.Group(), food = new T.Group();
  root.add(group);
  group.add(toy,food);
  group.visible = false;
  const sphere = new T.SphereGeometry(1,14,10);
  const cube = new T.BoxGeometry(1,1,1);
  function solid(parent,geometry,color,w,h,d,x=0,y=0,z=0) {
    const obj = new T.Mesh(geometry,new T.MeshStandardMaterial({color,roughness:.38}));
    obj.scale.set(w,h,d);
    obj.position.set(x,y,z);
    parent.add(obj);
    return obj;
  }
  solid(toy,cube,0xd8883a,.36,.3,.34);
  solid(toy,cube,0xffde8a,.081,.31,.352);
  solid(toy,cube,0xfff6dc,.09,.1,.01,.092,0,.171);
  // Goods.slotIndex ordering. Build a fruit once on first use, not on every
  // idle frame or before the owner visits the store. Keep all parts in 3D.
  const fruits = new Map();
  function snack(slot) {
    if (!fruits.has(slot)) {
      const serving=new T.Group();
      const round=(color,r,x=0,y=0,z=0,a=1,b=1)=>
        solid(serving,sphere,color,r*a,r*b,r,x,y,z);
      const leaves=(y,count=1)=>{
        for (let i=0; i<count; i++) {
          const angle=count===1 ? -.68 : (i/(count-1)-.5)*1.72;
          round(i%2 ? 0x199653 : 0x58ba2b,.036,-.075*sin(angle),y+.065*Math.cos(angle),0,1.09,3).rotation.z=angle;
        }
      };
      switch (slot) {
        case 0: round(0xffaa09,.148,0,0,0,1.06,1.34).rotation.z=.43; leaves(.15); break;
        case 1:
          for (const s of [-1,1]) round(0xff8064,.153,.052*s,0,0,.86,1.1);
          leaves(.13); break;
        case 2: round(0xffb211,.149,0,-.036,0,1,1.28); leaves(.112,5); break;
        case 3:
          round(0xf42933,.167,0,.028);
          round(0xeb1d27,.115,0,-.078);
          for (const s of [-1,0,1]) round(0xffdfa1,.014,s*.085,.036,.165-.025*Math.abs(s));
          leaves(.127,3); break;
        case 4:
          round(0xbcd921,.155,0,-.056);
          round(0xbcd921,.108,0,.069,0,1,1.28);
          leaves(.177); break;
        case 5:
          for (const [radius,color,z] of [[.21,0x27974c,0],[.186,0xffefe1,.016],[.157,0xf03e4d,.03]]) {
            solid(serving,new T.CylinderGeometry(radius,radius,.127,20,1,false,0,PI),
              color,1,1,1,0,.071,z).rotation.set(PI/2,-PI/2,0);
          }
          for (const s of [-1,0,1]) round(0x36140d,.015,s*.076,.006,.092);
          break;
        case 6:
          round(0x458526,.166,0,-.038,0,.92,1.28);
          round(0xcee65c,.123,0,-.035,.103,.99,1.43);
          round(0xab5729,.071,0,-.069,.2);
          break;
        case 7:
          round(0xb36f31,.169,0,0,0,1,1.09);
          round(0xbddc27,.151,0,0,.068);
          round(0xfff4cf,.04,0,0,.198);
          for(let i=0;i<7;i++) round(0x321807,.012,.081*sin(i*.9),.081*Math.cos(i*.9),.197);
          break;
        case 8: round(0xff7401,.177); leaves(.15); break;
        case 9:
          for(let row=0;row<3;row++) for(let i=0;i<=row;i++) {
            round(i%2 ? 0x8c52d4 : 0x6727b7,.079,(i-row/2)*.122,row*.111-.13,.02*(i%2));
          }
          leaves(.14); break;
        case 10:
          for (const s of [-1,1]) {
            round(0xc00025,.112,s*.101,-.044);
            round(0x569829,.014,s*.052,.111,0,1,8).rotation.z=s*.45;
          }
          leaves(.186); break;
        case 11: round(0xfb2687,.164,0,0,0,.93,1.26); leaves(.138,3); break;
        default: round(0xffe7b5,.164,0,0,0,1.19,.83);
      }
      food.add(serving);
      fruits.set(slot,serving);
    }
    for(const [id,serving] of fruits) serving.visible=id===slot;
  }
  const star = new T.OctahedronGeometry(1);
  const sparkles = Array.from({length:9},()=>solid(group,star,0xffca36,.08,.08,.08));
  const suds = new T.MeshStandardMaterial({color:0x8bedff,transparent:true,opacity:.63,
    depthWrite:false,roughness:.09,metalness:.18,emissive:0x145264});
  function clear() {
    group.visible = false;
    toy.visible = food.visible = false;
    for (const p of sparkles) p.visible = false;
  }
  function show(t,kind,slot) {
    group.visible = true;
    if (kind==='food' || kind==='meal') {
      // Toss from a paw, catch at the muzzle, take a bite.
      const u = smooth(t,.17,1.01), catchIt = smooth(t,.83,1.13);
      if (!food.visible && t<1.12) snack(slot);
      food.visible = t<1.12 && t>.05;
      food.position.set(.52*(1-u),.9+.42*u+.57*sin(u*PI),.49+.27*u);
      food.rotation.z = -.43 + .57*u;
      food.scale.setScalar(smooth(t,.05,.21)*(1-catchIt));
    }
    if (kind==='play' || kind==='juggle') {
      const u = smooth(t,.14,1.18), height = 4*u*(1-u);
      toy.visible = t>.01 && t<1.65;
      toy.scale.setScalar(pulse(t,.01,1.65,.14,.37));
      toy.position.set(.55-1.02*u,.97+1.14*height,.49+.23*height);
      toy.rotation.set(.23+2*PI*u,.22,1.4*u);
    }
    const water = kind==='wash', sweeping = kind==='clean';
    const delay = kind==='food' || kind==='meal' ? 1.02 : .21;
    for (const [i,p] of sparkles.entries()) {
      const u = (t-delay-.047*i)/(water ? 1.73 : 1.19);
      p.visible = u>0 && u<1 && kind!=='juggle';
      if (!p.visible) continue;
      const a = i*2*PI/sparkles.length;
      const r = .48+.5*u;
      const size = (.073+(i%3)*.019)*sin(u*PI);
      p.geometry = water ? sphere : star;
      if (water) {
        p.material = suds;
        p.position.set(.57*sin(a),.32+1.65*u,.31+.34*Math.cos(a));
        p.scale.setScalar(size*1.26);
      } else {
        p.material = p.userData.surface;
        p.material.color.setHex(i%2 ? 0xffd23b : 0xfffcdb);
        p.material.emissive.setHex(i%2 ? 0xee5c00 : 0x7fa672);
        const y = sweeping ? .08+.34*u : 1.1+.69*sin(a)+.47*u;
        p.position.set(r*Math.cos(a),y,sweeping ? r*sin(a) : .22-.41*sin(a));
        p.scale.set(size*.73,size*1.63,size*.73);
        p.rotation.y = 5*u;
        p.rotation.z = sweeping ? .45*sin(a) : .24*sin(2*a);
      }
    }
  }
  for (const p of sparkles) p.userData.surface=p.material;
  return {clear,show};
}

// One director schedules both the isometric stage and the rotating preview.
// Ambient errands are deliberately separate from game actions and rewards.
export function animateDragon(root,actor,walk,stations,gear=[],random=Math.random) {
  const {head,chest,eyes,jaw,ears,left,right,tail,scarf} = actor.joints;
  const props = gestureProps(root);
  const {cos,sin} = Math;
  const poses = ['stretch','juggle','dance','ponder'];
  const bases = gear.map(g=>g.position.clone());
  const actuators = gear.map(g=>g.getObjectByName('Actuator'));
  const highlights = gear.map((item,i)=> {
    if (![2,3,9].includes(i)) return [];
    const glow=[];
    item.traverse(child=>{
      if (!child.material?.emissive.getHex()) return;
      child.material=child.material.clone();
      glow.push(child.material);
    });
    return glow;
  });
  function drive(i,power,t) {
    const item=gear[i], part=actuators[i], base=bases[i];
    switch (i) {
      case 0: part.rotation.x=.38*power*sin(t*6); break;
      case 1: item.position.z=base.z+.89*power; break;
      case 4: item.position.z=base.z+.23*power; break;
      case 5: part.scale.y=1+2.1*power; break;
      case 6: item.position.x=base.x-.18*power; break;
      case 7: part.rotation.z=6*PI*smooth(t,.04,2.61); break;
      case 8: part.scale.x=1+.42*power*cos(t*6); break;
      default:
        for(const mat of highlights[i]) mat.emissiveIntensity=1+power*(2.3+1.8*cos(t*8));
    }
  }
  const floor = root.position.y;
  let pending=null, lastId=0, gesture=null, job=null, idleAt=3.25;
  let previousSite='',previousPose='', stroll=false;
  let state={};
  let lesson='',arrival=0,still=false;
  function choose(items,previous) {
    const options=items.filter(id=>id!==previous);
    return options[Math.floor(random()*options.length)];
  }
  function stop() {
    props.clear();
    root.position.y=floor;
    actor.cancelGreeting();
    gesture=job=null;
    stations?.cancel();
    for (let i=0;i<gear.length;i++) {
      gear[i].position.copy(bases[i]);
      gear[i].scale.setScalar(1);
      drive(i,0,0);
    }
  }
  function visit(zone,t,autonomous=false) {
    if (lesson || !stations || !workSites.includes(zone)) return;
    stop();
    const approach=walk?.go(zone,t) ?? 0;
    job={zone,start:t+approach};
    stations.play(zone,job.start,state.scanner);
    idleAt=(walk?.done ?? t+3)+(autonomous ? 2.7 : 5.5)+random()*4;
  }
  function greet(t,yaw) {
    if (lesson) return;
    stop();
    walk?.hold(t,1.9);
    actor.greet(t,yaw);
    idleAt=(walk?.done ?? t+2)+4.3;
  }
  function perform(t,kind,slot=-1) {
    stop();
    gesture={start:t,kind,slot};
    if (walk?.busy) walk.hold(t,2.55);
    idleAt=Math.max(t+2.55,walk?.done ?? 0)+2.9+random()*3.7;
  }
  function receive(next,t,reduced=false) {
    const previousFrame=state.workshop?.photoFrame;
    state=next.profession ? {...next,wear:dressed(next.wear ?? [],next.profession)} : next;
    const event=next.reaction;
    if (Number.isSafeInteger(event?.id) && event.id>lastId && gestures.includes(event.kind)) {
      lastId=event.id;
      pending=event;
    }
    if (!event || reduced) pending=null;
    const id=walk ? lessonOf(next) : '';
    if (id || lesson) {
      pending=null;
      if (id==='photo' && id===lesson && !reduced &&
          next.workshop?.photoFrame!=null && previousFrame!==next.workshop.photoFrame) {
        stations.play('photo',t,false,true);
      }
      if (id===lesson && still===reduced) return;
      lesson=id;
      still=reduced;
      stop();
      arrival=t;
      if (!lesson) {
        if (reduced) walk.reset();
        else walk.hold(t,.14);
        idleAt=t+5;
      } else {
        idleAt=Infinity;
        const [zone]=lessons[lesson];
        if (reduced) walk.settle(zone,t);
        else {
          arrival+=walk.go(zone,t,0,true);
          // A camera exposure belongs to the player's shutter. The moving
          // stock animation would slide through the interactive rack labels.
          if (workSites.includes(zone) && !['desk','tracking','photo','storage','assembly'].includes(id)) {
            job={zone,start:arrival};
            stations.play(zone,arrival,state.scanner);
          }
        }
      }
      return;
    }
    if (reduced) {
      stop();
      walk?.reset();
      idleAt=t+4;
    } else if (pending && !next.paused) {
      perform(t,pending.kind,pending.slot);
      pending=null;
    }
  }

  function gesturePose(t,kind,slot) {
    const amount=pulse(t,0,2.55,.29,.45);
    const beat = sin(10*t)*amount;
    const jab=(at,w)=>pulse(t,at-w,at+w,w,w);
    const hop=(from,duration,h)=>{
      const u=T.MathUtils.clamp((t-from)/duration,0,1);
      return 4*h*u*(1-u);
    };
    const happy=kind==='meal'||kind==='food';
    if (gestures.includes(kind)||kind==='juggle') props.show(t,kind,slot);
    if (happy) {
      const bite=jab(1.01,.31), chew=pulse(t,1.11,2.19,.16,.25);
      head.rotation.x += -.34*jab(.69,.46)+.24*bite+.105*chew*cos(t*18);
      jaw.rotation.x += .29*bite+.13*chew*(1+sin(t*18));
      head.rotation.y *= 1-amount;
      right.rotation.z += .96*jab(.44,.42);
      left.rotation.x -= .71*amount;
      eyes.scale.y *= 1-.87*chew;
      chest.rotation.z += .12*chew*sin(t*6);
      tail.rotation.y += .28*beat;
      if (kind==='meal') chest.scale.z += .11*chew;
    } else if (kind==='wear') {
      const type=Math.floor(slot/4);
      const turn=amount*sin(t*3.6);
      chest.rotation.y += turn*(type===3 ? .77 : .38);
      head.rotation.y -= .45*turn;
      head.rotation.z += .16*turn;
      right.rotation.z += .79*amount + .19*beat;
      left.rotation.z -= .73*amount;
      if (type===0) scarf.rotation.y += .55*beat;
      if (type===1 || type===2) {
        right.rotation.y -= .97*jab(.68,.51);
        head.rotation.x += .24*jab(.77,.49);
      }
      if (type===4) {
        chest.rotation.z += .17*beat;
        head.rotation.x += .19*beat;
      }
      if (type===5) {
        head.rotation.x += .46*jab(1.33,.65);
        right.rotation.z -= .98*jab(1.33,.65);
      }
    } else if (kind==='wash') {
      head.rotation.y += .48*amount*sin(t*17);
      ears[0].rotation.z += .31*beat;
      ears[1].rotation.z -= .31*beat;
      eyes.scale.y *= 1-.89*amount;
      chest.rotation.z += .09*beat;
      tail.rotation.y += .34*beat;
    } else if (kind==='clean') {
      const sweep = sin(6*t)*amount;
      chest.rotation.set(.33*amount,.68*sweep,.12*sweep);
      head.rotation.x += .3*amount;
      right.rotation.y -= .57*amount;
      right.rotation.z -= .34*amount;
      tail.rotation.y += .58*sweep;
      left.rotation.x -= .54*amount;
    } else if (kind==='upgrades'||kind==='design') {
      const item=kind==='upgrades' ? gear[slot] : null;
      if (item?.visible) {
        const rise=pulse(t,0,1.42,.42,.5);
        item.position.y=bases[slot].y+.36*rise;
        item.scale.setScalar(1+.14*rise);
        const direction=item.position.x>root.position.x ? 1 : -1;
        head.rotation.y += direction*.63*amount;
        chest.rotation.y += direction*.35*amount;
      } else {
        chest.rotation.y += .55*amount*sin(t*3);
        head.rotation.x -= .31*amount;
      }
      right.rotation.z += (1.2+.19*cos(9*t))*amount;
      left.rotation.z -= (kind==='design' ? 1.27 : .48)*amount;
      root.position.y += hop(.34,.54,.22)+hop(1.12,.48,.12);
    } else if (kind==='stretch') {
      left.rotation.z -= 1.53*amount;
      right.rotation.z += 1.31*amount;
      chest.rotation.z += .23*amount*sin(t*3);
      head.rotation.x -= .24*amount;
      eyes.scale.y *= 1-.77*amount;
      jaw.rotation.x += .24*amount;
    } else if (kind==='ponder') {
      chest.rotation.y += .41*amount;
      right.rotation.y -= .78*amount;
      right.rotation.z += .77*amount;
      head.rotation.z -= .29*amount;
      head.rotation.x += .21*amount;
      ears[0].rotation.z += .22*beat;
    } else if (kind==='dance') {
      chest.rotation.z += .21*amount*sin(t*8);
      right.rotation.z += .67*amount+.39*beat;
      left.rotation.z -= .74*amount-.35*beat;
      head.rotation.z -= .34*beat;
      tail.rotation.y -= .37*beat;
    } else {
      const lift=jab(.37,.35), caught=jab(1.26,.45);
      right.rotation.z += 1.04*lift;
      left.rotation.z -= .91*caught;
      left.rotation.x -= .5*caught;
      head.rotation.y += .43*amount*cos(t*3);
      head.rotation.x -= .59*jab(.68,.56);
      if (kind==='play') root.position.y += hop(1.39,.55,.21);
    }
  }
  function update(t,reduced=false) {
    if (!reduced && !state.paused && t>=idleAt && !walk?.busy) {
      stroll=Boolean(walk)&&!stroll;
      if (stroll) {
        previousSite=choose(workSites,previousSite);
        visit(previousSite,t,true);
      } else {
        previousPose=choose(poses,previousPose);
        perform(t,previousPose);
      }
    }
    root.position.y=floor;
    actor.update(t,state.bored,state.hungry);
    walk?.update(t,state);
    stations?.update(t,reduced);
    // Once the demonstration finishes, look up from the object, check in
    // with the player and occasionally point back to the working surface.
    if (lesson && !reduced && t>arrival+2.7) {
      const time=t-arrival-2.7;
      const beat=time%8.4;
      const notice=pulse(beat,.01,2.17,.51,.49);
      const explain=pulse(beat,4.01,6.8,.52,.57);
      head.rotation.x+=-.233*smooth(time,0,.48)+.158*explain+.068*notice*sin(beat*7.3);
      head.rotation.y+=notice*.14-explain*.24;
      head.rotation.z-=notice*.082;
      ears[1].rotation.z+=.16*notice;
      right.rotation.z+=notice*(.52+.17*sin(beat*9));
      right.rotation.x-=.21*notice;
      left.rotation.z-=.39*explain;
      jaw.rotation.x+=.073*notice*(1+sin(beat*14));
    }
    if (gesture) {
      const u=t-gesture.start;
      if (u>=2.55) stop();
      else gesturePose(u,gesture.kind,gesture.slot);
    }
    if (job) {
      const u=t-job.start;
      if (u>=0) {
        for (let i=0;i<gear.length;i++) {
          const item=gear[i];
          if (gearSites[i]!==job.zone || !item.visible) continue;
          drive(i,pulse(u,.04,2.61,.69,.63),u);
        }
        if (u>=2.7) job=null;
      }
    }
  }
  return {receive,visit,greet,update,get workshop(){return state.workshop;},get lesson(){return lesson;},get arrival(){return arrival;}};
}

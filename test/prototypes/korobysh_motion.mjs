// Offline simulation against the real warehouse. Run from 2a-user with Node 24.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { registerHooks } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const three = new URL('../../../2a-logistic-site/node_modules/three/', import.meta.url);
registerHooks({
  resolve(specifier, context, next) {
    const entry = specifier === 'three' ? 'build/three.module.js'
      : specifier.startsWith('three/addons/') ? specifier.replace('three/addons/', 'examples/jsm/')
      : null;
    return entry ? {url: new URL(entry, three).href, shortCircuit: true} : next(specifier, context);
  }
});

const {GLTFLoader} = await import('three/addons/loaders/GLTFLoader.js');
const T = await import('three');
const {Box3,Vector3} = T;
const motion = await import('../../prototypes/korobysh/motion.js');
const {rigStations, rigDragon, walkDragon, wardrobe, equipment, animateDragon, sizeScene} = motion;
const data = await readFile(new URL('../../prototypes/korobysh/warehouse.glb',import.meta.url));
const {scene} = await new GLTFLoader().parseAsync(
  data.buffer.slice(data.byteOffset,data.byteOffset+data.length), '');
const dragon = scene.getObjectByName('Dragon');
const actor = rigDragon(dragon);
const home = dragon.position.clone(), orientation = dragon.quaternion.clone();
const walk = walkDragon(dragon,actor);
const stations = rigStations(scene);
wardrobe(dragon,actor)([0,4,8,12,16,20]);
const names = ['receiving','sorting','storage','photo','packing','dispatch','returns','gate'];
function frame(t) {
  actor.update(t);
  walk.update(t);
  stations.update(t);
}

class TestRenderer {
  domElement = Object.assign(new EventTarget(), {width:300, height:150});
  allocations = 0;
  shadowMap = {};
  setDrawingBufferSize(width,height,ratio) {
    this.allocations++;
    this.domElement.width = width * ratio;
    this.domElement.height = height * ratio;
  }
}

test('Small scenes use Retina density, large scenes stay within budget and identical sizes reuse the buffer', () => {
  const renderer = new TestRenderer();
  const pixels = () => [renderer.domElement.width, renderer.domElement.height];
  assert.equal(sizeScene(renderer,0,180,3),false);
  assert.equal(renderer.allocations,0);
  assert.ok(sizeScene(renderer,306.5,180,3));
  assert.deepEqual(pixels(),[920,540]);
  assert.ok(sizeScene(renderer,306.5,180,4));
  assert.equal(renderer.allocations,1);
  assert.ok(sizeScene(renderer,1000,500,3));
  assert.deepEqual(pixels(),[2000,1000]);
  assert.ok(sizeScene(renderer,2200,1100,3));
  assert.deepEqual(pixels(),[2200,1100]);
});

// Exercise the real stage bootstrap and dragon GLB. No observer callback is
// delivered, as can happen when the WKWebView is still being laid out.
async function portraitStage(width,height,id='dragon') {
  const source = file => readFile(new URL('../../prototypes/korobysh/'+file,import.meta.url));
  const html = (await source('stage.html')).toString();
  const script = html.match(/<script type="module">([\s\S]*?)<\/script>/)[1];
  const rect = {width,height};
  const frames = [], events = [];
  const window = Object.assign(new EventTarget(),{
    korobyshModel:id,
    korobyshBytes:{[id]:(await source(id+'.glb')).toString('base64')},
    Korobysh:{postMessage: message => events.push(message)},
    devicePixelRatio:3,
  });
  let world,view,renderer,token=0;
  class WebGLRenderer extends TestRenderer {
    render(scene,camera) {
      world=scene;
      view=camera;
      renderer=this;
      camera.updateMatrixWorld();
      const {width,height} = this.domElement;
      const projection = camera.projectionMatrix.elements;
      events.push({width,height,aspect:projection[5]/projection[0]});
    }
  }
  class SilentObserver { observe() {} }
  await runInNewContext(script.replace(/^import .*?;$/gm,''), {
    ...motion, GLTFLoader, T:{...T, WebGLRenderer}, window, atob, Uint8Array,
    daylight() {}, // No canvas environment map needed for projection.
    sizeScene: (renderer,w,h,dpr = window.devicePixelRatio) => sizeScene(renderer,w,h,dpr),
    document: Object.assign(new EventTarget(),{
      body:{append(canvas) { canvas.getBoundingClientRect = () => rect; }},
    }),
    innerWidth:390, innerHeight:844,
    matchMedia: () => new EventTarget(),
    ResizeObserver:SilentObserver, IntersectionObserver:SilentObserver,
    requestAnimationFrame(callback) {
      const id=++token;
      frames.push(Object.assign(time=>callback(time),{id}));
      return id;
    },
    cancelAnimationFrame(id) {
      const i=frames.findIndex(frame=>frame.id===id);
      if(i>=0) frames.splice(i,1);
    },
  }, {filename:'stage.html'});
  return {window,rect,events,frames,world,view,renderer};
}

test('Portrait renders at the measured size before stage-ready and reframes after rotation', async () => {
  const {window,rect,events} = await portraitStage(120,240);
  assert.deepEqual(events,[{width:360,height:720,aspect:.5},'stage-ready']);
  Object.assign(rect,{width:320,height:160});
  window.dispatchEvent(new Event('resize'));
  assert.deepEqual(events.at(-1),{width:960,height:480,aspect:2});
  assert.equal(events.filter(event => event==='stage-ready').length,1);
});

test('Lesson viewport follows the available space without distorting the warehouse', async () => {
  const {window,rect,events,view} = await portraitStage(440,380,'warehouse');
  for (const [width,height] of [[440,380],[440,227],[320,88],[390,286]]) {
    Object.assign(rect,{width,height});
    window.dispatchEvent(new Event('resize'));
    const aspect = (view.right - view.left) / (view.top - view.bottom);
    assert.ok(Math.abs(aspect - width / height) < .0001);
    assert.ok(view.top >= 6.2);
  }
  assert.equal(events.filter(event => event==='stage-ready').length,1);
});

test('Pinch crops the projection in screen units, keeps original hits and batches still frames', async()=>{
  const {window,view,renderer,events,frames,rect}=await portraitStage(390,286,'warehouse');
  frames.shift()(0); // Deferred startup resize.
  const send=window.receiveState;
  const state={lesson:'',warehouseLevel:5,motionDisabled:true,paused:true};
  send(state);
  const hits=()=>events.filter(value=>typeof value==='string' && value.startsWith('hit:'));
  const draws=()=>events.filter(value=>typeof value==='object').length;
  const before=draws(), initial=hits()[0], base=view.clone();
  assert.ok(initial);
  const check=(scale,tx,ty)=>{
    for(const [x,y] of [[0,0],[.293,.847],[.5,.5],[1,1]]){
      const point=new Vector3(2*x-1,1-2*y,0).unproject(base).project(view);
      assert.ok(Math.abs((1+point.x)/2-(x*scale+tx))<1e-8);
      assert.ok(Math.abs((1-point.y)/2-(y*scale+ty))<1e-8);
    }
  };
  for(let i=0;i<100;i++) send({viewport:[2,-i/100,-.3]});
  send({viewport:[2.4,-1.1,-.45]});
  assert.equal(draws(),before);
  assert.equal(frames.length,1);
  frames.shift()(16);
  assert.equal(draws(),before+1);
  assert.equal(frames.length,0);
  check(2.4,-1.1,-.45);
  send({...state,design:4});
  check(2.4,-1.1,-.45);
  assert.deepEqual(hits(),[initial]);
  assert.equal(renderer.allocations,1);
  for(const viewport of [null,[],[2,-.1],[2,0,Infinity],[2,NaN,0],[2,'0',0]]) send({viewport});
  assert.equal(frames.length,0);
  send({viewport:[4,-6,.3]});
  frames.shift()(32);
  check(3,-2,0);
  const canvas=renderer.domElement;
  canvas.dispatchEvent(new Event('webglcontextlost'));
  send({viewport:[2,-.5,-.7]});
  assert.equal(frames.length,0);
  canvas.dispatchEvent(new Event('webglcontextrestored'));
  check(2,-.5,-.7);
  assert.deepEqual(hits(),[initial,initial]);
  Object.assign(rect,{width:440,height:220});
  window.dispatchEvent(new Event('resize'));
  base.copy(view).clearViewOffset();
  check(2,-.5,-.7);
  send({viewport:[1,0,0]});
  frames.shift()(48);
  check(1,0,0);
  assert.equal(renderer.allocations,2);
});

test('Lessons cancel pending and applied pan. Portrait, guest dock and guest hall ignore it',async()=>{
  for(const model of ['visit','dragon','warehouse']){
    const {window,frames,view,events}=await portraitStage(410,300,model);
    frames.shift()(0);
    const send=window.receiveState, gesture={viewport:[2,-.25,-.4]};
    send({motionDisabled:true});
    const before=events.length;
    send(gesture);
    assert.equal(events.length,before);
    assert.equal(frames.length,0);
    assert.ok(!view.view?.enabled);
    if(model!=='warehouse') continue;
    const state={lesson:'',motionDisabled:true};
    send(state);
    send(gesture);
    frames.shift()(16);
    assert.ok(view.view.enabled);
    send({viewport:[3,-1,-1]});
    send({...state,lesson:'storage'});
    assert.equal(frames.length,0);
    assert.ok(!view.view.enabled);
    assert.ok(view.zoom>1);
    const lessonProjection=view.projectionMatrix.clone();
    send(gesture);
    assert.equal(frames.length,0);
    assert.ok(view.projectionMatrix.equals(lessonProjection));
    send(state);
    assert.ok(!view.view.enabled);
    assert.equal(view.zoom,1);
  }
});

test('A moving dragon keeps its original clock and hit rectangle during continuous pan',async()=>{
  const running=await portraitStage(390,286,'warehouse');
  const reference=await portraitStage(390,286,'warehouse');
  const start={lesson:'',action:1,zone:'photo'};
  const hero=stage=>stage.world.getObjectByName('Dragon').position;
  const hits=stage=>stage.events.filter(e=>typeof e==='string' && e.startsWith('hit:'));
  for(const stage of [running,reference]){
    stage.frames.shift()(0);
    stage.window.receiveState(start);
  }
  const origin=hero(running).clone();
  for(let i=0;i<=70;i++){
    running.window.receiveState({viewport:[2,-i/70,-.3]});
    for(const stage of [running,reference]){
      assert.equal(stage.frames.length,1);
      stage.frames.shift()(i*16);
    }
    assert.ok(hero(running).equals(hero(reference)));
  }
  assert.ok(hero(running).distanceTo(origin)>.1);
  assert.ok(hits(running).length>3);
  assert.deepEqual(hits(running),hits(reference));
  assert.equal(running.renderer.allocations,1);
});

test('An initially empty portrait waits for layout and retries on the first frame without ResizeObserver delivery', async () => {
  const {rect,events,frames} = await portraitStage(0,0);
  assert.deepEqual(events,[]);
  Object.assign(rect,{width:126,height:126});
  frames.shift()(16);
  assert.deepEqual(events,[{width:378,height:378,aspect:1},'stage-ready']);
});

test('Only run the scanner after the dragon reaches the conveyor', () => {
  const belt = scene.getObjectByName('Conveyor');
  const origin = belt.position.clone();
  const delay = walk.go('sorting',0);
  stations.play('sorting', delay);
  frame(delay/2);
  assert.ok(belt.position.equals(origin));
  frame(delay+1);
  assert.ok(belt.position.distanceTo(origin)>1);
  frame(10);
  assert.ok(belt.position.equals(origin));
});

test('Each zone has its own stop and returns the dragon to its original pose', () => {
  const stops = new Set();
  for (const zone of names) {
    const delay = walk.go(zone,0);
    assert.ok(delay>0 && delay<3, zone);
    stations.play(zone,delay);
    const previous = home.clone();
    for (let i=0; i<=300; i++) {
      frame(i/30);
      assert.ok(dragon.position.distanceTo(previous)<.12,zone);
      // A 1.14m walking envelope, including the cart, extra shelving,
      // lease and extended roller table, even when none are installed.
      for (const [x1,x2,z1,z2] of [
        [-2.6,-1,-1.84,1.58], [-2.83,-.57,2.95,3.95], [-5.98,-3.92,-4.53,.28],
        [-4.48,-3.6,.87,2.11], [-.21,1.25,-2.44,-1.64], [-2.7,2.77,-4.36,-3.1],
        [1.73,3.05,-.26,.45], [3.7,6.66,.07,1.07], [3.84,6.34,1.12,1.92],
        [-.39,1.03,3,4.32], [1.24,2.52,2.98,4], [3.34,6.36,3.06,4.06],
        [4.77,5.52,-2.78,-2.02], [3.78,4.02,-3.42,-2.66],
      ]) {
        const {x,z}=dragon.position;
        assert.ok(Math.hypot(Math.max(x1-x,0,x-x2),Math.max(z1-z,0,z-z2))>.57,
          zone+' at '+x+', '+z);
      }
      previous.copy(dragon.position);
      if (i===Math.ceil((delay+.8)*30)) {
        assert.ok(previous.distanceTo(home)>.5,zone);
        if (zone==='photo') {
          assert.ok(dragon.position.distanceTo(new Vector3(5.13,0,-2.4))<1.36);
          assert.ok(scene.getObjectByName('Turntable').rotation.y>.5);
          assert.ok(scene.getObjectByName('CameraHead').rotation.x<0);
        }
        stops.add(previous.toArray().join(','));
      }
    }
    assert.ok(home.equals(dragon.position),zone);
    assert.ok(orientation.angleTo(dragon.quaternion)<1e-6,zone);
  }
  assert.equal(stops.size,names.length);
});

test('448 retargets during departure, work and return, including a second tap at the same station', () => {
  for (const first of names) for (const second of names) {
    for (const at of [.1,.5,.9,1.6,3.3,4.2,5.3]) {
      walk.go(first,0);
      for (let i=0; i<=Math.round(30*at); i++) frame(i/30);
      const before = dragon.position.clone();
      const delay = walk.go(second,at);
      frame(at);
      assert.ok(before.distanceTo(dragon.position)<1e-6,first+' to '+second);
      frame(at+delay+.5);
      assert.ok(home.distanceTo(dragon.position)>.5,second);
      frame(at+delay+9);
      assert.ok(home.equals(dragon.position),second);
    }
  }
});

async function garage() {
  const {scene:model} = await new GLTFLoader().parseAsync(
    data.buffer.slice(data.byteOffset,data.byteOffset+data.length), '');
  const van = model.getObjectByName('Van');
  const parked = van.position.clone();
  return {van,parked,control:rigStations(model)};
}

test('A paid trip goes backwards through the gate once and the next van parks after a pause', async () => {
  const {van,parked,control} = await garage();
  const hull = new Box3().setFromObject(van,true);
  const clip = van.children[0].material.clippingPlanes[0];
  assert.equal(clip.distanceToPoint(new Vector3(parked.x,0,-5.1)),0);
  assert.ok(clip.distanceToPoint(parked)>0);
  assert.ok(van.children.every(mesh=>mesh.material.clipShadows));
  // Actual aperture between the luminous uprights and the metal shutter.
  assert.ok(hull.min.x > -6.505 && hull.max.x < -3.435);
  assert.ok(hull.max.y < 3.007);
  assert.ok(control.depart(10,1));
  let previous=parked.z, absent=0;
  for (let i=0; i<=300; i++) {
    const now=10+i/60;
    if (i===40) control.play('gate',now);
    if (i===72) assert.equal(control.depart(now,1),false);
    control.update(now);
    const {x,y,z}=van.position;
    assert.equal(x,parked.x);
    assert.equal(y,parked.y);
    assert.ok(Math.abs(z-previous)<.07);
    assert.ok(i<=114 ? z<=previous : z>=previous);
    if (!van.visible) {
      absent++;
      assert.ok(hull.max.z+z-parked.z < -5.1);
    }
    previous=z;
  }
  assert.ok(absent>=53 && absent<=55);
  assert.ok(van.position.equals(parked));
  assert.ok(van.visible);
  assert.equal(control.depart(16,1),false);
  assert.ok(control.depart(16,2));
  control.update(17);
  assert.ok(van.position.z<parked.z-1);
});

test('Silent restore, old events and disabling motion mid-trip never replay a departure', async () => {
  const {van,parked,control} = await garage();
  assert.equal(control.depart(0,18,true),false);
  for (const old of [0,17,18,NaN]) assert.equal(control.depart(1,old),false);
  control.update(2);
  assert.ok(van.position.equals(parked));
  control.depart(2,19);
  control.update(4);
  assert.equal(van.visible,false);
  control.update(4,true);
  assert.ok(van.position.equals(parked));
  assert.ok(van.visible);
  assert.equal(control.depart(5,19),false);
  control.update(5);
  assert.ok(van.position.equals(parked));
});

test('Payment takes over a gate animation without jumping or interrupting the scanner', async () => {
  const {van,parked,control} = await garage();
  control.play('gate',0);
  control.update(1);
  const atGate=van.position.z;
  assert.ok(atGate>parked.z);
  control.depart(1,1);
  control.update(1);
  assert.equal(van.position.z,atGate);
  const belt=van.parent.getObjectByName('Conveyor');
  const home=belt.position.z;
  control.play('sorting',1);
  control.update(2.2);
  assert.ok(van.position.z<parked.z);
  assert.ok(belt.position.z<home-1);
  control.update(7);
  assert.ok(van.position.equals(parked));
  assert.equal(belt.position.z,home);
  control.play('gate',7);
  control.update(8);
  assert.ok(van.position.z>parked.z);
});

async function game(portrait=false) {
  const bytes=portrait ? await readFile(new URL('../../prototypes/korobysh/dragon.glb',import.meta.url)) : data;
  const {scene:model}=await new GLTFLoader().parseAsync(
    bytes.buffer.slice(bytes.byteOffset,bytes.byteOffset+bytes.length),'');
  const root=model.getObjectByName('Dragon');
  const rig=rigDragon(root);
  const walk=portrait ? null : walkDragon(root,rig);
  const gear=portrait ? [] : equipment();
  const stations=portrait ? null : rigStations(model);
  const activity=animateDragon(root,rig,walk,stations,gear,()=>0);
  const initial=root.position.clone();
  return {root,rig,activity,walk,gear,initial,model};
}

test('Automatic errands yield to taps and greetings without teleportation',async()=>{
  const {root,activity,initial,model,walk}=await game();
  activity.receive({},0);
  activity.update(3);
  assert.ok(initial.equals(root.position));
  for (let i=91;i<123;i++) activity.update(i/30);
  assert.ok(walk.busy);
  const before=root.position.clone();
  activity.visit('photo',4.1);
  activity.update(4.1);
  assert.ok(before.equals(root.position));
  activity.update(5.2);
  const onWay=root.position.clone();
  activity.greet(5.2,.15);
  activity.update(5.2);
  assert.ok(onWay.equals(root.position));
  activity.update(6.1);
  assert.ok(onWay.equals(root.position));
  activity.update(10.5);
  assert.ok(initial.equals(root.position));
  assert.equal(model.getObjectByName('Conveyor').position.z,0);
  assert.equal(model.getObjectByName('Turntable').rotation.y%(2*Math.PI),0);
  activity.update(16);
  activity.update(16.7);
  assert.ok(initial.equals(root.position),'pause for a playful idle pose');
  activity.update(23);
  assert.ok(walk.busy,'a new errand after a break');
});

test('All 14 shots keep the dragon on screen, survive rapid retargets and return to the warehouse',async()=>{
  const {root,activity,initial,model,gear}=await game();
  const camera=new T.OrthographicCamera(-9.285,9.285,6.809,-6.809,.01,65);
  camera.position.set(8,15,18);
  camera.lookAt(0,1.42,0);
  const base=camera.position.clone();
  const focus=motion.lessonCamera(camera,model,root,activity,gear[1]);
  let t=0;
  const tick=()=>{activity.update(t);focus(t,false);camera.updateMatrixWorld();};
  for (const lesson of ['desk','tracking','terminal','receiving','noCode','photo',
    'sorting','cart','storage','assembly','packing','dispatch','road','home']) {
    const state={lesson,profession:'keeper'};
    const from=root.position.clone(), start=camera.position.clone(),zoom=camera.zoom;
    activity.receive(state,t);
    tick();
    assert.ok(root.position.distanceTo(from)<.001,lesson);
    assert.ok(camera.position.equals(start),lesson);
    assert.equal(camera.zoom,zoom);
    const arrival=activity.arrival;
    for(let frame=1; frame<=210;frame++) {
      const before=root.position.clone();
      t+=1/30;
      if (frame===8) activity.receive({...state,dirty:true},t);
      tick();
      assert.equal(activity.arrival,arrival);
      assert.ok(root.position.distanceTo(before)<.12,lesson);
      const projected=root.position.clone().add(new Vector3(0,1.15,0)).project(camera);
      assert.ok(Math.abs(projected.x)<1 && Math.abs(projected.y)<1,lesson+' '+projected.toArray());
    }
    assert.ok(camera.zoom>1.8,lesson);
    const final=root.position.clone();
    activity.visit('returns',t);
    activity.greet(t,.2);
    t+=10;
    tick();
    assert.ok(root.position.equals(final),lesson);
  }
  for (const lesson of ['photo','road','sorting','dispatch','']) {
    const prev=camera.position.clone();
    activity.receive({lesson},t);
    tick();
    assert.ok(camera.position.equals(prev));
    t+=.14;
    tick();
  }
  t+=4;
  tick();
  assert.equal(camera.zoom,1);
  assert.ok(camera.position.equals(base));
  assert.ok(root.position.equals(initial));
  assert.equal(model.getObjectByName('Training').visible,false);
});

test('A motion-disabled lesson swaps only the active fittings and restores purchased gear',async()=>{
  const {window,world,view}=await portraitStage(410,300,'warehouse');
  const find=name=>world.getObjectByName(name);
  const dragon=find('Dragon'), home=dragon.position.clone();
  const cart=find('Parcel cart'), parked=cart.position.clone();
  const receive=lesson=>window.receiveState({lesson,gear:[1],motionDisabled:true});
  assert.equal(find('Training'),undefined);
  for(const [lesson,name] of [
    ['terminal','Courier terminal'],['noCode','NO CODE'],['photo','Training sneaker'],
    ['sorting','Sorting bins'],['cart','Training cart'],['storage','Storage cells'],
    ['packing','Protective crate'],
  ]) {
    receive(lesson);
    assert.ok(find(name).visible);
    assert.equal(find('Photo sample').visible,lesson!=='photo');
    assert.ok(cart.visible && cart.position.equals(parked));
    assert.ok(!dragon.position.equals(home));
    assert.ok(view.zoom>1);
  }
  receive('invalid');
  assert.equal(view.zoom,1);
  assert.ok(dragon.position.equals(home));
  assert.equal(find('Training').visible,false);
  assert.equal(find('Protective crate').visible,false);
  assert.ok(find('Photo sample').visible);
});

test('Seven professional outfits restore the saved look and never change a guest scene',async()=>{
  const wear=Object.freeze([0,7,11,14,19,22]);
  for(const id of ['dragon','warehouse','visit']) {
    const {window,world,view}=await portraitStage(410,300,id);
    const root=world.getObjectByName('Dragon');
    const send=profession=>window.receiveState({profession,wear,motionDisabled:true});
    function viewOfDragon(){
      const parts=[];
      root.traverseVisible(mesh=>{
        if(mesh.isMesh) parts.push([mesh.uuid,mesh.material.color.getHex()]);
      });
      return parts;
    }
    send('');
    const original=viewOfDragon();
    for(const role of ['buyer','keeper','photographer','packer','driver','china','gold']) {
      send(role);
      const hat=root.getObjectByName('Costume '+role);
      if(id==='visit') {
        assert.equal(hat,undefined);
        assert.deepEqual(viewOfDragon(),original);
      } else {
        assert.ok(hat.visible,role);
        assert.notDeepEqual(viewOfDragon(),original);
      }
    }
    send('');
    assert.deepEqual(viewOfDragon(),original);
    window.receiveState({lesson:'photo',motionDisabled:true});
    if(id!=='warehouse') {
      assert.equal(world.getObjectByName('Training'),undefined);
      assert.equal(view.zoom,1);
    }
  }
});

test('First appearance, paused delivery and replay suppression on portrait and warehouse',async()=>{
  for (const portrait of [true,false]) {
    const {activity,rig,root,initial}=await game(portrait);
    const {jaw}=rig.joints;
    const first={reaction:{kind:'meal',slot:2,id:1}};
    activity.receive(first,0);
    activity.update(1.01);
    assert.ok(jaw.rotation.x>.25);
    activity.receive({...first,paused:true},1.01);
    activity.receive(first,1.01);
    activity.update(2.67);
    assert.equal(jaw.rotation.x,0);
    activity.receive(first,2.67);
    activity.update(3.68);
    assert.equal(jaw.rotation.x,0);
    const second={reaction:{...first.reaction,id:2}};
    activity.receive({...second,paused:true},3.68);
    activity.receive(second,4.23);
    activity.update(5.24);
    assert.ok(jaw.rotation.x>.25);
    activity.receive(second,5.24,true);
    activity.update(5.24,true);
    activity.receive(second,5.24);
    activity.update(6.25);
    assert.equal(jaw.rotation.x,0);
    assert.ok(initial.equals(root.position));
  }
});

test('Reactions have distinct body language, then release their temporary props', async()=>{
  const {activity,root,rig,initial,gear}=await game();
  const poses=new Set();
  const {head,chest,right,tail,jaw}=rig.joints;
  const kinds=['food','meal','wash','play','clean','wear','design','upgrades'];
  for (const [i,kind] of kinds.entries()) {
    const t=i*3;
    activity.receive({reaction:{kind,slot:4,id:i+1}},t);
    const signature=[];
    for (const dt of [.65,1.34]) {
      activity.update(t+dt);
      signature.push(chest.scale.z,...[head,chest,right,tail,jaw].flatMap(j=>j.quaternion.toArray()));
      assert.ok(signature.every(Number.isFinite));
    }
    poses.add(signature.join(','));
    activity.update(t+2.67);
    assert.ok(root.position.equals(initial));
    assert.equal(root.children.at(-1).visible,false);
  }
  assert.equal(poses.size,kinds.length);
  assert.equal(gear[4].scale.x,1);
});

test('Active equipment and clothing affect the station action and reset on interruption',async()=>{
  const {activity,gear,rig,walk}=await game();
  const scanner=gear[0].getObjectByName('Actuator');
  activity.receive({scanner:true,wear:[8]},0);
  activity.visit('sorting',0);
  const t=walk.done-.64-2.55+.4;
  for(let i=0;i<20;i++) activity.update(t*i/20);
  activity.update(t);
  const tilt=rig.joints.head.rotation.z;
  assert.ok(scanner.rotation.x>.03);
  activity.visit('packing',t);
  assert.equal(scanner.rotation.x,0);
  const {activity:plain,rig:other}=await game();
  plain.receive({},0);
  plain.visit('sorting',0);
  for(let i=0;i<20;i++) plain.update(t*i/20);
  plain.update(t);
  assert.ok(Math.abs(tilt-other.joints.head.rotation.z)>.08);
});

test('All twelve fruits appear in the portrait, one at a time',async()=>{
  const {activity,root}=await game(true);
  const seen=new Set();
  for (let slot=0;slot<12;slot++) {
    const reaction={id:slot+1,kind:'food',slot};
    activity.receive({reaction},slot);
    activity.update(slot+.55);
    const food=root.children.at(-1).children[1];
    assert.ok(food.visible);
    const shown=food.children.filter(item=>item.visible);
    assert.equal(shown.length,1);
    seen.add(shown[0]);
  }
  assert.equal(seen.size,12);
});

test('Only a known gate state installs the shutter. Reversal is continuous and restoration silent',async()=>{
  const {control,van,parked}=await garage();
  const model=van.parent;
  control.gate(undefined,0);
  assert.equal(model.getObjectByName('DockDoor'),undefined);
  control.gate(false,0);
  control.update(0);
  const frame=model.getObjectByName('DockDoor'), leaf=frame.getObjectByName('Shutter');
  assert.ok(frame.visible && leaf.visible);
  assert.equal(leaf.position.y,0);
  assert.ok(van.position.z>parked.z+1);
  control.gate(true,1);
  control.update(1.6);
  const middle=leaf.position.y;
  assert.ok(middle>1 && middle<2);
  control.gate(false,1.6);
  control.update(1.6);
  assert.equal(leaf.position.y,middle);
  control.gate(false,1.9);
  control.update(2.65);
  assert.equal(leaf.position.y,0);
  control.gate(true,3);
  control.update(3.05,true);
  assert.ok(!leaf.visible && parked.equals(van.position));
  control.gate(null,4);
  control.update(4);
  assert.ok(!frame.visible && parked.equals(van.position));
  control.gate(false,5);
  control.update(5);
  assert.ok(leaf.visible && frame.visible);
  assert.equal(leaf.position.y,0);
});

test('A trip waits for clear headroom, closes behind the van and honours the latest gate choice',async()=>{
  const {control,van}=await garage();
  control.gate(false,0);
  control.update(0);
  const parked=van.position.clone();
  const leaf=van.parent.getObjectByName('Shutter');
  assert.ok(control.depart(0,5));
  for (let i=0;i<=480;i++) {
    control.update(i/60);
    if(i<81) assert.ok(van.position.equals(parked));
    if (van.position.z < -2.9) assert.equal(leaf.visible,false);
  }
  assert.ok(van.position.equals(parked));
  assert.equal(leaf.position.y,0);
  control.depart(10,6);
  control.update(11.2);
  control.gate(true,11.2);
  control.update(18);
  assert.ok(!leaf.visible);
});

test('The prop in each close-up matches the order and the photo decision',async()=>{
  const {window,world}=await portraitStage(410,300,'warehouse');
  const show=(lesson,workshop)=>window.receiveState({
    lesson,workshop,lease:true,gear:[0,1,2,3,4,5,6,7,8,9],motionDisabled:true
  });
  const count=name=>{
    let seen=0;
    world.traverseVisible(node=>{if(node.name===name) seen++;});
    return seen;
  };
  show('desk');
  assert.equal(count('Black trainer'),2);
  assert.equal(count('White trainer'),0);
  assert.equal(count('Intake workstation'),0);
  show('tracking');
  assert.equal(count('Laser line'),1);
  assert.equal(count('Black trainer'),0);
  show('receiving');
  assert.equal(count('Intake workstation'),1);
  assert.equal(count('Thermal label'),0);
  show('photo',{white:true,model:'07',size:39});
  assert.equal(count('White trainer'),1);
  assert.equal(count('Packing light'),0);
  const label=world.getObjectByName('Model and size');
  const scale=label.scale.x;
  show('photo',{white:false,model:'08',size:42,photoFrame:1});
  assert.equal(count('Black trainer'),1);
  assert.equal(count('White trainer'),0);
  assert.deepEqual(world.getObjectByName('Order ticket').userData.labels,['08','42']);
  assert.ok(label.scale.x>scale);
  for (const id of ['assembly','storage']){
    show(id,{cell:1,cells:['107','701','017','170','071','710']});
    assert.equal(count('Rental rack'),0);
    assert.equal(count('Pick light'),1);
  }
  show('home',{opened:false,white:true,extra:'tea'});
  assert.equal(count('White trainer'),0);
  assert.equal(count('Companion tea'),0);
  assert.equal(count('Delivery seal'),1);
  assert.equal(world.getObjectByName('Order lid').rotation.x,0);
  show('home',{opened:true,white:true,extra:'tea'});
  assert.equal(count('Companion tea'),1);
  assert.equal(count('Companion backpack'),0);
  assert.equal(count('Delivery seal'),0);
  assert.equal(count('White trainer'),2);
  assert.equal(count('Black trainer'),0);
  assert.equal(count('Return case'),0);
  assert.equal(count('ReturnLid'),0);
  assert.ok(world.getObjectByName('Order lid').rotation.x < -Math.PI/2);
  show('home',{opened:true,white:false,extra:'backpack'});
  assert.equal(count('Companion tea'),0);
  assert.equal(count('Companion backpack'),1);
  assert.equal(count('Black trainer'),2);
  assert.equal(count('White trainer'),0);
  show('');
  for(const name of ['Packing light','Intake workstation','Rental rack','Return case','ReturnLid']){
    assert.equal(count(name),1,name);
  }
  assert.equal(count('Black trainer'),0);
  assert.equal(count('White trainer'),0);
  assert.equal(count('Laser line'),0);
  assert.equal(count('Companion backpack'),0);
});

test('No automatic unboxing or flash, and reducing motion settles the lid',async()=>{
  const {root,activity,model,gear}=await game();
  const camera=new T.OrthographicCamera(-9.285,9.285,6.809,-6.809,.01,65);
  camera.position.set(8,15,18);
  const focus=motion.lessonCamera(camera,model,root,activity,gear[1]);
  const tick=(t,reduced=false)=>{activity.update(t,reduced);focus(t,reduced);};
  activity.receive({lesson:'photo',workshop:{}},0);
  const lamp=model.children.find(n=>n.isPointLight && n.position.x===5.12);
  for(let t=0;t<=10;t+=.1){
    tick(t);
    assert.equal(lamp.intensity,0);
  }
  const capture={lesson:'photo',workshop:{photoFrame:0}};
  activity.receive(capture,10);
  tick(10.05);
  assert.ok(lamp.intensity>15);
  activity.receive({...capture,dirty:true},12);
  tick(12.05);
  assert.equal(lamp.intensity,0);
  activity.receive({lesson:'home',workshop:{opened:false}},13);
  tick(13);
  tick(40);
  const lid=model.getObjectByName('Order lid');
  assert.equal(lid.rotation.x,0);
  const opened={lesson:'home',workshop:{opened:true}};
  activity.receive(opened,40);
  tick(40);
  tick(40.2);
  assert.ok(lid.rotation.x<0 && lid.rotation.x>-Math.PI/2);
  activity.receive(opened,40.21,true);
  tick(40.21,true);
  assert.ok(lid.rotation.x < -Math.PI/2);
  activity.receive(opened,40.22,false);
  tick(40.22);
  assert.ok(lid.rotation.x < -Math.PI/2);
});

test('Storage and assembly resize in place, reveal only the supplied hint and release old digits',async()=>{
  const {window,world}=await portraitStage(390,282,'warehouse');
  const find=name=>world.getObjectByName(name);
  const ids=['021','210','012','102','120','201','321','421','301','031','203','220'];
  for(const lesson of ['storage','assembly']){
    const show=workshop=>window.receiveState({lesson,workshop,motionDisabled:true});
    let previous;
    for(const count of [6,9,12,9,6]){
      const cells=ids.slice(0,count);
      let disposed=0;
      previous?.geometry.addEventListener('dispose',()=>disposed++);
      show({cells});
      assert.equal(disposed,previous ? 1 : 0);
      const current=find('Cell numbers');
      assert.deepEqual(current.userData.labels,cells);
      const light=find('Pick light');
      assert.equal(light.visible,false);
      const columns=count===6 ? 2 : 3;
      for(let i=0;i<count;i++){
        show({cells,cell:i});
        assert.equal(find('Cell numbers'),current);
        assert.equal(world.getObjectsByProperty('name','Cell numbers').length,1);
        assert.ok(light.visible);
        assert.equal(light.position.x,1.036*(i%columns));
        assert.equal(light.position.y,-(count===12 ? .58 : .87)*Math.floor(i/columns));
      }
      for(const cell of [-1,count,1.5,'0',null,undefined]) {
        show({cells,cell});
        assert.equal(light.visible,false);
      }
      previous=current;
    }
    const changed=ids.slice(0,6).reverse();
    show({cells:changed,cell:0});
    assert.notEqual(find('Cell numbers'),previous);
    assert.deepEqual(find('Cell numbers').userData.labels,changed);
    for(const cells of [ids.slice(0,7),[...ids.slice(0,8),'09'],undefined]) {
      show({cells,cell:0});
      assert.equal(find('Cell numbers'),undefined);
      assert.equal(find('Pick light').visible,false);
    }
  }
});

test('Rack and hint fit the lesson camera and stay clear of the clothed dragon',async()=>{
  const {window,world,view,rect}=await portraitStage(440,323,'warehouse');
  const cells=Array.from({length:12},(_,i)=>String(i+203));
  function visibleBounds(name) {
    const bounds=new Box3(), point=new Vector3();
    world.getObjectByName(name).traverseVisible(mesh=>{
      if(!mesh.isMesh) return;
      for(let i=0;i<mesh.geometry.attributes.position.count;i++) {
        point.fromBufferAttribute(mesh.geometry.attributes.position,i);
        bounds.expandByPoint(point.applyMatrix4(mesh.matrixWorld).project(view));
      }
    });
    return bounds;
  }
  for(const [width,height] of [[320,230],[440,380],[320,117]]) {
    Object.assign(rect,{width,height});
    window.dispatchEvent(new Event('resize'));
    for(const [lesson,profession] of [['storage','keeper'],['assembly','packer']]) {
      for(const cell of [0,11]) {
        window.receiveState({lesson,profession,workshop:{cells,cell},motionDisabled:true,
          gear:[0,1,2,3,4,5,6,7,8,9],wear:[0,4,8,12,16,20],lease:true});
        view.updateMatrixWorld(true);
        world.updateMatrixWorld(true);
        const shelf=visibleBounds('Storage cells'), hero=visibleBounds('Dragon');
        assert.ok(!shelf.isEmpty() && !hero.isEmpty());
        assert.ok(shelf.min.x>-1 && shelf.min.y>-1 && shelf.max.y<1);
        assert.ok(shelf.max.x<hero.min.x,lesson+' '+shelf.max.x+' '+hero.min.x);
      }
    }
  }
});

test('Live bins follow the same rows and columns as the current drill',async()=>{
  const {window,world}=await portraitStage(390,282,'warehouse');
  const show=(lesson,workshop)=>window.receiveState({lesson,workshop,motionDisabled:true});
  const find=name=>world.getObjectByName(name);
  for(let i=0;i<9;i++){
    show('sorting',{row:i+1});
    const pos=find('Bin confirmation').position;
    assert.equal(pos.x,.68*(i%3-1));
    assert.equal(pos.y,2.491-.63*Math.floor(i/3));
  }
  const claims=['1001','1170','1091'];
  for(let claim=0;claim<3;claim++){
    show('noCode',{claims,claim});
    assert.deepEqual(find('Claim numbers').userData.labels,claims);
    assert.ok(Math.abs(find('Claim light').position.y+.417*claim)<.001);
  }
});

test('Upgrades and trophies are cumulative, owner-only and leave the floor and camera intact', async()=>{
  const {window,world,view}=await portraitStage(440,323,'warehouse');
  const find=name=>world.getObjectByName(name);
  const steps=['High bays','Light studio','Automatic sorter','Express van','Command centre','International hub'];
  const awards=['Bronze star','Silver star','Gold star','Master cup'];
  const gear=[0,1,2,3,4,5,6,7,8,9];
  const state={motionDisabled:true,gateOpen:false,gear,lease:true};
  const send=extra=>window.receiveState({...state,...extra});
  send({});
  const cart=find('Parcel cart').position.clone(), dragon=find('Dragon').position.clone();
  const base=view.position.clone();
  assert.equal(find('High bays'),undefined);
  for(const [n,warehouseLevel] of [1,3,5,10,15,20,30].entries()){
    send({warehouseLevel});
    assert.deepEqual(steps.filter(name=>find(name)?.visible),steps.slice(0,n));
    assert.ok(cart.equals(find('Parcel cart').position) && find('Parcel cart').visible);
    assert.ok(dragon.equals(find('Dragon').position) && view.position.equals(base));
    assert.ok(find('Rental rack').visible);
  }
  const levels={warehouseLevel:30,mastered:8};
  for(const [n,mastered] of [0,1,3,5,8,13].entries()) {
    send({...levels,mastered});
    assert.deepEqual(awards.filter(name=>find(name)?.visible),awards.slice(0,n));
  }
  assert.equal(find('Express van').parent,find('Van'));
  assert.equal(find('Express van').material,find('Cab fittings').material);
  for (const name of [...steps,...awards]) {
    assert.ok(find(name).isMesh,name);
    assert.equal(world.getObjectsByProperty('name',name).length,1);
    assert.ok(find(name).geometry.attributes.position.count<6000,name);
  }
  for(const values of [{...levels,lesson:'packing'},{}]){
    send(values);
    assert.ok([...steps,...awards].every(name=>!find(name).visible));
    send(levels);
    assert.ok([...steps,...awards].every(name=>find(name).visible));
  }
  const visit=await portraitStage(440,323,'visit');
  visit.window.receiveState({...levels,motionDisabled:true});
  assert.equal(visit.world.getObjectByName('High bays'),undefined);
  assert.equal(visit.world.getObjectByName('Master cup'),undefined);
});

test('Warehouse fittings share draw calls and the cab obeys the shutter clip',async()=>{
  const {world}=await portraitStage(410,300,'warehouse');
  const hardware=world.getObjectByName('Warehouse fittings');
  assert.ok(hardware.isMesh);
  assert.ok(hardware.geometry.attributes.position.count<20000);
  assert.equal(hardware.material.vertexColors,true);
  const cab=world.getObjectByName('Cab fittings');
  assert.equal(cab.parent.name,'Van');
  assert.equal(cab.material.clippingPlanes.length,1);
  assert.equal(cab.material.clipShadows,true);
  assert.equal(hardware.material.clippingPlanes,null);
});

test('The courier checks in after the task. A still scene holds its pose',async()=>{
  const {activity,rig}=await game();
  const {jaw}=rig.joints;
  activity.receive({lesson:'desk',profession:'buyer'},0);
  const end=activity.arrival+2.7;
  for(let t=0;t<end;t+=1/30) activity.update(t);
  activity.update(end+.94);
  assert.ok(jaw.rotation.x>.015);
  activity.receive({lesson:'desk',profession:'buyer',motionDisabled:true},end+1,true);
  activity.update(end+1,true);
  assert.equal(jaw.rotation.x,0);
});

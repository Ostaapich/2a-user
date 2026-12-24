import * as T from 'three';
import {batch} from './workshop.mjs';

// The shop owns all floor equipment. Permanent upgrades only use the original
// footprints, the rear edge of the rack, the cab and the two overhead beams.
const ink=0x172e41, blue=0x296082, steel=0x92b2c1, white=0xfff8df;
const teal=0x008573, mint=0x54eac8, amber=0xffae24, red=0xf45830;
const sides=[-1,1], pi=Math.PI;

function highBays({box,disc}) {
  // Clear the rented pendant rails and their cones in front of the bins.
  for(const x of [-2.66,-.86,.94,2.74]) {
    box(blue,x,3.057,-4.27,.093,.83,.114);
    box(amber,x,3.46,-4.27,.128,.103,.142);
  }
  for(const x of [-1.76,.04,1.84]) {
    box(ink,x,2.836,-4.224,1.79,.112,.386);
    box(steel,x,3.406,-4.22,1.71,.076,.183);
    for(const s of sides) {
      const u=x+s*.404;
      box(s<0 ? teal : blue,u,3.13,-4.224,.733,.456,.317);
      box(mint,u,3.353,-4.224,.765,.064,.341);
      box(ink,u,3.202,-4.056,.393,.083,.021);
      box(white,u-.184,3.045,-4.056,.229,.107,.02);
    }
    for(const y of [.23,1.098,1.983]) {
      box(blue,x,y,-3.103,1.653,.116,.052);
      for(const s of sides) disc(mint,x+s*.711,y,-3.061,.041,.042,'z');
    }
  }
}

function studio({box,disc}) {
  // A three-sided cyclorama; the flash and turntable stay unobstructed.
  for(const s of sides) {
    const x=5.14+s*1.473;
    box(teal,x,1.451,-4.135,.11,2.862,.284);
    box(blue,x,2.791,-3.406,.172,.212,1.768);
    box(mint,x,2.676,-3.458,.102,.058,1.442);
    box(teal,x,1.21,-3.751,.102,2.242,.622);
    box(white,x,1.599,-3.429,.117,1.234,.043);
    box(amber,x,.418,-3.426,.121,.273,.064);
  }
  box(ink,5.14,2.799,-4.068,3.085,.236,.521);
  box(teal,5.14,2.824,-2.605,3.085,.324,.241);
  for(const s of sides) box(mint,5.14+s*.94,2.84,-2.471,.914,.095,.047);
  box(ink,5.14,2.88,-2.449,.714,.478,.087);
  box(white,5.14,2.89,-2.397,.465,.282,.032);
  box(white,5.074,3.063,-2.394,.194,.09,.037);
  disc(ink,5.14,2.887,-2.367,.131,.047,'z');
  disc(mint,5.14,2.887,-2.339,.073,.021,'z');
  for(const s of sides) box(teal,5.14+s*1.446,.082,-3.39,.118,.119,2.355);
}

function automaticSort({box,disc}) {
  // A second inbound gantry with a belt encoder; the purchased scanner
  // retains its slot on the rear gantry.
  for(const s of sides) {
    const x=-1.81+s*.752;
    box(blue,x,1.284,.985,.117,1.162,.308);
    box(amber,x,1.428,.986,.15,.593,.348);
    box(ink,x,1.48,1.167,.111,.393,.033);
    for(let i=0;i<3;i++) disc(i===0 ? mint : white,x,1.368+.117*i,1.195,.038,.039,'z');
    box(teal,x,.477,.418,.151,.423,1.583);
    for(let i=0;i<6;i++) box(steel,x+.08*s,.477,-.14+i*.174,.04,.211,.074,.32);
    for(const z of [.985,-.7]) {
      box(blue,x,1.934,z,.164,.128,.224);
      box(amber,x,1.998,z,.149,.044,.221);
    }
  }
  box(ink,-1.81,1.88,.985,1.673,.19,.341);
  box(teal,-1.81,1.991,.985,1.241,.109,.374);
  box(mint,-1.81,1.771,.985,1.272,.042,.163);
  for(let j=-2;j<=2;j++) {
    for(const s of sides) box(j===0 ? amber : mint,-1.81+.211*j+s*.04,1.89,1.162,.039,.113,.027,0,0,s*.8);
  }
  disc(teal,-1.81,.526,1.559,.194,1.34,'x');
}

function expressVan({box,disc}) {
  box(teal,0,2.342,-.62,1.945,.104,2.423);
  box(ink,0,2.398,-.62,1.696,.036,2.159);
  for(const s of sides) {
    box(amber,s*.934,2.412,-.62,.068,.079,2.453);
    box(teal,s*1.029,1.76,-.62,.058,.651,2.253);
    box(amber,s*1.063,1.56,-.62,.031,.084,2.182);
    for(let n=0;n<3;n++) box(white,s*1.069,1.802,-.081-n*.379,.027,.344,.19,.52);
    box(amber,s*.762,2.102,1.16,.286,.112,.218);
    box(teal,s*.686,.78,2.089,.562,.113,.086);
    disc(white,s*.861,.78,2.141,.042,.036,'z');
  }
  // Express arrows on the roof, legible even on a phone.
  for(let n=0;n<3;n++) for(const s of sides) {
    box(n===2 ? amber : white,s*.287,2.43,-1.25+n*.562,.729,.036,.206,0,s*.536);
  }
  box(blue,0,2.047,1.15,1.24,.074,.226);
}

function commandCentre({box,disc}) {
  // Arrival board inset in the southmost wall bay. Its right edge faces
  // the crossing, away from the shop's dispatch display and fan.
  box(ink,-6.602,1.89,3.216,.14,1.943,2.742);
  box(teal,-6.516,2.605,3.216,.053,.37,2.588);
  for(let n=0;n<4;n++) {
    const y=2.19-.312*n;
    box(blue,-6.509,y,3.216,.045,.249,2.533);
    for(let i=0;i<3;i++) box(i===0 ? amber : white,-6.463,y,4.308-.223*i,.037,.124,.157);
    box(white,-6.463,y,3.362,.034,.066,.481);
    box(n===2 ? amber : mint,-6.463,y,2.706,.031,.084,.465);
    disc(mint,-6.463,y,2.23,.089,.053,'x');
  }
  // Double kiosk clamped to the original intake counter.
  for(const s of sides) {
    const x=-1.712+s*.515;
    box(ink,x,1.749,3.201,.088,1.412,.091);
    box(blue,x,2.274,3.22,.992,.536,.123);
    box(ink,x,2.274,3.293,.912,.446,.026);
    for(let j=0;j<3;j++) {
      const y=2.414-j*.138;
      box(j===1 ? amber : mint,x-.288,y,3.319,.104,.081,.032);
      box(white,x+.092,y,3.319,.492-j*.08,.044,.031);
    }
    box(teal,x,2.589,3.22,1.021,.114,.196);
  }
}

function international({box,disc,oval,put}) {
  // Tower on the northern ridge, an orbiting flight path and two flags.
  box(ink,2.741,3.727,-4.764,2.553,.28,.458);
  box(mint,2.741,3.729,-4.514,2.292,.079,.052);
  const x=2.743,y=4.632,z=-4.722;
  oval(teal,x,y,z,.827,.827,.827);
  for(const i of [-1,0,1]) {
    put(new T.TorusGeometry(i ? .713 : .837,.033,5,32),mint,x,y+.43*i,z,pi/2);
    put(new T.TorusGeometry(.83,.024,5,32),white,x,y,z,0,.93*i);
  }
  put(new T.TorusGeometry(1.164,.041,5,40),amber,x,y,z,1.283,0,.49);
  const px=x+.893,py=y+.591,pz=z+.395;
  oval(white,px,py,pz,.493,.085,.086,0,0,.452);
  box(white,px,py,pz,.21,.055,.944,0,0,.452);
  box(red,px-.349,py-.057,pz,.097,.269,.057,0,0,.428);
  for(const s of sides) {
    const poleX=x+s*2.165;
    disc(steel,poleX,4.144,z,.046,1.171);
    disc(amber,poleX,4.757,z,.075,.129);
    box(s>0 ? red : teal,poleX+s*.408,4.325,z,.798,.524,.071);
    box(white,poleX+s*.408,4.329,z+.043,.527,.085,.022,0,0,s*.373);
  }
  // Directional lights trace the apron; nothing projects above the path.
  for(const s of sides) for(let j=0;j<10;j++) box(0x74efd4,-4.962+s*1.494,.042,4.542-.91*j,.068,.032,.35);
}

function star(color) {
  return ({box,put})=>{
    const shape=new T.Shape();
    for(let i=0;i<10;i++) {
      const a=i*pi/5, r=i%2===0 ? .483 : .236;
      const x=Math.sin(a)*r,y=Math.cos(a)*r;
      if (!i) shape.moveTo(x,y); else shape.lineTo(x,y);
    }
    shape.closePath();
    const star=new T.ExtrudeGeometry(shape,{depth:.103,bevelThickness:.036,bevelSize:.029,bevelSegments:1});
    star.setIndex(Array.from({length:star.attributes.position.count},(_,i)=>i));
    put(star,color,0,.569,0,-.393);
    box(ink,0,.023,0,.759,.139,.304);
    box(color,0,.132,0,.466,.094,.223);
  };
}

function trophy({box,disc,put}) {
  box(ink,0,.102,0,.873,.208,.469);
  box(amber,0,.107,.242,.583,.108,.031);
  disc(amber,0,.253,0,.289,.115);
  disc(amber,0,.446,0,.094,.295);
  put(new T.CylinderGeometry(.408,.132,.523,18),amber,0,.827,0);
  disc(white,0,1.109,0,.448,.084);
  disc(0xb35911,0,1.152,0,.37,.021);
  for(const s of sides) put(new T.TorusGeometry(.18,.041,6,14),amber,s*.362,.858,0);
}

// Build each earned addition once. A player beginning at level one pays no
// geometry cost. During training only the original close-up props are shown.
export function warehouseDevelopment(model) {
  const van=model.getObjectByName('Van');
  const stages=[
    [3,'High bays',highBays],[5,'Light studio',studio],[10,'Automatic sorter',automaticSort],
    [15,'Express van',expressVan],[20,'Command centre',commandCentre],[30,'International hub',international],
  ];
  const honours=[
    [1,'Bronze star',star(0xcd743d)],[3,'Silver star',star(0xc3dded)],
    [5,'Gold star',star(amber)],[8,'Master cup',trophy],
  ];
  const built=new Map();
  function show([at,name,draw],value,visible,index) {
    let node=built.get(name);
    if(!node && visible && value>=at) {
      const vehicle=draw===expressVan;
      node=batch(vehicle?van:model,name,draw);
      if (vehicle) {
        // The same mobile clipping plane as the van and its shadow.
        node.material=van.getObjectByName('Cab fittings').material;
      }
      if(index!==undefined) {
        node.position.set(-6.92,3.566,4.571-index*1.572);
        node.rotation.y=.514;
      }
      built.set(name,node);
    }
    if(node) node.visible=visible && value>=at;
  }
  return state=>{
    const visible=!state.lesson;
    for (const part of stages) show(part,state.warehouseLevel,visible);
    honours.forEach((part,index)=>show(part,state.mastered,visible,index));
  };
}

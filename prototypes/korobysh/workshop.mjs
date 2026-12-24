import * as T from 'three';
import {mergeGeometries} from 'three/addons/utils/BufferGeometryUtils.js';

// Each rigid accessory uses one draw call. Bake the paint and local transforms
// into its vertices so several hundred fittings can share a single surface.
const ink=0x152736, blue=0x275776, steel=0x91acb9, cream=0xfff3d3, white=0xf8fffc;
const jade=0x008474, mint=0x31dfb7, gold=0xffac22, red=0xef470c, kraft=0xc88543;
const sides=[-1,1];
const paint=new T.MeshStandardMaterial({vertexColors:true,metalness:.1,roughness:.53});
const glow=new T.MeshBasicMaterial({vertexColors:true,toneMapped:false});
export function batch(parent,name,draw,surface=paint) {
  const parts=[];
  function put(g,c,x,y,z,rx=0,ry=0,rz=0) {
    g.deleteAttribute('uv');
    g.rotateX(rx).rotateY(ry).rotateZ(rz).translate(x,y,z);
    const tint=new T.Color(c);
    const colors=new T.BufferAttribute(new Uint8Array(g.attributes.position.count*3),3,true);
    for(let i=0;i<colors.count;i++) colors.setXYZ(i,tint.r,tint.g,tint.b);
    g.setAttribute('color',colors);
    parts.push(g);
  }
  function box(c,x,y,z,w,h,d,...angles) {
    put(new T.BoxGeometry(w,h,d),c,x,y,z,...angles);
  }
  function disc(c,x,y,z,r,h,axis='y') {
    put(new T.CylinderGeometry(r,r,h,16),c,x,y,z,axis==='z'?Math.PI/2:0,0,axis==='x'?Math.PI/2:0);
  }
  function oval(c,x,y,z,sx,sy,sz,...angles) {
    put(new T.SphereGeometry(1,16,10).scale(sx,sy,sz),c,x,y,z,...angles);
  }
  // The label plane faces either +Z or the ceiling.
  function label(x,y,z,size=1,top=false) {
    const rect=(c,u,v,d,w,h)=>top
      ? box(c,x+u*size,y+d,z-v*size,w*size,.005,h*size)
      : box(c,x+u*size,y+v*size,z+d,w*size,h*size,.005);
    rect(white,0,0,0,.286,.174);
    rect(red,-.088,.057,.004,.07,.028);
    rect(ink,.034,.057,.004,.129,.019);
    for(const i of [-6,-4,-3,-1,1,2,4,6]) rect(ink,i*.018,-.023,.004,i%2 ? .009 : .019,.086);
  }
  draw({box,disc,oval,label,put});
  const mesh=new T.Mesh(mergeGeometries(parts),surface);
  mesh.name=name;
  mesh.castShadow=mesh.receiveShadow=surface!==glow;
  parent.add(mesh);
  return mesh;
}

// Collect these pieces before the glTF is batched. Their pivots stay intact.
// The desk becomes a display during shopping, then a working terminal again.
export function prepareWorkshop(model,mergeStatic) {
  const workstation=new T.Group(), lightBar=new T.Group(), returns=new T.Group();
  returns.name='Return case';
  workstation.name='Intake workstation';
  lightBar.name='Packing light';
  for (const m of [...model.children]) {
    if(!m.isMesh) continue;
    const {x,y,z}=m.position;
    if(x>1.2 && x<2.55 && z>2.96 && z<4.04 && y>.1) returns.add(m);
    if(x>-2.7 && x<-.6 && y>1.01 && z>2.9) workstation.add(m);
    if(x>3.7 && x<6.65 && y>1.9 && z>0 && z<.6) lightBar.add(m);
  }
  model.add(workstation,lightBar,returns);
  mergeStatic(workstation);
  batch(returns,'Returns label',({label})=>label(1.88,.59,4.015,1.34));
  batch(workstation,'Dispatch screen',({box,disc})=>{
    box(ink,-2.1,1.63,3.402,.865,.542,.009);
    box(blue,-2.1,1.826,3.41,.858,.126,.009);
    for (const i of [0,1,2]){
      const y=1.69-i*.115;
      box(i===1?gold:mint,-2.45,y,3.417,.066,.066,.008);
      box(white,-2.267+i*.043,y,3.417,.196+i*.084,.025,.008);
    }
    box(white,-2.335,1.83,3.418,.285,.027,.01);
    for (const i of [0,1,2,3]) box([mint,white,gold,mint][i],-1.974+i*.064,1.50+i*.019,3.42,.037,.09+i*.04,.01);
    for(let i=0;i<10;i++) for(let j=0;j<3;j++) box(j===2 && i===9?red:ink,-2.334+i*.068,1.059,3.605+j*.073,.052,.012,.052);
    disc(gold,-1.021,1.25,3.34,.035,.026);
    box(jade,-1.17,1.248,3.46,.33,.016,.17);
    box(mint,-1.17,1.265,3.405,.24,.006,.017);
  });
  // Keep the roof and windshield on the moving vehicle, before the dock
  // clipping plane and shadow pass are assigned to its shared materials.
  const van=model.getObjectByName('Van');
  batch(van,'Cab fittings',({box,disc})=>{
    for (const s of sides) {
      for(let i=0;i<6;i++) box(steel,s*1.002,1.836,-1.657+i*.393,.028,.78,.047);
      box(steel,s*1.005,.716,-.62,.024,.109,2.372);
      box(gold,s*1.014,1.24,.342,.023,.291,.31);
      box(cream,s*1.013,1.24,.018,.025,.291,.067);
      box(ink,s*.725,1.992,1.13,.069,.055,1.04);
      box(red,s*.76,.711,2.05,.203,.075,.017);
      box(steel,s*.33,1.274,1.71,.465,.036,.031,0,0,-.12);
      box(blue,s*.24,1.825,1.739,.427,.054,.011);
      for(const z of [-1.23,1.23]) for(let i=0;i<5;i++) {
        const a=i*Math.PI*.4;
        disc(cream,1.064*s,.38+Math.sin(a)*.156,z+Math.cos(a)*.156,.028,.054,'x');
      }
      box(cream,s*.422,.966,1.992,.066,.032,.024);
    }
    for(const [x,w] of [[-.493,.171],[-.284,.054]]) box(0x4e8599,x,1.513,1.709,w,.475,.013,0,0,-.46);
    for(let i=-1;i<=1;i++) box(steel,0,.99+i*.06,2,.64,.025,.018);
    box(cream,0,.723,2.048,.39,.105,.02);
    for(let i=0;i<5;i++) box(ink,-.139+i*.061,.723,2.063,.033,.054,.015);
    box(blue,0,2.005,1.136,1.13,.058,.155);
    for(const x of [-.447,-.273,.273,.447]) box(gold,x,2.036,1.14,.13,.078,.142);
    for(let i=0;i<5;i++) box(0xd7d5c7,0,2.311,-1.544+i*.455,1.731,.017,.061);
  });

  // Permanent work surfaces and architectural details use the same footprints
  // as the authored tables, so paths and the shop's upgrade slots remain free.
  batch(model,'Warehouse fittings',({box,disc,oval,label})=>{
    // Cooled clerestory, exposed electrical runs and joist plates.
    for(let i=0;i<10;i++){
      const x=i-2.67;
      box(0x569aa5,x,2.665,-4.81,.895,.358,.024);
      box(0xa6d7de,x-.24,2.66,-4.79,.079,.354,.013,0,0,-.34);
    }
    for (let i=0;i<8;i++) {
      box(steel,-6.64,3.01,-4.12+i*1.22,.165,.305,.06);
      box(ink,-6.552,3.016,-4.12+i*1.22,.026,.093,.072);
    }
    for (const x of [-6.93,-3.1,.24,3.61,6.92]) {
      box(steel,x,3.45,-4.54,.286,.257,.038);
      for(const s of sides) disc(ink,x+.086*s,3.45,-4.515,.026,.024,'z');
    }
    for(const z of [-3.2,.25,3.45]) {
      box(blue,-6.803,1.88,z,.075,.97,1.44);
      for(const i of [-1,0,1]) box(i===0?cream:gold,-6.751,1.887,z+i*.288,.074,.648,.136,.5);
    }

    // Coloured location markers and a diagonal brace on the outer rack.
    for (const x of [-2.66,-.86,.94,2.74]){
      for(const y of [.41,1.28,2.15]) {
        box(steel,x,y,-3.139,.126,.132,.052);
        disc(ink,x,y,-3.105,.027,.028,'z');
      }
    }
    for(let i=0;i<3;i++) {
      const x=-1.775+i*1.792;
      box(ink,x,2.724,-3.18,1.73,.165,.09);
      box([0x28bdb3,gold,red][i],x,2.734,-3.122,1.582,.081,.026);
      box(steel,2.764,.541+i*.856,-3.77,.041,.042,1.394,i%2?-.59:.59);
      // Roller bridge with bearings and rubber feet.
      for (const s of sides) {
        disc(steel,-1.81+s*.63,.055,-1.53+i*1.4,.12,.068);
        box(ink,-1.81+s*.749,.702,-1.53+i*1.4,.108,.106,.24);
      }
    }
    for(let i=0;i<13;i++) disc(steel,-1.003,.725,-1.558+i*.23,.039,.044,'x');
    box(blue,-1.81,2.02,-.567,1.304,.149,.056);
    for(const s of sides) {
      box(red,-1.81+s*.746,1.76,-.697,.137,.31,.193);
      disc(steel,-1.81+s*.746,1.76,-.589,.045,.036,'z');
    }
    // Photo tent, corner target, flash barrels and a cable housing.
    box(0xd4e8e4,5.14,1.367,-4.39,2.755,2.182,.032);
    box(steel,5.1,.85,-3.196,1.82,.103,.084);
    for (const s of sides) {
      box(jade,5.14+s*.861,1.831,-4.364,.08,.434,.021);
      box(jade,5.14+s*.683,2.014,-4.364,.43,.075,.024);
      const x=5.14+1.26*s;
      disc(steel,x,.094,-3.03,.229,.058);
      disc(blue,x,1.269,-3.03,.088,.184);
      box(jade,x,1.943,-2.65,.188,.68,.051);
      box(ink,x,1.94,-2.615,.11,.473,.037);
      box(gold,x,2.114,-2.586,.07,.053,.024);
    }
    // Two colour-coded tape spools and an actual hollow core.
    disc(cream,4.26,1.738,.46,.108,.027);
    disc(ink,4.26,1.754,.46,.074,.012);
    disc(red,4.79,1.232,.78,.122,.118);
    disc(cream,4.79,1.296,.78,.079,.019);
    disc(ink,4.79,1.309,.78,.059,.017);
    for(let i=0;i<3;i++) box([jade,red,blue][i],6.26,1.048+.067*i,.862,.102,.05,.014);
    // Hardware, drawer fronts and parcels waiting on the lower shelf.
    for (const [x,z,w] of [[-1.7,3.45,2.25],[5.18,.57,2.95]]) {
      box(jade,x,.912,z+.495,w-.04,.098,.04);
      box(steel,x-.28,.414,z+.338,.515,.085,.025);
      box(ink,x-.28,.414,z+.358,.328,.032,.017);
      box(kraft,x+.544,.46,z,.591,.396,.602);
      box(cream,x+.544,.662,z,.089,.014,.605);
      label(x+.679,.482,z+.309,.71);
      for(const s of sides) box(gold,x+s*(w/2-.101),.196,z+.369,.127,.162,.122);
    }
    // Floor guidance.
    for(const x of [3.97,5.72,1.88,-1.72]) {
      for(const s of sides) {
        box(cream,x+s*.664,.046,4.492,.218,.02,.044);
        box(cream,x+s*.747,.047,4.389,.046,.02,.247);
      }
    }
    for(let i=0;i<3;i++){
      const z=1.358-i*.671;
      for(const s of sides) box(0xe9e6ce,-3.115+s*.149,.051,z,.094,.019,.431,0,s*.692);
    }
    // One small plant on a free plinth by the wall.
    disc(blue,6.547,.281,-4.015,.237,.381);
    disc(ink,6.547,.47,-4.015,.196,.034);
    for(let i=0;i<7;i++){
      const a=i*Math.PI*2/7;
      oval(i%2?jade:0x55b168,6.547+.151*Math.cos(a),.754,-4.015-.151*Math.sin(a),.104,.361,.069,0,a,-.516*Math.cos(a));
    }
  });
  batch(model,'Running lights',({box})=>{
    for (const s of sides) {
      box(0x76ffda,-1.81+s*.708,.833,-.12,.041,.023,3.21);
      box(0x97ffff,5.14+s*1.397,1.476,-4.382,.046,1.88,.061);
    }
    box(0xffdb85,5.14,2.361,-4.369,2.81,.066,.06);
    for(const x of [-1.8,0,1.8]) box(0xffe0a2,x,2.608,-3.17,1.676,.042,.046);
  },glow);
  for(const [i,id] of ['Shipment','ShipmentB'].entries()){
    batch(model.getObjectByName(id),'Cargo straps',({box,label})=>{
      const color=i?red:jade;
      for(const s of sides) {
        box(color,-.25+s*.216,1.092,0,.045,.026,.845);
        box(color,-.25+s*.216,.882,.418,.045,.427,.018);
        box(color,.316+s*.154,.688,0,.051,.032,.951);
        box(color,.316+s*.154,.436,.475,.051,.502,.016);
        box(steel,-.25+s*.216,.892,.434,.063,.065,.016);
      }
      label(-.1,1.093,.21,.763,true);
      box(color,0,.227,.479,1.206,.072,.019);
    });
  }
  batch(model.getObjectByName('Conveyor'),'Intake parcels',({box,label})=>{
    for(const [x,y,z,w,d,c] of [[-1.88,1.39,.75,.81,.66,red],[-1.69,1.23,-.16,.57,.48,jade]]){
      box(c,x-w*.31,y+.006,z,.063,.02,d);
      box(c,x-w*.31,y-.12,z+d/2,.063,.243,.018);
      label(x+w*.235,y+.016,z,.82,true);
    }
  });
  batch(model.getObjectByName('CameraHead'),'Camera hardware',({disc,box})=>{
    disc(blue,0,.014,-.341,.143,.065,'z');
    box(ink,-.022,.012,.152,.356,.227,.014);
    for(const s of sides) {
      box(cream,-.022+s*.114,.011,.164,.015,.116,.006);
      box(cream,.21,.046*s,.15,.046,.034,.015);
    }
    box(gold,-.022,0,.164,.122,.056,.008);
    box(red,-.176,.17,.156,.071,.027,.018);
  });
}


// A matching pair travels from the counter to an opened shoebox. Keep the
// same silhouette for the white substitution photographed at inspection.
function trainer(group,bright) {
  return batch(group,bright?'White trainer':'Black trainer',({box,oval,disc})=>{
    const upper=bright ? white : 0x152737;
    const panel=bright ? 0xb2c6d5 : 0x304560;
    oval(ink,0,.062,0,.517,.061,.217);
    for(let k=-3;k<=3;k++) box(ink,k*.122,.036,0,.089,.059,.319);
    oval(white,0,.116,0,.519,.082,.224);
    oval(upper,.062,.19,0,.445,.122,.214);
    oval(upper,-.134,.248,0,.345,.152,.204,0,0,-.281);
    oval(panel,-.313,.34,0,.181,.16,.194);
    oval(upper,-.289,.437,0,.175,.092,.187);
    oval(ink,-.294,.497,0,.111,.039,.114);
    oval(mint,-.303,.502,0,.074,.024,.066);
    box(jade,-.444,.405,0,.062,.267,.102,0,0,-.251);
    for(let i=0;i<5;i++){
      box(cream,-.116+i*.069,.416-.027*i,0,.034,.026,.207,0,0,-.251);
    }
    for(const s of sides){
      oval(panel,-.285,.269,.144*s,.173,.109,.058);
      box(red,-.295,.268,.199*s,.077,.158,.025,0,0,.188);
      box(jade,-.117,.276,.197*s,.236,.062,.026,0,0,-.555);
      box(mint,.098,.235,.204*s,.285,.052,.026,0,0,.201);
      box(gold,-.187,.123,.201*s,.251,.051,.018);
      disc(gold,-.122,.363,.158*s,.025,.033,'z');
    }
  });
}

// A board owns one mesh. Only a change of the fictional label values replaces
// its geometry. Neither the display frame rate nor the language affects them.
function digits(parent,name) {
  const strokes=['abcdef','bc','abged','abgcd','fgbc','afgcd','afgecd','abc','abcdefg','abcdfg'];
  const bars=[[0,1],[1,.5],[1,-.5],[0,-1],[-1,-.5],[-1,.5],[0,0]];
  let previous='', mesh;
  return (labels,columns,spacing,height,size)=>{
    const key=labels.join('.');
    if (key===previous) return;
    previous=key;
    if (mesh) {
      parent.remove(mesh);
      mesh.geometry.dispose();
      mesh=undefined;
    }
    if (!labels.length) return;
    mesh=batch(parent,name,({box})=>{
      for (const [i,word] of labels.entries()) {
        const x=spacing*(i%columns),y=-height*Math.floor(i/columns);
        box(ink,x,y,0,(word.length*.24+.083)*size,.41*size,.052);
        for (const [j,n] of [...word].entries()) {
          const u=x+(j-(word.length-1)/2)*.24*size;
          for (const stroke of strokes[n]) {
            const [a,b]=bars[stroke.charCodeAt(0)-97];
            box(0xafffe5,u+.072*a*size,y+.14*b*size,.035,
              (a ? .034 : .169)*size,(a ? .141 : .037)*size,.017);
          }
        }
      }
    });
    mesh.userData.labels=labels;
  };
}

function accessories(parent) {
  const backpack=batch(parent,'Companion backpack',({box,oval,disc})=>{
    for (const s of sides) oval(ink,s*.153,.312,-.081,.055,.264,.116);
    oval(ink,0,.543,-.013,.131,.119,.042);
    oval(0xe47c34,0,.287,0,.251,.315,.173);
    box(0xffaf50,0,.25,.057,.432,.349,.214);
    oval(0xffaf50,0,.418,.089,.217,.136,.104);
    box(0xe47c34,0,.173,.181,.338,.181,.067);
    box(ink,0,.255,.217,.338,.026,.018);
    box(gold,.113,.231,.234,.025,.071,.018);
    disc(cream,0,.379,.201,.049,.032,'z');
  });
  const tea=batch(parent,'Companion tea',({disc,box})=>{
    disc(0x227666,0,.218,0,.183,.419);
    disc(0x54ae8b,0,.218,0,.189,.255);
    disc(0xffbd54,0,.442,0,.194,.062);
    disc(0x227666,0,.475,0,.152,.012);
    disc(0xffbd54,0,.481,0,.082,.013);
    disc(cream,0,.216,.189,.087,.017,'z');
    for(const s of sides) box(jade,.033*s,.226,.201,.036,.086,.012,0,0,-s*.68);
  });
  return [backpack,tea];
}

export function dressLessons(model,fixtures,shoe) {
  const desk=model.getObjectByName('Intake workstation');
  const returns=model.getObjectByName('ReturnLid');
  const returnCase=model.getObjectByName('Return case');
  const lamp=model.getObjectByName('Packing light');
  const black=trainer(fixtures,false), whitePair=trainer(fixtures,true);
  fixtures.remove(black,whitePair);
  const pair=(mesh,back)=>{
    const clone=mesh.clone();
    clone.position.set(back?-.252:.21,0,back?-.186:.193);
    clone.rotation.y=back ? .13 : .06;
    clone.scale.setScalar(.932);
    return clone;
  };
  const samples=[black.clone(),whitePair.clone()];
  for(const sample of samples) {
    sample.rotation.y=.17;
    sample.scale.setScalar(1.15);
    shoe.add(sample);
  }
  const plate=new T.Group();
  plate.name='Model and size';
  fixtures.add(plate);
  const number=digits(plate,'Order ticket');
  batch(plate,'Ticket frame',({box})=>{
    box(cream,.316,0,-.038,1.274,.475,.049);
    box(gold,.316,0,0,.042,.34,.048);
  });
  const display=new T.Group();
  display.name='Counter display';
  display.position.set(-1.73,1.012,3.453);
  fixtures.add(display);
  batch(display,'Sample case',({box,label})=>{
    box(jade,0,.099,0,1.997,.194,.947);
    box(ink,0,.173,0,2,.052,.965);
    box(gold,0,.223,0,2.042,.067,.976);
    label(-.702,.104,.477,.774);
    for(const s of sides) box(white,.663+s*.122,.091,.481,.127,.133,.021,0,0,-.46);
  });
  const far=pair(black,true), near=pair(black,false);
  display.add(far,near);
  const parcel=new T.Group();
  parcel.name='Delivered order';
  parcel.position.set(.943,.041,1.832);
  fixtures.add(parcel);
  const hinge=new T.Group();
  hinge.name='Order lid';
  hinge.position.set(0,.493,-.51);
  parcel.add(hinge);
  batch(parcel,'Open box',({box,label})=>{
    box(cream,0,.108,0,1.76,.208,1.079);
    for(const s of sides) {
      box(kraft,s*.858,.253,0,.06,.493,1.071);
      box(s===1?jade:kraft,0,.253,s*.513,1.72,s===1 ? .458 : .49,.068);
      box(gold,0,.212,s*.552,1.72,.042,.014);
    }
    label(.392,.334,.554,1.022);
    for(const s of sides) {
      box(white,-.373+s*.061,.336,.553,.097,.037,.015,0,0,-s*.65);
      box(white,-.373+s*.063,.29,.553,.047,.11,.016,0,0,-s*.41);
    }
  });
  batch(hinge,'Lid panel',({box})=>{
    box(jade,0,.047,.515,1.807,.106,1.131);
    box(cream,0,-.014,.518,1.693,.021,.975);
    for(const s of sides) {
      box(gold,s*.835,-.031,.535,.033,.011,.97);
      box(jade,s*.181,-.031,.503,.063,.022,.221,0,s*.533);
      box(gold,s*.066,-.031,.423,.063,.022,.125,0,-s*.37);
    }
    box(jade,0,-.031,.642,.324,.022,.063);
  });
  const delivery=[];
  const seal=batch(parcel,'Delivery seal',({box,label})=>{
    box(gold,0,.606,0,1.8,.018,.161);
    for(const s of sides) box(cream,.668,.621,s*.052,.161,.015,.035,0,s*.615);
    label(-.537,.609,-.293,1.411,true);
  });
  const extras=accessories(fixtures);
  let unsealedAt=null;
  for(const s of [true,false]) {
    for(const m of [black,whitePair]){
      const copy=pair(m,s);
      copy.position.y=.216;
      parcel.add(copy);
      delivery.push([copy,m===black]);
    }
  }
  // A thermal label glides through the reader. The monitor, barcode and
  // registration marks are geometry and stay sharp independent of CSS scale.
  const slip=batch(fixtures,'Thermal label',({label,box})=>{
    box(cream,0,.01,0,1.191,.016,.741);
    label(.03,.023,0,3.71,true);
    for(const x of [-.496,.496]) box(red,x,.035,-.298,.136,.009,.038);
  });
  slip.position.set(-1.692,1.017,3.478);
  const laser=batch(fixtures,'Laser line',({box})=>box(mint,0,0,0,1.161,.016,.04),glow);
  // A yellow picking light points at the requested compartment only.
  const shelf=fixtures.getObjectByName('Storage cells');
  const shelfStart=shelf.position.x;
  const shelfLabels=digits(shelf,'Cell numbers');
  const pick=batch(shelf,'Pick light',({box})=>{
    for(const s of sides) {
      box(gold,s*.43,0,.065,.038,.477,.031);
      box(gold,0,s*.231,.065,.896,.038,.031);
    }
  },glow);
  pick.material=glow.clone();
  const kiosk=fixtures.getObjectByName('Courier terminal');
  batch(kiosk,'Scanner bezel',({disc,box})=>{
    box(blue,0,.655,.184,.312,.492,.02);
    for(let i=0;i<3;i++) box(ink,0,.722-i*.105,.203,.234,.038,.017);
    for(const s of sides){
      disc(steel,.354*s,1.807,.203,.022,.019,'z');
      box(gold,.311*s,.112,0,.097,.073,.478);
    }
  });
  const lost=fixtures.getObjectByName('NO CODE');
  const claims=new T.Group();
  claims.position.set(-.261,2.45,-.323);
  lost.add(claims);
  const claimLabels=digits(claims,'Claim numbers');
  batch(claims,'Claim board',({box})=>{
    box(blue,0,-.417,-.05,1.335,1.34,.072);
    for(const s of sides) box(steel,s*.382,-.684,-.076,.065,1.924,.066);
  });
  const claimLight=batch(claims,'Claim light',({box})=>box(gold,.557,0,0,.083,.308,.048),glow);
  batch(lost,'Flight case',({disc,box,label})=>{
    for(const s of sides) {
      box(steel,s*.67,.515,.438,.075,.816,.077);
      box(ink,0,.211*s+.395,.449,1.266,.047,.023);
      for(const z of [-.33,.33]) disc(ink,s*.57,.104,z,.112,.134,'z');
      label(s*.298+.106,1.414,.13,.765,true);
      box(s===1?jade:gold,s*.298-.124,1.413,0,.039,.017,.651);
    }
  });
  const slots=fixtures.getObjectByName('Sorting bins');
  batch(slots,'Bin latches',({box})=>{
    for(let i=0;i<9;i++){
      const x=(i%3-1)*.68,y=2.686-Math.floor(i/3)*.63;
      box([0x14c895,gold,red][i%3],x,y-.189,.451,.58,.095,.032);
      box(ink,x,y-.191,.474,.201,.042,.016);
      box(white,x-.217,y-.193,.475,.05,.04,.012);
    }
    for(const s of sides) box(steel,1.056*s,1.526,.185,.073,3,.063);
  });
  const scan=batch(slots,'Bin confirmation',({box})=>box(0x75ffcd,0,0,.501,.56,.046,.024),glow);
  const crate=model.getObjectByName('Protective crate');
  batch(crate,'Bolts and seal',({box,disc,label})=>{
    for(const s of sides) {
      for(const y of [.117,.573]) disc(ink,s*.459,y,.478,.027,.017,'z');
      box(jade,s*.33,.345,0,.069,.697,.75);
      box(steel,s*.33,.286,.378,.082,.082,.017);
    }
    label(-.102,.305,.371,1.3);
  });
  const cart=fixtures.getObjectByName('Training cart');
  batch(cart,'Trolley bumpers',({box,label})=>{
    for(const s of sides) {
      box(gold,s*.425,.256,0,.052,.083,1.231);
      box(ink,s*.345,.67,-.538,.068,.193,.08);
    }
    label(.012,.591,-.519,1.173);
  });

  const valid=(list,count,width)=>Array.isArray(list) && list.length===count &&
    list.every(n=>typeof n==='string' && n.length===width && /^[0-9]+$/.test(n));
  const empty={};
  let last,lastId;
  return (id,t,reduced,order=empty)=>{
    const fresh=last!==order || lastId!==id;
    lastId=id;
    last=order;
    const time=reduced?4:Math.max(t,0);
    const easing=(a,b)=>T.MathUtils.smoothstep(time,a,b);
    const cycle=reduced?0:Math.sin(time*2.58);
    if(desk) desk.visible=!['desk','tracking','terminal','noCode','cart','road'].includes(id);
    if(lamp) lamp.visible=!['photo','storage','assembly'].includes(id);
    display.visible=id==='desk';
    const bright=order.white===true;
    samples[0].visible=!bright;
    samples[1].visible=bright;
    const snapshot=order.photoFrame===1;
    if (fresh) {
      const tags=[order.model,String(order.size)];
      plate.visible=(display.visible || shoe.visible || (id==='home' && order.opened===true)) &&
        valid(tags,2,2);
      if (plate.visible) number(tags,2,.632,0,.96);
    }
    if(plate.visible && fresh) {
      if (shoe.visible) {
        plate.position.set(snapshot?4.76:4.91,snapshot?1.962:1.796,-4.239);
        plate.scale.setScalar(snapshot ? 1.04 : .63);
      } else if (display.visible) {
        plate.position.set(-1.837,1.192,3.969);
        plate.scale.setScalar(.433);
      } else {
        plate.position.set(.756,.313,2.406);
        plate.scale.setScalar(.515);
      }
    }
    returns.visible=id!=='home';
    if (returnCase) returnCase.visible=id!=='home';
    slip.visible=laser.visible=id==='tracking';
    laser.position.set(-1.69,1.069,3.48+.26*cycle);
    near.position.y=.254+.258*(1-easing(.05,.42));
    far.position.y=.254+.258*(1-easing(.17,.55));
    parcel.visible=id==='home';
    const open=parcel.visible && order.opened===true;
    seal.visible=!open;
    if(!open) unsealedAt=null;
    else if (reduced) unsealedAt=-Infinity;
    else if (unsealedAt===null) unsealedAt=t;
    const amount=open ? T.MathUtils.smoothstep(t-unsealedAt,0,.58) : 0;
    if(parcel.visible){
      hinge.rotation.x=amount ? -1.85*amount : 0;
      for(const [copy,ordered] of delivery) {
        copy.visible=amount>0 && ordered!==bright;
        copy.position.y=.219+.142*amount;
        copy.scale.y=.33+.627*amount;
      }
    }
    for(const [index,extra] of extras.entries()) {
      extra.visible=order.extra===(index?'tea':'backpack') && (amount>0 || id==='packing');
      if(!extra.visible) continue;
      if(id==='packing') {
        extra.position.set(4.213,1.023,.809);
        extra.scale.setScalar(.859);
      } else {
        extra.position.set(1.32+.83*amount,.21*(1-amount)+.036+.641*Math.sin(Math.PI*amount),2.08);
        extra.scale.setScalar(.372+.83*amount);
      }
    }
    if (fresh) {
      // Keep the right edge clear of the keeper. The extra column grows
      // left, and the fourth row fits between the same two shelf rails.
      const {cells,cell}=order;
      const count=cells?.length;
      const ready=shelf.visible && [6,9,12].includes(count) && valid(cells,count,3);
      const columns=count===6 ? 2 : 3, dx=1.036, dy=count===12 ? .58 : .87;
      shelf.position.x=shelfStart-(columns-2)*dx;
      shelfLabels(ready ? cells : [],columns,dx,dy,1.02);
      pick.visible=ready && Number.isInteger(cell) && cell>=0 && cell<count;
      if (pick.visible) pick.position.set(dx*(cell%columns),-dy*Math.floor(cell/columns),0);
    }
    if(pick.visible) pick.material.color.setScalar(reduced?1:.74+.26*cycle);
    if(lost.visible && fresh) {
      claims.visible=valid(order.claims,3,4);
      if(claims.visible) claimLabels(order.claims,1,0,.417,.94);
      claimLight.visible=Number.isInteger(order.claim) && order.claim>=0 && order.claim<3;
      if (claimLight.visible) claimLight.position.y=-.417*order.claim;
    }
    scan.visible=slots.visible && Number.isInteger(order.row) && order.row>=1 && order.row<=9;
    const slot=scan.visible ? order.row-1 : 0;
    scan.position.set(.68*(slot%3-1),2.491-.63*Math.floor(slot/3),0);
  };
}


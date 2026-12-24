"""Author the two prototype assets locally with Blender 4.5 LTS and Cycles.
Run in an isolated bpy process. Coordinates are metres, Z up, camera at SE.
"""
from math import radians, pi, sin, cos
from pathlib import Path
import sys
import bpy
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view
from dragon import dragon

out = Path(__file__).parent
scene = bpy.context.scene
for obj in list(scene.objects):
    bpy.data.objects.remove(obj, do_unlink=True)
mats = {}

def mat(hexcode, metal=0, rough=.52, glow=0):
    if hexcode in mats:
        return mats[hexcode]
    m = bpy.data.materials.new(hexcode)
    m.use_nodes = True
    b = m.node_tree.nodes.get('Principled BSDF')
    rgb = tuple((i/255)**2.2 for i in bytes.fromhex(hexcode)) + (1.,)
    b.inputs['Base Color'].default_value = rgb
    b.inputs['Metallic'].default_value = metal
    b.inputs['Roughness'].default_value = rough
    if glow:
        b.inputs['Emission Color'].default_value = rgb
        b.inputs['Emission Strength'].default_value = glow
    m.diffuse_color = rgb
    mats[hexcode] = m
    return m

rail = mat('28343b', .42, .32)
post = mat('43515a', .5, .32)
wall = mat('919996')
pale = mat('e6e1cf')
concrete = mat('858a87')
matte = mat('152129', .24)
green = mat('296e69', .18)
amber = mat('f5a338', .2)
red = mat('ab502f')
lamp = mat('ffdfa1', glow=3)
led = mat('b7f9fb', glow=2.4)
glass = mat('284051', .58, .13)
metal = mat('adbdbe', .76, .21)
wood = mat('b48259')
brown = mat('be8650')
tape = mat('eac182')
apron = mat('536568')
tire = mat('131d21')
unit = bpy.data.meshes.new('Block')
unit.from_pydata([(x,y,z) for z in [-.5,.5] for y in [-.5,.5] for x in [-.5,.5]],
                  [], [(0,2,3,1),(4,5,7,6),(0,1,5,4),(1,3,7,5),(3,2,6,7),(2,0,4,6)])

def box(x,y,z,w,d,h,m,bevel=.02,name='Panel',angle=0):
    data = unit.copy()
    for v in data.vertices:
        v.co.x *= w
        v.co.y *= d
        v.co.z *= h
    data.materials.append(m)
    obj=bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location=(x,y,z)
    obj.rotation_euler.z=angle
    if bevel:
        b=obj.modifiers.new('Edge','BEVEL')
        b.width=min(bevel,min(w,d,h)*.4)
        b.segments=3 if bevel>.05 else 2
        b.harden_normals=True
    return obj

def rod(x,y,z,r,length,m,axis='z'):
    bpy.ops.mesh.primitive_cylinder_add(vertices=20,radius=r,depth=length,location=(x,y,z))
    v=bpy.context.object
    v.rotation_euler=(pi/2 if axis=='y' else 0,pi/2 if axis=='x' else 0,0)
    v.data.materials.append(m)
    for p in v.data.polygons:
        p.use_smooth=len(p.vertices)==4
    return v

def crate(x,y,z,w=.6,d=.52,h=.48,color=brown):
    box(x,y,z+h/2,w,d,h,color,.027,'Parcel')
    box(x,y,z+h,w*.2,d+.002,.01,tape,.002)
    box(x,y-d/2,z+h*.84,w*.2,.009,h*.32,tape,0)
    box(x+w*.27,y-d/2-.006,z+h*.4,w*.26,.012,h*.34,pale,0)
    for i in range(4):
        box(x+w*(.2+.04*i),y-d/2-.014,z+h*.42,.01,.005,h*.13,rail,0)

def deck(x,y):
    for u in [-.51,0,.51]:
        box(x+u,y,.08,.13,1,.13,wood,.01)
    for i in range(6):
        box(x,y-.45+i*.18,.165,1.26,.15,.05,tape,.008)
    for i in [-1,1]:
        for j in [-1,1]:
            crate(x+i*.3,y+j*.24,.19,.56,.45,.48)
    crate(x-.25,y,.67,.62,.82,.41)

def group_since(existing, name, origin):
    children=[obj for obj in scene.objects if obj not in existing]
    parent=bpy.data.objects.new(name,None)
    scene.collection.objects.link(parent)
    parent.location=origin
    for child in children:
        child.location-=Vector(origin)
        child.parent=parent
    return parent

def shuttle(x,y):
    # Compact autonomous pallet carrier, with a light strip on its front edge.
    start=set(scene.objects)
    deck(x,y)
    for obj in scene.objects:
        if obj not in start:
            obj.location.z+=.16
    box(x,y,.105,1.22,.99,.15,matte,.05)
    box(x,y,.168,1.225,1,.065,amber,.02)
    for side in (-1,1):
        box(x,y+.498*side,.1,.65,.018,.036,led,.004)
        for wheel in (-1,1):
            rod(x+side*.574,y+wheel*.32,.076,.073,.1,tire,'x')
    group_since(start,'Cargo',(x,y,0))

def bench(x,y,w=2.2):
    box(x,y,.95,w,1,.115,wood,.04)
    box(x,y,.84,w-.03,.9,.09,rail)
    for s in [-1,1]:
        for r in [-1,1]:
            box(x+s*(w/2-.1),y+.37*r,.44,.09,.09,.84,post)
    box(x,y,.23,w-.15,.78,.06,rail)
    box(x-.28,y,.45,.83,.65,.4,green,.03)
    box(x-.28,y-.325,.5,.23,.03,.055,matte)

def gantry(x,y,w):
    for side in [-1,1]:
        box(x+side*(w/2-.09),y+.4,1.6,.065,.065,1.28,post)
    box(x,y+.27,2.25,w,.35,.09,rail)
    box(x,y+.15,2.195,w-.15,.19,.025,lamp)

def van():
    x,y=-4.95,2.63
    box(x,y,.44,1.78,3.65,.26,rail,.1)
    box(x,y+.62,1.35,1.99,2.53,1.91,pale,.1)
    box(x,y+.62,1.24,2.005,2.37,.3,green,.02)
    for s in (-1,1):
        for yy in (y-1.23,y+1.23):
            rod(x+s*.9,yy,.38,.38,.24,tire,'x')
            rod(x+s*1.03,yy,.38,.23,.045,metal,'x')
            rod(x+s*1.06,yy,.38,.1,.04,rail,'x')
        box(x+s*.985,y-1.16,1.35,.13,.45,.2,matte,.05)
    box(x,y-1.26,.9,1.92,1.39,.68,green,.12)
    box(x,y-1.19,1.53,1.85,1.02,.75,glass,.12)
    box(x,y-1.19,1.94,1.95,1.12,.15,green,.075)
    box(x,y-1.98,.74,1.94,.12,.22,rail,.05)
    box(x,y-1.975,.99,.74,.03,.24,rail)
    for s in [-1,1]:
        box(x+s*.67,y-1.98,1.03,.42,.035,.13,lamp)

def warehouse():
    # Cutaway slab, expansion joints, pedestrian and vehicle lanes.
    box(0,0,-.31,14.32,10.32,.53,rail,.12,'Plinth')
    box(0,0,-.08,14.2,10.2,.14,concrete,.045)
    for i in range(7):
        for j in range(5):
            box(-6+i*2,-4+j*2,-.017,1.988,1.988,.034,wall,.003)
    box(-4.95,.12,.008,3.43,9.76,.021,apron,.002)
    for x in [-6.59,-3.34]:
        box(x,.12,.023,.052,9.6,.013,amber,0)
    for j in range(7):
        box(-4.97,-4.42+j*.37,.026,2.95,.19,.012,pale,0)
    for s in [-1,1]:
        box(-4.95+s*.22,-.85,.024,.13,.69,.01,pale,0,angle=s*-.75)
    for x in [-2.86,3.07]:
        box(x,-1.09,.011,.046,7.4,.015,amber,0)
    for j in range(16):
        box(-2.13+j*.54,-1.99,.011,.31,.045,.016,pale,0)
    # North clerestory, exposed steel and corrugated cladding.
    box(1.9,4.96,1.68,10.16,.16,3.36,rail)
    box(-7,0,1.65,.17,10.1,3.3,post)
    for i in range(10):
        x=-2.67+i
        box(x,4.86,2.74,.93,.055,.75,glass)
        box(x,4.815,2.96,.9,.025,.21,led)
    for i in range(38):
        box(-6.897,-4.91+i*.265,1.55,.066,.045,3.1,rail,.01)
    for x in [-6.93,-3.1,.24,3.61,6.92]:
        box(x,4.77,1.76,.19,.36,3.53,post)
        box(x,4.73,.51,.22,.48,1,amber)
    box(0,4.8,3.46,14.24,.47,.25,rail)
    box(-6.97,0,3.46,.33,10.08,.25,rail)
    box(1.94,4.45,3.29,9.75,.06,.066,lamp)
    for z in [2.91,3.07]:
        rod(-6.63,-.1,z,.054,9.75,red,'y')
    for y in [-4.85,-1.55,1.6,4.65]:
        box(-6.74,y,1.7,.19,.2,3.36,rail)
        box(-6.72,y,.52,.24,.23,1,amber)
        box(-6.59,y,2.25,.06,.19,.67,lamp)
    for i in range(3):
        box(-4.97,4.84,3.06+i*.11,3.57,.14,.105,metal)
    for x in [-6.54,-3.4]:
        box(x,4.65,2.61,.07,.08,.68,led)
    start=set(scene.objects)
    van()
    group_since(start,'Van',(-4.95,2.63,0))
    # A visitor moves a fictional pallet from the van to its marked bay.
    if visiting:
        shuttle(-1.55,2.43) if unloaded else shuttle(-4.35,-.43)
    else:
        deck(-5.84,-1.24)
    # Dispatch and returns, two marked bays.
    for x in [-1.72,1.88,3.97,5.72]:
        box(x,-3.42,.021,1.63,2.28,.018,apron,.01)
        for j in [-1,1]:
            box(x+j*.76,-3.42,.035,.038,2.12,.016,amber,0)
    for name,x in [('Shipment',3.97),('ShipmentB',5.73)]:
        start=set(scene.objects)
        deck(x,-3.56)
        group_since(start,name,(x,-3.56,0))
    box(1.88,-3.49,.45,1.2,.95,.86,red,.065)
    start=set(scene.objects)
    box(1.88,-3.49,.88,1.28,1.02,.11,matte)
    group_since(start,'ReturnLid',(1.88,-2.98,.88))
    box(1.88,-4,.59,.68,.02,.23,pale)
    # Receiving terminal and angled scanner.
    bench(-1.7,-3.45,2.25)
    box(-2.1,-3.34,1.26,.07,.08,.49,rail)
    box(-2.1,-3.32,1.63,.95,.08,.63,matte,.035)
    box(-2.1,-3.37,1.63,.85,.026,.53,green)
    for i in range(4):
        box(-2.2,-3.39,1.78-.09*i,.54-.08*i,.015,.027,led)
    box(-2.03,-3.68,1.034,.73,.28,.036,post)
    box(-1.17,-3.44,1.12,.49,.42,.24,matte)
    box(-1.17,-3.65,1.13,.38,.027,.055,led)
    # Roller conveyor and safety frame for sorting.
    box(-1.81,.14,.59,1.54,3.34,.19,post)
    for i in range(20):
        rod(-1.81,-1.38+i*.16,.74,.067,1.41,metal,'x')
    for s in [-1,1]:
        box(-1.81+s*.747,.13,.73,.09,3.41,.23,amber)
        for y in [-1.27,.11,1.53]:
            box(-1.81+s*.63,y,.32,.1,.11,.63,rail)
        box(-1.81+s*.76,.7,1.35,.1,.17,1.32,rail)
    box(-1.81,.7,2.04,1.61,.24,.12,rail)
    box(-1.81,.54,1.96,1.31,.04,.046,led)
    start=set(scene.objects)
    crate(-1.88,-.75,.81,.81,.66,.58)
    crate(-1.69,.16,.81,.57,.48,.42)
    group_since(start,'Conveyor',(0,0,0))
    # Steel pallet racks with varying stock profiles.
    for x in [-2.66,-.86,.94,2.74]:
        for y in [3.2,4.33]:
            box(x,y,1.39,.087,.087,2.78,post)
            box(x,y,.14,.15,.15,.28,amber)
    for j,z in enumerate([.21,1.08,1.95]):
        box(.04,3.77,z,5.46,1.13,.1,post)
        box(.04,3.17,z,5.5,.085,.13,red)
        for i in range(9):
            if (i*7+j)%8==0: continue
            x=-2.37+i*.598
            h=.38+((i*7+3*j)%4)*.075
            moving = j==2 and i in (1,4,7)
            if moving:
                start=set(scene.objects)
            crate(x,3.66,z+.06,.535,.7,h,green if (i+3*j)%6==0 else brown)
            if moving:
                group_since(start,'Stock'+str(i),(x,3.66,z+.06))
            box(x,3.12,z,.22,.01,.064,pale,0)
    # Photography sweep, camera on tripod and softboxes.
    box(5.14,3.41,.042,3.17,2.54,.08,pale)
    box(5.14,4.46,1.29,3.17,.1,2.51,pale)
    box(5.1,3.8,.47,1.81,1.15,.85,pale)
    start=set(scene.objects)
    rod(5.1,3.76,.938,.51,.086,metal)
    rod(5.1,3.76,.984,.45,.014,matte)
    rod(5.17,3.66,1.26,.23,.55,green)
    rod(5.17,3.66,1.53,.14,.14,green)
    box(5.17,3.431,1.27,.24,.014,.19,pale)
    group_since(start,'Turntable',(5.1,3.76,.895))
    for x in [3.88,6.4]:
        rod(x,3.03,.86,.036,1.69,rail)
        box(x,3.04,1.94,.19,.76,.94,matte,.05)
        box(x+(.11 if x<5 else -.11),3.04,1.94,.052,.68,.87,led)
    for i in range(3):
        leg=rod(5.13+.19*cos(2*pi*i/3),2.4+.19*sin(2*pi*i/3),.73,.026,1.39,post)
        leg.rotation_euler=(0,-.28,2*pi*i/3)
    start=set(scene.objects)
    box(5.13,2.4,1.45,.55,.28,.35,matte,.04)
    rod(5.13,2.6,1.46,.126,.24,rail,'y')
    rod(5.13,2.71,1.46,.13,.052,metal,'y')
    box(5.13,2.25,1.45,.34,.025,.215,green)
    box(5.13,2.4,1.64,.2,.15,.065,post)
    box(5.31,2.38,1.63,.09,.1,.045,amber)
    group_since(start,'CameraHead',(5.13,2.4,1.45))
    # Packing station and kraft roll.
    bench(5.18,-.57,2.95)
    gantry(5.18,-.57,2.95)
    start=set(scene.objects)
    crate(5.48,-.49,1.01,.98,.72,.66)
    group_since(start,'PackingBox',(5.48,-.49,1.01))
    rod(4.26,-.46,1.36,.21,.72,tape)
    rod(4.26,-.46,1.725,.09,.02,brown)
    for i in range(3):
        box(6.26,-.55,1.05+i*.067,.4,.62,.052,brown)
    for i in range(2):
        rod(4.79,-.78,1.08+.14*i,.12,.14,amber)
    for i in range(11):
        box(3.36+i*.32,-2.01,.027,.17,.42,.018,amber,0,angle=-.52)

def area(pos, target, energy, width, tint):
    light=bpy.data.lights.new('Softbox','AREA')
    light.energy=energy
    light.shape='DISK'
    light.size=width
    light.color=tint
    obj=bpy.data.objects.new('Softbox',light)
    scene.collection.objects.link(obj)
    obj.location=pos
    obj.rotation_euler=(Vector(target)-Vector(pos)).to_track_quat('-Z','Y').to_euler()

if __name__ == '__main__':
    hero='dragon' in sys.argv
    visiting='visit' in sys.argv or 'helped' in sys.argv
    unloaded='helped' in sys.argv
    if visiting:
        green=mat('9e4a30', .21)
        amber=mat('d5b270',.26)
        wall=mat('85949a')
    if not hero:
        warehouse()
    actor=dragon()
    actor.location=(0,0,0) if hero else (.16,-.93,.02)
    actor.rotation_euler.z=radians(-12 if hero else 13)
    if not hero:
        actor.scale=(1.14,)*3
    if visiting:
        host=dragon()
        host.location=(-4.93,-1.9,.04)
        host.rotation_euler.z=radians(57)
        actor.rotation_euler.z=radians(-35)
        for part in host.children:
            material=part.data.materials[0]
            if 'Verdigris' in material.name:
                part.data.materials[0]=mat('475a93')
            elif 'Celadon' in material.name:
                part.data.materials[0]=mat('829fca')
            elif 'Madder'in material.name:
                part.data.materials[0]=mat('ecd084')
    bpy.context.view_layer.update()
    stem='dragon' if hero else 'warehouse'
    if visiting:
        stem='helped' if unloaded else 'visit'
    if 'export' in sys.argv:
        bpy.ops.export_scene.gltf(filepath=str(out/(stem+'.glb')), export_format='GLB',
                                  export_apply=True,export_yup=True,export_cameras=False,export_lights=False)
    if 'model-only' in sys.argv:
        sys.exit(0)
    camera=bpy.data.cameras.new('Editorial')
    cam=bpy.data.objects.new('Camera',camera)
    scene.collection.objects.link(cam)
    scene.camera=cam
    cam.location=(1.15,-4.8,2.04) if hero else (8,-18,15)
    target=(.03,0,1.05) if hero else (0,0,1.42)
    cam.rotation_euler=(Vector(target)-Vector(cam.location)).to_track_quat('-Z','Y').to_euler()
    camera.type='ORTHO'
    camera.ortho_scale=2.61 if hero else 18.57
    if hero:
        area((-2,-3,4),(0,0,1),260,3,(1,.84,.71))
        area((2,-1,3),(0,0,1),135,2,(.71,.89,1))
        area((1,2,3),(0,0,1),335,1.6,(1,.74,.5))
    else:
        area((-5,-6,12),(0,0,0),2350,8,(1,.88,.71))
        area((8,-2,9),(1,0,1),1250,7,(.79,.87,1))
        area((-1,4,7),(0,0,0),820,5,(1,.85,.62))
        area((5,3,3),(5,3,0),85,2,(.82,.91,1))
    scene.render.engine='CYCLES'
    scene.cycles.samples=18 if 'final' in sys.argv else 4
    scene.cycles.use_denoising=True
    scene.cycles.max_bounces=5
    scene.render.film_transparent=True
    scene.world.color=(.29,.34,.4)
    scene.render.resolution_x=1000 if hero else 1800
    scene.render.resolution_y=1000 if hero else 1320
    scene.render.resolution_percentage=100 if 'final' in sys.argv else 62
    scene.render.filepath=str(out/(stem+'.png'))
    scene.render.image_settings.file_format='PNG'
    scene.render.image_settings.color_mode='RGBA'
    scene.view_settings.look='AgX - Medium High Contrast'
    bpy.context.view_layer.update()
    for p in [(-1.7,-3.45,1.6),(-1.81,0,1.71),(-.4,3.2,2.68),(5.13,3.8,2.03),(5.17,-.6,2.25),(4.9,-3.5,1.36),(1.88,-3.49,1.0),(-4.95,3.1,3.1),(.16,-.93,1.4)]:
        point=world_to_camera_view(scene,cam,Vector(p))
        print('anchor',p,round(point.x,3),round(1-point.y,3))
    bpy.ops.render.render(write_still=True)

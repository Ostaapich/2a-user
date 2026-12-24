"""Small offline Cycles passes for the Cargo window. No WebGL in the dashboard."""
from math import radians, sin, cos
from pathlib import Path
import sys
import bpy
from mathutils import Vector
from studio import (area, box, crate, dragon, group_since, mat, scene,
                    matte, rail, post, green, brown, amber, red, led)

output = Path(sys.argv[1])
output.mkdir(parents=True, exist_ok=True)
preview = 'preview' in sys.argv
camera = bpy.data.cameras.new('Window')
cam = bpy.data.objects.new('View', camera)
scene.collection.objects.link(cam)
scene.camera = cam
scene.render.engine = 'CYCLES'
scene.cycles.samples = 5 if preview else 20
scene.cycles.use_denoising = True
scene.cycles.max_bounces = 4
scene.render.film_transparent = True
scene.world.color = (.24, .32, .38)
scene.view_settings.look = 'AgX - Medium High Contrast'
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.render.resolution_percentage = 65 if preview else 100


def shoot(name, width, height, pos, target, lens):
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    cam.location = pos
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    camera.lens = lens
    scene.render.filepath = str(output / (name+'.png'))
    bpy.ops.render.render(write_still=True)


def reset():
    for obj in list(scene.objects):
        if obj != cam:
            bpy.data.objects.remove(obj, do_unlink=True)


def portrait():
    actor = dragon()
    for part in actor.children:
        if "tail" in part.name.lower():
            part.hide_render = True
    # Make the courier lean out of the hatch and look towards the visitor.
    actor.rotation_euler = (radians(-5), radians(-6), radians(-8))
    area((-1.6,-2.7,3.8), (0,0,1.4), 250, 2.1, (1,.85,.68))
    area((2,-1.6,2.3), (0,0,1.3), 115, 2.3, (.58,.87,1))
    area((1.2,1.4,2.7), (0,0,1.55), 430, 1.4, (1,.56,.23))
    area((-1.4,.9,2), (0,0,1.3), 120, 1.1, (.49,1,.97))
    for i in ([4] if preview else range(9)):
        yaw = radians((i-4)*3.5)
        shoot('look%d'%i, 432, 384, (3.8*sin(yaw), -3.8*cos(yaw), 2.02),
              (-.12,-.08,1.46), 84)


def hall():
    # Low-angle view down the aisle towards the glazed loading doors.
    box(0,3,-.1,25,24,.2,mat('497578'))
    box(0,8.5,2.7,26,.35,6,mat('224650'))
    box(0,3.1,5.4,25,14,.1,rail)
    daylight = mat('ffe8ae',glow=5)
    sky = mat('a8ecff',glow=3)
    beam = mat('ff9734',glow=1.5)
    for i in range(-6,7):
        x=i*1.42
        for row in range(3):
            box(x,8.25,1+row*1.26,1.31,.05,1.16,daylight if row<2 else sky)
        box(x,4.2,4.94,.09,10,.26,post)
    for i in range(4):
        y = -1 + i*2.3
        box(0,y,4.66,20,.13,.18,matte)
        for side in [-1,1]:
            box(side*1.45,y,4.52,2,.19,.09,daylight)
            box(side*.95,y,0,.052,2.3,.02,amber)
    for side in [-1,1]:
        for bay in range(5):
            start = set(scene.objects)
            for level in range(5):
                z=.17+level*.81
                box(0,0,z,2.46,1,.11,post)
                box(0,-.52,z,2.46,.12,.14,red)
                box(0,-.57,z+.03,2.36,.03,.024,beam)
                if level%2:
                    box(0,-.45,z-.072,1.73,.08,.04,led)
                for k in range(4):
                    index = level*7+bay*4+k+side
                    if index%11 == 0:
                        continue
                    crate(k*.594-.87,-.084,z+.064,.55,.76,.43+.065*(index%4),
                          green if index%4 == 0 else brown)
            for x in (-1.19,1.19):
                box(x,-.555,2.19,.088,.118,4.38,rail)
                box(x,-.622,3.95,.036,.03,.32,led)
            bay_obj = group_since(start, 'Bay', (0,0,0))
            bay_obj.location = (side*(2.56+.22*bay), -.55+2.59*bay, 0)
            bay_obj.rotation_euler.z = -side*radians(85)
    area((0,7,3.7), (0,1,2), 1100, 4, (1,.67,.37))
    area((0,-2,4.2), (0,1,1.6), 215, 4, (.32,.81,1))
    area((0,2,4.1), (0,2,0), 370, 3, (1,.78,.51))
    camera.dof.use_dof = True
    camera.dof.focus_distance = 1.35
    camera.dof.aperture_fstop = .86
    shoot('aisle', 1920, 480, (0,-3.3,1.48), (0,3,2.03), 13.5)
    camera.dof.use_dof = False


def parcels():
    # Separate pass for the front edge of the hatch.
    for side, x, height, tone in [(-1,-1,.52,brown), (1,.99,.73,brown),
                                  (-1,-1.43,.89,green), (1,1.59,1,green)]:
        start = set(scene.objects)
        crate(0,0,0,.76,.64,height,tone)
        item = group_since(start, 'Box', (0,0,0))
        item.location = (x,.05 if abs(x)<1.3 else .61,0)
        item.rotation_euler.z = -side*radians(27)
    area((-1,-2,3), (0,0,.58), 190, 2, (1,.84,.63))
    area((2,.45,2.5), (0,0,.52), 265, 2, (1,.68,.35))
    shoot('parcels', 1344, 448, (0,-4.6,2.15), (0,0,1.02), 44)


if __name__ == '__main__':
    for stage in (portrait, hall, parcels):
        if len(sys.argv) == 2 or stage.__name__ in sys.argv or preview:
            reset()
            stage()

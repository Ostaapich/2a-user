"""Jade warehouse courier. Blender 4.5, Z up, facing -Y, origin between feet."""
from math import cos, sin, pi
import bpy
from mathutils import Vector, Euler


def dragon():
    """Build an independent, unrigged character without changing scene settings."""
    def attach(obj, parent):
        bpy.context.collection.objects.link(obj)
        obj.parent = parent
        return obj

    root = attach(bpy.data.objects.new('Dragon', None), None)
    root.empty_display_size = .16

    def material(name, code, rough=.44, metal=0):
        m = bpy.data.materials.new('Courier • ' + name)
        rgb = tuple((b / 255.) ** 2.2 for b in bytes.fromhex(code)) + (1.,)
        m.diffuse_color = rgb
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get('Principled BSDF')
        bsdf.inputs['Base Color'].default_value = rgb
        bsdf.inputs['Roughness'].default_value = rough
        bsdf.inputs['Metallic'].default_value = metal
        return m

    jade = material('Verdigris', '287c73', .35)
    scale = material('Celadon', '55ad94', .37)
    forest = material('Deep teal', '114b49')
    mane = material('Pine', '163e42', .52)
    ivory = material('Rice paper', 'f2d5a0')
    sand = material('Ocher', 'bd804c')
    brass = material('Antique bronze', 'cd8b45', .36, .63)
    gold = material('Burnished edge', 'f8c673', .32, .45)
    amber = material('Amber', 'e08b31', .24, .18)
    ink = material('Obsidian', '101a23', .14)
    glint = material('Catchlight', 'fffcf1', .12)
    fabric = material('Madder', 'b13f24', .71)
    trim = material('Vermilion', 'e56a32', .57)
    leather = material('Saddle leather', '673626', .52)

    def shell(name, mat, rings):
        count = len(rings[0])
        end = (len(rings) - 1) * count
        faces = [tuple(reversed(range(count)))]
        for start in range(0, end, count):
            for j in range(count):
                u, v = start + j, start + (j + 1) % count
                faces.append((u, v, v + count, u + count))
        faces.append(tuple(range(end, end + count)))
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([p for ring in rings for p in ring], [], faces)
        mesh.materials.append(mat)
        mesh.polygons.foreach_set('use_smooth', [True] * len(faces))
        mesh.update()
        return attach(bpy.data.objects.new(name, mesh), root)

    def oval(name, mat, pos, radii, tilt=(0., 0., 0.), n=16):
        rx, ry, rz = radii
        rot = Euler(tilt).to_matrix()
        rings = []
        for k in range(1, n // 2):
            lat = 2 * pi * k / n - pi / 2
            rings.append([Vector(pos) + rot @ Vector((
                rx * cos(lat) * cos(2*pi*i/n),
                ry * cos(lat) * sin(2*pi*i/n), rz * sin(lat),
            )) for i in range(n)])
        return shell(name, mat, rings)

    def sweep(name, mat, controls, width=(1., 0., 0.), n=12, steps=3):
        # Parallel-transport an elliptical section along a Catmull–Rom spine.
        data = [Vector((*p[:4], p[-1])) for p in controls]
        samples = []
        for i in range(len(data) - 1):
            a, b, c, d = [data[max(0, min(len(data)-1, j))]
                          for j in (i-1, i, i+1, i+2)]
            for j in range(steps):
                u = j / steps
                samples.append(b + .5*u*((c-a) + u*(
                    (2*a-5*b+4*c-d) + u*(-a+3*b-3*c+d))))
        samples.append(data[-1])
        axis = Vector(width)
        rings = []
        for i, p in enumerate(samples):
            first = samples[max(i-1, 0)]
            last = samples[min(i+1, len(samples)-1)]
            tangent = Vector((last - first)[:3]).normalized()
            axis = (axis - tangent * axis.dot(tangent)).normalized()
            cross = tangent.cross(axis)
            rings.append([Vector(p[:3]) + axis * max(.001,p[3]) * cos(2*pi*j/n)
                          + cross * max(.001,p[4]) * sin(2*pi*j/n)
                          for j in range(n)])
        return shell(name, mat, rings)

    # Broad shoulders and an arched neck counterbalance the curled tail.
    sweep('Spine', jade, [
        (0,.08,.23,.095,.12), (0,.065,.36,.255,.23),
        (0,.042,.59,.32,.293), (0,.035,.84,.276,.228),
        (0,.02,.995,.29,.225), (0,.027,1.17,.195,.18),
        (0,-.04,1.4,.188,.174), (0,-.066,1.5,.1,.1)], n=24)
    sweep('Ventral scales', ivory, [
        (0,-.08,.32,.04,.025), (0,-.182,.44,.16,.05),
        (0,-.23,.61,.204,.065), (0,-.185,.84,.168,.055),
        (0,-.188,1,.16,.06), (0,-.13,1.19,.1,.047)], n=20)
    for i, z in enumerate((.52,.66,.8,.94)):
        y = (-.28,-.286,-.25,-.24)[i]
        sweep('Belly ridge', sand, [
            (-.153,y+.043,z+.028,.002), (0,y-.003,z,.009),
            (.153,y+.043,z+.028,.002)], (0,0,1), n=8, steps=5)

    sweep('Sweeping tail', jade, [
        (0,.18,.51,.215), (.04,.415,.32,.17), (.26,.59,.19,.134),
        (.56,.56,.16,.104), (.76,.4,.23,.075), (.83,.24,.42,.052),
        (.806,.25,.563,.029)], n=18, steps=5)
    for x,y,z,r in ((.08,.45,.43,.066),(.24,.588,.304,.062),
                    (.43,.6,.255,.055),(.585,.545,.244,.045),
                    (.72,.424,.275,.034)):
        sweep('Tail scute', forest, [(x,y,z,r), (x+.045,y+.025,z+.054,r*.69),
                                     (x+.068,y+.036,z+.097,.002)])
    for i in (-1,0,1):
        sweep('Tail plume', brass if i == 0 else forest, [
            (.82,.23,.42,.022), (.815+.028*i,.24,.554,.063,.044),
            (.779+.066*i,.26,.633,.047,.035),
            (.728+.102*i,.29,.774-.076*abs(i),.002)])

    for s in (-1,1):
        def side(name, mat, path, axis=(1,0,0), **opts):
            return sweep(name, mat, [(s*x,*p) for x,*p in path],axis,**opts)

        oval('Haunch', jade,(s*.222,.032,.36),(.171,.212,.23),(.24,0,s*.13))
        side('Hock', forest,[(.24,.045,.38,.125),(.265,.012,.19,.115),
                              (.264,-.05,.105,.107)])
        oval('Foot', jade,(s*.266,-.089,.115),(.143,.194,.116),(0,0,s*.19),20)
        for i in (-1,0,1):
            x = .293 + i*.073
            y = -.236+.021*abs(i)+.015*i
            oval('Toe',scale,(s*x,y,.087),(.05,.066,.061))
            side('Claw',ivory,[(x,y-.035,.086,.032),
                                (x+.003,y-.071,.073,.025),
                                (x+.012,y-.098,.054,.003)],n=8)
        # The left hand rests at the hip. The other reaches out to greet a guest.
        if s == 1:
            arm = [(.192,.026,.947,.135),(.379,-.02,.826,.107),
                   (.445,-.14,.772,.087),(.494,-.235,.874,.083)]
            wrist = (.51,-.272,.917)
        else:
            arm = [(.2,.029,.953,.129),(.38,-.005,.793,.116),
                   (.396,-.105,.661,.092),(.368,-.204,.603,.081)]
            wrist = (.357,-.228,.584)
        side('Sleeve', jade, arm, (0,0,1), n=16)
        x,y,z = wrist
        side('Wrist guard', leather,[(*arm[-2][:3],.088),(*arm[-1][:3],.094),
                                     (x,y,z,.087)])
        side('Brass cuff', brass,[(*arm[-1][:3],.098),
                                  (x*.4+.6*arm[-1][0],y*.4+.6*arm[-1][1],
                                   z*.4+.6*arm[-1][2],.094)], steps=1)
        oval('Paw',scale,(s*x,y,z),(.092,.078,.097))
        for i in (-1,0,1):
            oval('Finger',scale,(s*(x+.047*i),y-.028,z+s*(.073-.013*abs(i))),
                 (.035,.043,.062),(0,s*i*.24,0),12)
        oval('Thumb',jade,(s*(x-.069),y-.041,z+.011),(.043,.041,.049),n=12)

    # Twisted scarf, hand-finished hems and a brass toggle.
    for i in (0,1):
        sweep('Scarf end', fabric if i else trim, [
            (-.19,.078,1.08,.057,.036),(-.34,.163,1.07,.083,.033),
            (-.495,.203,1.055-i*.083,.07,.023),
            (-.645+i*.115,.248,1.126-i*.23,.05,.019),
            (-.742+i*.12,.246,1.121-i*.236,.012,.011)], (0,0,1))
    for z, r, tone, angle in [(1.04,.109,fabric,.13),(1.107,.078,trim,-.074)]:
        oval('Scarf',tone,(0,.003,z),(.349,.306,r),(.12,angle,0),24)
    oval('Toggle',brass,(-.196,-.238,1.081),(.076,.033,.076),(0,0,-.49))
    oval('Inset',forest,(-.213,-.264,1.081),(.046,.013,.046),(0,0,-.49))

    # Sculpt the skull and muzzle as lofted volumes with a dropped jaw.
    sweep('Skull', jade, [
        (0,-.464,1.365,.109,.094), (0,-.359,1.414,.267,.192),
        (0,-.19,1.438,.398,.293),(0,.013,1.465,.396,.315),
        (0,.185,1.461,.306,.265),(0,.254,1.423,.13,.131),
        (0,.273,1.425,.01,.01)],n=28,steps=5)
    sweep('Muzzle',scale,[
        (0,-.635,1.36,.03,.03),(0,-.605,1.365,.162,.088),
        (0,-.536,1.367,.223,.124),(0,-.428,1.368,.214,.117),
        (0,-.317,1.343,.264,.142),(0,-.216,1.372,.232,.154)],n=24)
    sweep('Chin',ivory,[
        (0,-.606,1.306,.047,.021),(0,-.564,1.284,.169,.057),
        (0,-.432,1.257,.215,.075),(0,-.251,1.246,.258,.089),
        (0,-.115,1.247,.168,.073)],n=24)
    sweep('Mouth',forest,[
        (-.223,-.417,1.319,.004),(-.19,-.56,1.304,.01),
        (-.1,-.603,1.308,.01),(0,-.615,1.303,.008),
        (.1,-.603,1.308,.01),(.19,-.56,1.304,.01),
        (.223,-.417,1.319,.004)],(0,0,1),n=8)
    for i in range(5):
        y = -.22+i*.128
        h = (1.69,1.752,1.76,1.701,1.55)[i]
        sweep('Crown', mane, [
            (0,y,h-.065,.092,.062),(0,y+.057,h+.021,.084,.051),
            (0,y+.114,h+.075,.049,.039),(0,y+.2,h+.108,.002)],n=14)

    for s in (-1,1):
        side('Antler',brass,[
            (.225,.024,1.624,.077),(.251,.061,1.76,.061),
            (.31,.115,1.889,.052),(.329,.166,1.979,.036),
            (.298,.197,2.064,.003)],n=16)
        side('Tine',brass,[(.293,.104,1.85,.039),(.395,.124,1.892,.035),
                            (.46,.146,1.963,.003)])
        side('Horn base',sand,[(.223,.028,1.652,.081),(.242,.051,1.722,.071)])
        side('Ear',jade,[(.289,.023,1.545,.096,.08),(.433,.073,1.597,.113,.064),
                          (.537,.121,1.653,.087,.044),
                          (.63,.179,1.754,.002)],(0,0,1))
        side('Inner ear',sand,[(.355,-.011,1.559,.024,.016),
                               (.455,.017,1.606,.061,.018),
                               (.579,.111,1.707,.003)],(0,0,1))
        for j in range(3):
            z = 1.468-.111*j
            side('Cheek ruff',forest if j<2 else mane,[
                (.263,-.071,z,.108,.087),(.41-.02*j,.035,z-.008,.094,.068),
                (.536-.036*j,.142,z+.021-j*.052,.003)],(0,0,1))
        # Slightly inset amber eyes with hand-placed double glints.
        tilt = (.097,-s*.115,s*.67)
        oval('Socket',forest,(s*.244,-.36,1.477),(.104,.056,.102),tilt,20)
        oval('Iris',amber,(s*.25,-.376,1.477),(.086,.06,.084),tilt,20)
        oval('Pupil',ink,(s*.259,-.397,1.481),(.066,.051,.072),tilt,20)
        oval('Catchlight',glint,(s*.279-.012,-.437,1.514),(.016,.014,.016),n=12)
        oval('Glint',gold,(s*.296,-.428,1.461),(.007,.007,.007),n=10)
        side('Brow',scale,[(.107,-.384,1.539,.022),(.182,-.366,1.578,.048),
                           (.296,-.291,1.604,.047),(.385,-.195,1.637,.002)],(0,0,1))
        oval('Nostril',forest,(s*.106,-.589,1.441),(.032,.015,.021),
             (-.59,0,s*.28))
        side('Whisker',gold,[(.174,-.553,1.342,.018),(.299,-.537,1.324,.012),
                              (.45,-.394,1.341,.01),(.55,-.26,1.412,.008),
                              (.61,-.19,1.404,.002)],(0,0,1),n=8,steps=5)
        for x,y,z in ((.314,-.333,1.38),(.337,-.303,1.405),(.359,-.269,1.378)):
            oval('Freckle',gold,(s*x,y,z),(.014,.014,.012),n=10)
    return root

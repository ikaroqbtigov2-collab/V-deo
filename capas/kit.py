"""What both covers are made of: the game's city, its characters and their R6 poses, light and effects, in Blender (Cycles).
Everything is written in the game's space (studs, y up, a character looks to -z); G() turns it to Blender's."""
import bpy, json, math, os, random
import numpy as np
from mathutils import Matrix, Vector, Quaternion, Euler
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))); CI = C.inverted()
D = math.pi/180
def G(p): return Vector((p[0], -p[2], p[1]))
def lin(c):
    c = np.asarray(c, float); return np.where(c <= .04045, c/12.92, ((c + .055)/1.055)**2.4)
def hexc(h): return tuple(lin([int(h[i:i+2], 16)/255 for i in (0, 2, 4)])) + (1,)

def start(w, h, spp, hdri, turn=0, power=1, seed=0):
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene
    r = s.render; r.engine = 'CYCLES'; r.resolution_x, r.resolution_y = w, h; r.film_transparent = False
    c = s.cycles; c.device = 'CPU'; c.samples = spp; c.use_adaptive_sampling = True; c.adaptive_threshold = .02; c.use_denoising = True; c.denoiser = 'OPENIMAGEDENOISE'; c.seed = seed
    c.max_bounces = 6; c.diffuse_bounces = 3; c.glossy_bounces = 3; c.transparent_max_bounces = 24; c.sample_clamp_indirect = 6; c.caustics_reflective = c.caustics_refractive = False
    s.view_settings.view_transform = 'Raw' if False else 'Standard'; s.view_layers[0].use_pass_z = True
    w_ = s.world = bpy.data.worlds.new('w'); w_.use_nodes = True; n, l = w_.node_tree.nodes, w_.node_tree.links; bg = n['Background']
    e = n.new('ShaderNodeTexEnvironment'); e.image = bpy.data.images.load(hdri); m = n.new('ShaderNodeMapping'); m.inputs['Rotation'].default_value[2] = turn*D; t = n.new('ShaderNodeTexCoord')
    l.new(t.outputs['Generated'], m.inputs['Vector']); l.new(m.outputs['Vector'], e.inputs['Vector']); l.new(e.outputs['Color'], bg.inputs['Color']); bg.inputs['Strength'].default_value = power
    return s

def camera(at, to, fov, roll=0, focus=None, fstop=2.8):          # fov: vertical, degrees
    s = bpy.context.scene; d = bpy.data.cameras.new('cam'); o = bpy.data.objects.new('cam', d); s.collection.objects.link(o); s.camera = o
    a, b = G(at), G(to); o.location = a; q = (b - a).to_track_quat('-Z', 'Y'); o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = q @ Quaternion((0, 0, 1), roll*D)
    d.sensor_fit = 'VERTICAL'; d.angle = fov*D; d.clip_start = .05; d.clip_end = 6000
    if focus is not None: d.dof.use_dof = True; d.dof.focus_distance = (G(focus) - a).length; d.dof.aperture_fstop = fstop
    return o

def sun(way, power, color, soft=1.0):                            # way: from the sun to the ground, game space
    d = bpy.data.lights.new('sun', 'SUN'); d.energy = power; d.color = color; d.angle = soft*D; o = bpy.data.objects.new('sun', d); bpy.context.scene.collection.objects.link(o)
    o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = G(way).to_track_quat('-Z', 'Y'); return o
def lamp(at, power, color, r=1.0, to=None, spread=None):
    d = bpy.data.lights.new('lamp', 'AREA' if to is not None else 'POINT'); d.energy = power; d.color = color; o = bpy.data.objects.new('lamp', d); bpy.context.scene.collection.objects.link(o); o.location = G(at)
    if to is not None: d.shape = 'DISK'; d.size = r*2; o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = (G(to) - G(at)).to_track_quat('-Z', 'Y'); o.visible_camera = False
    else: d.shadow_soft_size = r
    return o

# --- materials -------------------------------------------------------------------------------------------------------------
class N:                                                          # a short way to write shader nodes
    def __init__(s, m): s.t = m.node_tree; s.n = s.t.nodes; s.l = s.t.links
    def __call__(s, kind, _out=0, _op=None, **k):
        x = s.n.new('ShaderNode' + kind)
        if _op: x.operation = _op
        for a, v in k.items():
            i = x.inputs[int(a[1:])] if a[0] == 'i' and a[1:].isdigit() else x.inputs[a.replace('_', ' ')]
            if isinstance(v, bpy.types.NodeSocket): s.l.new(v, i)
            else: i.default_value = v
        return x.outputs[_out]
    def math(s, op, a, b=0, c=0): return s('Math', _op=op, i0=a, i1=b, i2=c)
    def ramp(s, v, *stops):
        x = s.n.new('ShaderNodeValToRGB'); s.l.new(v, x.inputs[0]); e = x.color_ramp.elements
        while len(e) < len(stops): e.new(.5)
        for i, (p, c) in enumerate(stops): e[i].position = p; e[i].color = c if len(c) == 4 else (*c, 1)
        return x.outputs[0]
    def mix(s, f, a, b, mode='MIX'):
        x = s.n.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = mode
        for i, v in ((0, f), (6, a), (7, b)):
            if isinstance(v, bpy.types.NodeSocket): s.l.new(v, x.inputs[i])
            else: x.inputs[i].default_value = v
        return x.outputs[2]
def material(name, **k):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    for a, v in k.items(): b.inputs[a.replace('_', ' ')].default_value = v
    return m, N(m), b

def city_materials(night=0.0, ruin=False, sky=0.0):
    out = []
    # 0 walls and everything solid
    m, n, b = material('wall', Roughness=.82); col = n('VertexColor', Layer_Name='c') if False else n('Attribute'); col.node.attribute_name = 'c'; geo = n('NewGeometry'); pos = geo.node.outputs['Position']
    big = n('TexNoise', Vector=pos, Scale=.035, Detail=6., Roughness=.6); fine = n('TexNoise', Vector=pos, Scale=.9, Detail=5., Roughness=.7)
    c = n.mix(1., col, n.ramp(big, (.3, (.72, .72, .72)), (.7, (1.1, 1.1, 1.1))), 'MULTIPLY'); c = n.mix(1., c, n.ramp(fine, (.3, (.86, .86, .86)), (.7, (1.06, 1.06, 1.06))), 'MULTIPLY')
    if ruin: c = n.mix(n('Attribute', 2).node.outputs[2], c, (.012, .011, .01, 1)); c.node.inputs[0].links[0].from_node.attribute_name = 's'
    n.l.new(c, b.inputs['Base Color']); bev = n('Bevel', Radius=.09); bev.node.samples = 3
    bump = n('Bump', Strength=.25, Distance=.06, Height=fine, Normal=bev); n.l.new(bump, b.inputs['Normal']); out.append(m)
    # 1 glass: panes in a frame, each a little different, some with a light on
    m, n, b = material('glass'); uv = n('UVMap'); uv.node.uv_map = 'uv'; col = n('Attribute'); col.node.attribute_name = 'c'
    cell = n('VectorMath', _op='DIVIDE', i0=uv, i1=(4.4, 6.2, 1.)); fl = n('VectorMath', _op='FLOOR', i0=cell); fr = n('VectorMath', _op='FRACTION', i0=cell); sx = n('SeparateXYZ', Vector=fr); x, y = sx, sx.node.outputs[1]
    seed = n('Attribute', 2); seed.node.attribute_name = 'r'; seed = seed.node.outputs[2]
    r = n('TexWhiteNoise', 1, Vector=n('VectorMath', _op='ADD', i0=fl, i1=n('CombineXYZ', X=seed, Y=seed, Z=seed))); r = r.node.outputs[0]
    ex = n.math('MULTIPLY', n.math('MINIMUM', x, n.math('SUBTRACT', 1., x)), 4.4); ey = n.math('MULTIPLY', n.math('MINIMUM', y, n.math('SUBTRACT', 1., y)), 6.2); pane = n.math('GREATER_THAN', n.math('MINIMUM', ex, ey), .16)
    tint = n.mix(1., col, n.ramp(r, (0, (.35, .35, .35)), (1, (.8, .8, .8))), 'MULTIPLY'); tint = n.mix(sky, tint, n.mix(r, (.16, .27, .36, 1), (.42, .56, .66, 1))) if sky else tint; base = n.mix(pane, (.035, .036, .038, 1) if not sky else (.2, .21, .22, 1), tint); n.l.new(base, b.inputs['Base Color'])
    n.l.new(n.math('ADD', n.math('MULTIPLY', pane, -.42), .5), b.inputs['Roughness']); n.l.new(n.math('MULTIPLY', pane, .55 + .4*(sky > 0)), b.inputs['Metallic']); b.inputs['Specular IOR Level'].default_value = .8
    wav = n('TexNoise', Vector=n('NewGeometry').node.outputs['Position'], Scale=.11, Detail=2.); tilt = n('Bump', Strength=.06, Distance=1., Height=n.math('ADD', wav, n.math('MULTIPLY', r, .0))); n.l.new(tilt, b.inputs['Normal'])
    if night > 0:
        on = n.math('MULTIPLY', n.math('GREATER_THAN', r, 1 - night), pane); warm = n.ramp(n.math('FRACT', n.math('MULTIPLY', r, 37.)), (0, (1., .55, .22)), (.7, (1., .74, .45)), (1, (.7, .82, 1.))); n.l.new(warm, b.inputs['Emission Color']); n.l.new(n.math('MULTIPLY', on, 1.5), b.inputs['Emission Strength'])
    out.append(m)
    # 2 road
    m, n, b = material('road'); col = n('Attribute'); col.node.attribute_name = 'c'; pos = n('NewGeometry').node.outputs['Position']
    a = n('TexNoise', Vector=pos, Scale=.05, Detail=7., Roughness=.65); g = n('TexNoise', Vector=pos, Scale=5., Detail=3.); c = n.mix(1., col, n.ramp(a, (.3, (.55, .55, .56)), (.7, (1.1, 1.08, 1.05))), 'MULTIPLY')
    cr = n('TexVoronoi', Vector=n('VectorMath', _op='ADD', i0=pos, i1=n('VectorMath', _op='SCALE', i0=n('TexNoise', 1, Vector=pos, Scale=.3, Detail=4.), Scale=3.)), Scale=.055); cr.node.feature = 'DISTANCE_TO_EDGE'
    c = n.mix(n.ramp(cr.node.outputs['Distance'], (.004, (.8, .8, .8)), (.012, (0, 0, 0))), c, (.012, .012, .012, 1)); n.l.new(c, b.inputs['Base Color'])
    n.l.new(n.ramp(a, (.36, (.16, .16, .16)), (.56, (.78, .78, .78))), b.inputs['Roughness']); n.l.new(n('Bump', Strength=.35, Distance=.05, Height=g), b.inputs['Normal']); out.append(m)
    # 3 lamps and signs, 4 leaves, 5 painted metal
    m, n, b = material('lit', Roughness=.5); col = n('Attribute'); col.node.attribute_name = 'c'; n.l.new(col, b.inputs['Base Color']); n.l.new(col, b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = 3 + 4*(night > 0); out.append(m)
    m, n, b = material('leaf', Roughness=.7); col = n('Attribute'); col.node.attribute_name = 'c'; g = n('TexNoise', Vector=n('NewGeometry').node.outputs['Position'], Scale=.8, Detail=4.); n.l.new(n.mix(1., col, n.ramp(g, (.3, (.5, .5, .5)), (.7, (1.25, 1.25, 1.1))), 'MULTIPLY'), b.inputs['Base Color']); out.append(m)
    m, n, b = material('paint', Roughness=.28, Metallic=.15); b.inputs['Coat Weight'].default_value = .7; b.inputs['Coat Roughness'].default_value = .06; col = n('Attribute'); col.node.attribute_name = 'c'; n.l.new(col, b.inputs['Base Color']); bev = n('Bevel', Radius=.05); bev.node.samples = 3; n.l.new(bev, b.inputs['Normal']); out.append(m)
    return out

# --- blocks: rows of 16 (pos3 quat4 size3 rgb3 soot kind mat) as one mesh ---------------------------------------------------
CUBE_V = np.array([[x, y, z] for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)])
CUBE_F = [([0, 1, 3, 2], 0), ([4, 6, 7, 5], 0), ([0, 4, 5, 1], 1), ([2, 3, 7, 6], 1), ([0, 2, 6, 4], 2), ([1, 5, 7, 3], 2)]
WEDGE_F = [([0, 4, 5, 1], 1), ([1, 5, 7, 3], 2), ([0, 1, 3], 0), ([4, 7, 5], 0), ([0, 3, 7, 4], 1)]
def rot(q, v): # q (n,4) xyzw, v (n,k,3)
    u = q[:, None, :3]; w = q[:, None, 3:]; return v + 2*np.cross(u, np.cross(u, v) + w*v)
def blocks(rows, mats, name='blocks', at=None):
    rows = np.asarray(rows, float).reshape(-1, 16); V, F, size, cols, mi, uvs, soot, rnd = [], [], [], [], [], [], [], []; base = 0; rng = np.random.default_rng(3); seed = rng.random(len(rows))*97
    k = rows[:, 14].round().astype(int)
    for kind in (0, 2, 3):
        R = rows[(k == kind) if kind else ((k != 2) & (k != 3))]; sd = seed[(k == kind) if kind else ((k != 2) & (k != 3))]
        if not len(R): continue
        if kind == 2:
            n = 16; a = np.arange(n)/n*2*np.pi; T = np.concatenate([np.c_[np.full(n, sx), np.cos(a)*.5, np.sin(a)*.5] for sx in (-.5, .5)]); fs = [([i, i + n, (i + 1) % n + n, (i + 1) % n], 3) for i in range(n)] + [(list(range(n)), 0), (list(range(2*n - 1, n - 1, -1)), 0)]
        else: T, fs = CUBE_V, CUBE_F if kind == 0 else WEDGE_F
        L = T[None]*R[:, None, 7:10]; W = rot(R[:, 3:7], L) + R[:, None, :3]; V.append(np.stack([W[..., 0], -W[..., 2], W[..., 1]], -1).reshape(-1, 3)); m = len(T); off = base + np.arange(len(R))*m; base += len(R)*m
        c = lin(R[:, 10:13])
        for f, ax in fs:
            F.append((off[:, None] + np.array(f)[None]).ravel()); size.append(np.full(len(R), len(f))); cols.append(c); mi.append(R[:, 15].astype(int)); soot.append(R[:, 13]); rnd.append(sd)
            p = L[:, f]; w = W[:, f]
            if ax == 0: uv = np.stack([p[..., 2], w[..., 1]], -1)
            elif ax == 1: uv = np.stack([p[..., 0], p[..., 2]], -1)
            else: uv = np.stack([p[..., 0], w[..., 1]], -1)
            uvs.append(uv.reshape(-1, 2))
    V = np.concatenate(V); F = np.concatenate(F); size = np.concatenate(size); me = bpy.data.meshes.new(name); me.vertices.add(len(V)); me.vertices.foreach_set('co', V.astype('f4').ravel()); me.loops.add(len(F)); me.loops.foreach_set('vertex_index', F.astype('i4')); me.polygons.add(len(size)); me.polygons.foreach_set('loop_start', np.r_[0, np.cumsum(size)[:-1]].astype('i4'))
    me.polygons.foreach_set('material_index', np.clip(np.concatenate(mi), 0, 5).astype('i4')); [me.materials.append(m) for m in mats]
    a = me.attributes.new('c', 'FLOAT_COLOR', 'FACE'); c = np.concatenate(cols); a.data.foreach_set('color', np.c_[c, np.ones(len(c))].astype('f4').ravel())
    for nm, v in (('s', soot), ('r', rnd)): me.attributes.new(nm, 'FLOAT', 'FACE').data.foreach_set('value', np.concatenate(v).astype('f4'))
    u = me.uv_layers.new(name='uv'); u.data.foreach_set('uv', np.concatenate(uvs).astype('f4').ravel()); me.attributes.new('sharp_face', 'BOOLEAN', 'FACE').data.foreach_set('value', np.ones(len(size), bool)); me.update(calc_edges=True); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    if at is not None: o.matrix_world = C @ at @ CI
    return o
def data(f): return np.fromfile(f'{ROOT}/trailer/data/{f}.bin', '<f4').reshape(-1, 16).astype(float)
def spot(pos, yaw=0, pitch=0, roll=0, scale=1): return Matrix.Translation(pos) @ Euler((pitch*D, yaw*D, roll*D), 'YXZ').to_matrix().to_4x4() @ Matrix.Scale(scale, 4)
def car(paint, lit=True):
    d = json.load(open(f'{ROOT}/trailer/data/car.json'))['detail']; P = np.array([int(paint[i:i+2], 16)/255 for i in (0, 2, 4)]); rows = []
    def num(x):
        try: float(x); return True
        except ValueError: return False
    def add(L, off=(0, 0, 0), turn=0):
        for l in L:
            v = [float(x) for x in l[:6]]; tok = l[6]; rest = list(l[7:]); q = [0, 0, 0, 1]; k = mt = 0; body = tok.rstrip('*ow')
            if body and body != tok: rest += list(tok[len(body):]); tok = body
            if 'o' in rest: k = 2
            if 'w' in rest: k = 3
            if '*' in rest: continue
            nums = [float(x) for x in rest if num(x)]
            if len(nums) >= 4: q = nums[:4]
            if tok[0] == 'p' and num(tok[1:]): c = P*float(tok[1:])/100; mt = 5
            elif tok == 'g': c = np.array([.05, .06, .068]); mt = 5
            elif tok == 'h': c = np.array([.95, .9, .78]); mt = 3 if lit else 0
            elif tok == 't': c = np.array([.75, .1, .08]); mt = 3 if lit else 0
            elif tok == 'a': c = np.array([.66, .38, .16])
            else: c = np.array([int((tok*2 if len(tok) == 3 else tok)[i:i+2], 16)/255 for i in (0, 2, 4)]) if len(tok) == 6 else np.array([int(x*2, 16)/255 for x in tok])
            p = [-v[3], v[4], -v[5]] if turn else v[3:6]; rows.append([p[0] + off[0], p[1] + off[1], p[2] + off[2], *q, *v[:3], *c, 0, k, mt])
    add(d['body']); [add(d[k], o) for k, o in dict(frontLeft=(-3.3, -2.35, -2.55), rearLeft=(-3.3, -2.35, .56), frontRight=(3.3, -2.35, -2.55), rearRight=(3.3, -2.35, .56)).items()]
    for i, o in enumerate([(2.98, -1.05, -5.2), (-2.98, -1.05, -5.2), (2.98, -1.05, 4.9), (-2.98, -1.05, 4.9)]): add(d['wheel'], o, i % 2)
    add(d['steer'], (-1.25, .89, -1.66)); return np.array(rows)

# --- characters ----------------------------------------------------------------------------------------------------------------
PARTS = ['T', 'H', 'RA', 'LA', 'RL', 'LL']; NODE = dict(T='Torso', H='Head', RA='Right Arm', LA='Left Arm', RL='Right Leg', LL='Left Leg'); SIDE = dict(RA=1, LA=-1, RL=1, LL=-1)
SOCK = dict(H=(0, 1, 0), RA=(1, .5, 0), LA=(-1, .5, 0), RL=(1, -1, 0), LL=(-1, -1, 0))
def mv(x, y, z): return Matrix.Translation((x, y, z))
def rx(a): return Matrix.Rotation(a*D, 4, 'X')
def ry(a): return Matrix.Rotation(a*D, 4, 'Y')
def rz(a): return Matrix.Rotation(a*D, 4, 'Z')
def compose(e):                                                    # the same angles the game's clips use -> a matrix per part, about the hips
    g = lambda p, k, d=0: e.get(p, {}).get(k, d); sl = lambda p: mv(g(p, 'right'), g(p, 'up'), -g(p, 'forward')); body = lambda a, b, c: ry(a) @ rx(-b) @ rz(-c)
    limb = lambda p: ry(g(p, 'swing')*SIDE[p]) @ rx(g(p, 'raise')) @ rz(g(p, 'spread')*SIDE[p]) @ ry(g(p, 'twist')*SIDE[p])
    t = sl('T') @ body(g('T', 'twist'), g('T', 'lean'), g('T', 'tilt')); o = dict(T=t); o['H'] = t @ mv(*SOCK['H']) @ sl('H') @ body(g('H', 'turn'), g('H', 'nod'), g('H', 'tilt'))
    for p in ('RA', 'LA'): o[p] = t @ mv(*SOCK[p]) @ sl(p) @ limb(p)
    for p in ('RL', 'LL'):
        L = t @ mv(*SOCK[p]) @ sl(p) @ limb(p)
        if g(p, 'root'): L = sl(p) @ Matrix.LocRotScale(t.translation, Quaternion().slerp(t.to_quaternion(), g(p, 'hips', .35)), None) @ mv(*SOCK[p]) @ limb(p)
        if g(p, 'ground'): L = mv(0, -3 - (L @ Vector((-.5*SIDE[p], -2, 0))).y, 0) @ L
        o[p] = L
    return o
def point(o, p, x=0, y=0, z=0): return o[p] @ Vector((x, y, z))
class Actor:
    def __init__(s, file, at, pose, yaw=0, pitch=0, roll=0, k=1, gloss=.5, light=1.0):
        """at: where the feet stand (the hips are 3 above); yaw 0 looks to -z"""
        before = set(bpy.data.objects); path = file if file.endswith('.glb') else f'{ROOT}/models/rigs/{file}.glb'; bpy.ops.import_scene.gltf(filepath=path); new = [o for o in bpy.data.objects if o not in before]; s.arm = next(o for o in new if o.type == 'ARMATURE'); s.meshes = [o for o in new if o.type == 'MESH' and o.parent == s.arm or o.type == 'MESH' and o.find_armature() == s.arm]
        for o in new:
            if o.type == 'MESH' and o not in s.meshes: bpy.data.objects.remove(o)
        s.k = k; s.root = Matrix.Translation(at) @ Matrix.Translation((0, 3*k, 0)) @ Euler((pitch*D, yaw*D, roll*D), 'YXZ').to_matrix().to_4x4(); s.o = compose(pose) if isinstance(pose, dict) else pose
        flip = ry(180); arm = s.arm; bones = arm.pose.bones; rest = {p: bones[NODE[p]].bone.matrix_local.copy() for p in PARTS}
        hips = Vector((0, 0, 3*k)); base = Vector((0, 0, 3*k)) ; tr = rest['T'].translation.copy()
        for p in PARTS:                                              # deform = where the part goes * the inverse of where it was, in the file's space (+z front)
            m = s.o[p].copy(); m.translation *= k; m = flip @ m @ flip; want = C @ Matrix.Translation((0, 3*k, 0)) @ m @ CI
            r0 = rest[p].translation.copy(); sock = Vector(SOCK.get(p, (0, 0, 0))); off = (CI @ (r0 - tr)) - Vector((-sock.x*k, sock.y*k, 0)) if p != 'T' else Vector((0, 0, 0))
            deform = want @ Matrix.Translation(C.to_3x3() @ off) @ Matrix.Translation(-r0); bones[NODE[p]].matrix = deform @ rest[p]; bpy.context.view_layer.update()
        arm.matrix_world = C @ s.root @ flip @ mv(0, -3*k, 0) @ CI; bpy.context.view_layer.update()
        for o in s.meshes:
            for sl in o.material_slots:
                m = sl.material; b = next((x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'), None)
                if b: b.inputs['Roughness'].default_value = gloss; b.inputs['Metallic'].default_value = 0; b.inputs['Specular IOR Level'].default_value = .45; b.inputs['Sheen Weight'].default_value = .15
    def at(s, p, x=0, y=0, z=0):                                     # a point of a part, in the game's space
        v = s.o[p] @ Vector((x, y, z)); return s.root @ (v*s.k)
def frames(clip, f):                                                # a pose of the game's own clips
    c = json.load(open(f'{ROOT}/trailer/data/clips.json'))[clip]; ks = c['keys']; a = max((k for k in ks if k['f'] <= f), key=lambda k: k['f'], default=ks[0]); b = min((k for k in ks if k['f'] > f), key=lambda k: k['f'], default=a); w = 0 if a is b else (f - a['f'])/(b['f'] - a['f']); w = w*w*(3 - 2*w); e = {}
    for p in PARTS:
        x, y = a['p'].get(p, {}), b['p'].get(p, {}); e[p] = {k: x.get(k, .35 if k == 'hips' else 0)*(1 - w) + y.get(k, .35 if k == 'hips' else 0)*w for k in {*x, *y}}
    return e

# --- effects ---------------------------------------------------------------------------------------------------------------------
def glow_mat(name, color, power):
    m = bpy.data.materials.new(name); m.use_nodes = True; n = N(m); n.n.clear(); e = n('Emission', Color=(*color, 1), Strength=power); o = n.n.new('ShaderNodeOutputMaterial'); n.l.new(e, o.inputs[0]); return m
def rod(a, b, r, mat, r2=None, sides=10):
    a, b = G(a), G(b); d = b - a; bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=r, radius2=r if r2 is None else r2, depth=d.length); o = bpy.context.object; o.location = (a + b)/2; o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = d.to_track_quat('Z', 'Y'); o.data.materials.append(mat); [setattr(p, 'use_smooth', True) for p in o.data.polygons]; return o
def card_mat(name, image, color, alpha=1, emit=0, lit=.6):           # a picture of ours that faces the camera: smoke, fire
    m = bpy.data.materials.new(name); m.use_nodes = True; n = N(m); n.n.clear(); t = n('TexImage'); t.node.image = bpy.data.images.load(f'{ROOT}/art/fx/{image}.png', check_existing=True); al = n.math('MULTIPLY', t.node.outputs['Alpha'], alpha); inf = n('ObjectInfo'); al = n.math('MULTIPLY', al, inf.node.outputs['Alpha'])
    c = n.mix(1., t, (*color, 1), 'MULTIPLY'); d = n('BsdfDiffuse', Color=c); tr = n('BsdfTranslucent', Color=c); s = n('MixShader', i0=.5, i1=d, i2=tr)
    if emit: s = n('AddShader', i0=s, i1=n('Emission', Color=c, Strength=emit)) if lit else n('Emission', Color=c, Strength=emit)
    s = n('MixShader', i0=al, i1=n('BsdfTransparent'), i2=s); o = n.n.new('ShaderNodeOutputMaterial'); n.l.new(s, o.inputs[0]); return m
def card(at, size, mat, spin=0, alpha=1, shadow=False):
    bpy.ops.mesh.primitive_plane_add(size=1); o = bpy.context.object; o.location = G(at); cam = bpy.context.scene.camera; o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = cam.rotation_quaternion @ Quaternion((0, 0, 1), spin); o.scale = (size, size, size); o.data.materials.append(mat); o.color = (1, 1, 1, alpha); o['card'] = True; o.visible_shadow = shadow; o.visible_glossy = False; o.visible_diffuse = False; return o
def rubble(center, n, spread, size, seed, colors, hole=0, out=None):   # pieces in the air, rows for blocks()
    r = random.Random(seed); rows = []
    for _ in range(n):
        v = Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))).normalized()
        if out: v = (v + Vector(out)*r.random()*1.6).normalized()
        d = hole + spread*r.random()**1.3; p = Vector(center) + v*d; s = size[0] + (size[1] - size[0])*r.random()**3.2; q = Quaternion((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))).normalized(); c = r.choice(colors); j = .85 + .3*r.random()
        rows.append([*p, q.x, q.y, q.z, q.w, s, s*(.35 + .6*r.random()), s*(.5 + .6*r.random()), *[min(1, x*j) for x in c], 0, 0, 0])
    return np.array(rows)
def sparks(center, n, reach, mats, seed, r=.03, out=None, start=.6):
    q = random.Random(seed)
    for _ in range(n):
        v = Vector((q.gauss(0, 1), q.gauss(0, 1), q.gauss(0, 1))).normalized()
        if out: v = (v + Vector(out)*q.random()*1.8).normalized()
        d = start + reach*q.random()**1.4; l = .25 + .9*q.random()*(d/reach + .3); a = Vector(center) + v*d - Vector((0, .02*d*d*.3, 0)); rod(a, a + v*l, r*(.5 + q.random()), q.choice(mats), 0, 5)

def depth(out):                                                       # how far everything is, without the smoke in the way
    s = bpy.context.scene; c = s.cycles; keep = c.samples, c.use_denoising, c.max_bounces; soft = [o for o in bpy.data.objects if o.get('card')]
    for o in soft: o.hide_render = True
    c.samples, c.use_denoising, c.max_bounces = 1, False, 0; write(out + '_z'); c.samples, c.use_denoising, c.max_bounces = keep
    for o in soft: o.hide_render = False
def render(out, **marks):                                             # marks: points the grading needs, as places in the picture (0..1)
    from bpy_extras.object_utils import world_to_camera_view as see
    s = bpy.context.scene; json.dump({k: list(see(s, s.camera, G(v)))[:2] for k, v in marks.items()}, open(out + '.json', 'w')); depth(out); write(out)
def shift(actor, d): actor.root = Matrix.Translation(d) @ actor.root; actor.arm.matrix_world = Matrix.Translation(G(d)) @ actor.arm.matrix_world; bpy.context.view_layer.update()
def write(out):
    s = bpy.context.scene; im = s.render.image_settings
    try: im.media_type = 'MULTI_LAYER_IMAGE'
    except Exception: pass
    im.file_format = 'OPEN_EXR_MULTILAYER'; im.color_depth = '16'; s.render.filepath = out + '.exr'; s.render.use_file_extension = False; bpy.ops.render.render(write_still=True)

# --- what the covers share ---------------------------------------------------------------------------------------------------------
class Frame:
    """The picture as a place: at(u, v, d) is the point d studs in front of the lens, u and v from -1.78..1.78 and -1..1 across the picture."""
    def __init__(s, at, to, fov, roll=0, **k):
        s.cam = camera(at, to, fov, roll, **k); s.half = math.tan(fov*D/2); q = s.cam.rotation_quaternion.to_matrix().to_4x4(); s.m = CI @ Matrix.Translation(s.cam.location) @ q
    def at(s, u, v, d): return s.m @ Vector((u*d*s.half, v*d*s.half, -d))
    def way(s, x, y, z): return (s.m.to_3x3() @ Vector((x, y, z))).normalized()
    def actor(s, file, u, v, d, pose, yaw=180, pitch=0, roll=0, level=1.0, **k):
        """hips at (u, v, d); yaw 180 looks at the lens, -90 to the right of the picture, 90 to the left. level: 1 stands upright in the world, 0 in the picture"""
        a = Actor(file, (0, 0, 0), pose, **k); r = s.m.to_3x3(); f = -r.col[2]; flat = Matrix.Rotation(math.atan2(-f.x, -f.z), 3, 'Y'); q = r.to_quaternion().slerp(flat.to_quaternion(), level)
        new = Matrix.Translation(s.at(u, v, d)) @ q.to_matrix().to_4x4() @ Euler((pitch*D, yaw*D, roll*D), 'YXZ').to_matrix().to_4x4(); a.arm.matrix_world = C @ new @ a.root.inverted() @ CI @ a.arm.matrix_world; a.root = new; bpy.context.view_layer.update(); return a
def soften(actor, r=.035):                                             # the blocks' edges catch the light
    for o in actor.meshes:
        if o.name.split('.')[0] not in ('Corpo', 'Cabeca'): continue
        for sl in o.material_slots:
            n = N(sl.material); b = next(x for x in n.n if x.type == 'BSDF_PRINCIPLED'); bev = n('Bevel', Radius=r); bev.node.samples = 4; n.l.new(bev, b.inputs['Normal'])
def cape(actor, name, blow=(0, 0), wave=.25, lift=0.0, phase=0):       # bends the stiff cape: blow = studs its hem goes right and back
    for o in actor.meshes:
        if name not in o.name: continue
        v = o.data.vertices; top = max(p.co.z for p in v); low = min(p.co.z for p in v)
        for p in v:
            t = (top - p.co.z)/(top - low); e = t**1.5; w = math.sin(p.co.x*2.1 + t*5 + phase)*wave*e + math.sin(p.co.x*4.3 - t*3 + phase*2)*wave*.35*e; p.co.x += -blow[0]*e + p.co.x*.35*e; p.co.y += blow[1]*e + w; p.co.z += lift*e*t
        o.data.update()
def eyes(actor, mat, y=.62, z=-.62, x=.2, r=.1):
    for sx in (-1, 1):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=r, segments=16, ring_count=8, location=G(actor.at('H', sx*x, y, z))); bpy.context.object.data.materials.append(mat)
def beam(a, b, r, core, halo): rod(a, b, r, core, sides=14); rod(a, b, r*2.1, halo, sides=14)
def halo_mat(name, color, power, alpha):
    m = bpy.data.materials.new(name); m.use_nodes = True; n = N(m); n.n.clear(); lw = n('LayerWeight', 1, Blend=.5); f = n.math('MULTIPLY', n.math('POWER', n.math('SUBTRACT', 1., lw), 2.), alpha); s = n('AddShader', i0=n('BsdfTransparent'), i1=n('Emission', Color=(*color, 1), Strength=n.math('MULTIPLY', f, power))); o = n.n.new('ShaderNodeOutputMaterial'); n.l.new(s, o.inputs[0]); return m
def hammer(at, axis, face, scale=1.55):                                # at: the lower end of the handle; axis: to the head; face: where the head strikes
    before = set(bpy.data.objects); bpy.ops.wm.obj_import(filepath=f'{ROOT}/models/marreta_jogo.obj', forward_axis='NEGATIVE_Z', up_axis='Y', use_split_objects=True); y = Vector(axis).normalized(); x = Vector(face); x = (x - y*x.dot(y)).normalized(); z = x.cross(y); r = Matrix((x, y, z)).transposed().to_4x4(); r.translation = Vector(at)
    for o in [o for o in bpy.data.objects if o not in before]:
        o.matrix_world = C @ r @ Matrix.Scale(scale, 4) @ CI @ o.matrix_world
        for sl in o.material_slots: m, n, b = material('h', Roughness=.35); b.inputs['Base Color'].default_value = hexc('b5161a' if 'Vermelho' in sl.material.name else 'e8a81c'); b.inputs['Coat Weight'].default_value = .5; sl.material = m
        for p in o.data.polygons: p.use_smooth = False
def web(a, b, mat, r=.05, seed=1, sag=0):
    q = random.Random(seed); a, b = Vector(a), Vector(b); n = 26; d = b - a; u = d.cross(Vector((.3, 1, .2))).normalized(); w = d.cross(u).normalized()
    for s in range(3):
        cu = bpy.data.curves.new('web', 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = r*(1 if s == 0 else .5); sp = cu.splines.new('POLY'); sp.points.add(n)
        for i in range(n + 1): t = i/n; k = r*1.5*(s > 0); p = a + d*t + u*k*math.cos(t*60 + s*3.1) + w*k*math.sin(t*60 + s*3.1) - Vector((0, sag*4*t*(1 - t), 0)); sp.points[i].co = (*G(p), 1)
        o = bpy.data.objects.new('web', cu); cu.materials.append(mat); bpy.context.scene.collection.objects.link(o)

# --- second version: the street's real models, letters that stand in the scene, dust with volume -----------------------------------
def street(name, paint='8a8f94', lit=False):
    p = np.array([int(paint[i:i+2], 16)/255 for i in (0, 2, 4)]); R = np.array(json.load(open(f'{ROOT}/capas/material/rua.json'))[name], float); k = R[:, 10] < 0; R[k, 10:13] = np.clip(p*-R[k, 10:11], 0, 1)
    g = R[:, 15] == 9; R[g, 10:13] = (.07, .09, .10); R[g, 15] = 5; l = R[:, 15] == 10; R[l, 15] = 3 if lit else 0; return R
def rod_row(a, b, t, c, mat=5, t2=None):                               # a bar from a to b, a row for blocks()
    a, b = Vector(a), Vector(b); d = b - a; q = d.to_track_quat('Z', 'Y'); m = (a + b)/2; return [*m, q.x, q.y, q.z, q.w, t, t2 or t, d.length, *c, 0, 0, mat]
def box(x0, x1, y0, y1, z0, z1, c, mat=0): return [(x0 + x1)/2, (y0 + y1)/2, (z0 + z1)/2, 0, 0, 0, 1, x1 - x0, y1 - y0, z1 - z0, *c, 0, 0, mat]
def facing(pos, look):                                                 # a place whose +z looks to 'look', standing upright
    z = Vector(look); z.y = 0; z.normalize(); x = Vector((0, 1, 0)).cross(z); m = Matrix((x, (0, 1, 0), z)).transposed().to_4x4(); m.translation = Vector(pos); return m
def enamel(name, color, wear=.5):                                      # painted sheet metal: flat colour, dirt in the noise, chips down to the iron
    m, n, b = material(name, Roughness=.42); p = n('TexCoord').node.outputs['Object']; a = n('TexNoise', Vector=p, Scale=1.1, Detail=8., Roughness=.65); f = n('TexNoise', Vector=p, Scale=7., Detail=6., Roughness=.75)
    c = n.mix(1., (*color, 1), n.ramp(a, (.32, (.74, .72, .68)), (.62, (1, 1, 1))), 'MULTIPLY'); chip = n.ramp(n.math('ADD', n.math('MULTIPLY', f, .75), n.math('MULTIPLY', a, .25)), (.655 - .03*wear, (0, 0, 0)), (.665 - .03*wear, (1, 1, 1)))
    n.l.new(n.mix(chip, c, (.055, .034, .024, 1)), b.inputs['Base Color']); n.l.new(n.ramp(a, (.3, (.62, .62, .62)), (.7, (.36, .36, .36))), b.inputs['Roughness']); n.l.new(n('Bump', Strength=.25, Distance=.02, Height=chip, Invert=True) if False else n('Bump', Strength=.3, Distance=.015, Height=f), b.inputs['Normal']); return m
def letters(text, height, face, side, at, deep=.3, align='CENTER', loose=0, seed=1, track=1.04):
    """Solid letters, one object each: 'at' is the place of the foot of the word, +z towards who reads. loose: how badly they are fixed (degrees)"""
    s = bpy.context.scene; F = bpy.data.fonts.load(f'{ROOT}/capas/material/roboto_condensed.ttf', check_existing=True); q = random.Random(seed); c = bpy.data.curves.new(text, 'FONT'); c.body = text; c.font = F; c.size = height/.711; c.align_x = align; c.space_character = track; c.extrude = deep/2; c.bevel_depth = .012*height; c.bevel_resolution = 1
    o = bpy.data.objects.new(text, c); s.collection.objects.link(o); bpy.context.view_layer.update(); me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o)
    n = len(me.vertices); up = list(range(n))
    def find(i):
        while up[i] != i: up[i] = up[up[i]]; i = up[i]
        return i
    for e in me.edges: up[find(e.vertices[0])] = find(e.vertices[1])
    V = np.array([v.co for v in me.vertices]); root = np.array([find(i) for i in range(n)]); spans = []
    for r in set(root):
        k = root == r; a, b = V[k, 0].min(), V[k, 0].max(); hit = [x for x in spans if x[0] < b - .02 and a + .02 < x[1]]
        for x in hit: spans.remove(x); a, b, k = min(a, x[0]), max(b, x[1]), k | x[2]
        spans.append((a, b, k))
    out = []
    for a, b, k in sorted(spans, key=lambda x: x[0]):
        ids = np.flatnonzero(k); new = {int(v): i for i, v in enumerate(ids)}; mid = (a + b)/2; mesh = bpy.data.meshes.new(text); polys = [p for p in me.polygons if k[p.vertices[0]]]
        mesh.from_pydata([(V[v][0] - mid, V[v][1], V[v][2]) for v in ids], [], [[new[v] for v in p.vertices] for p in polys]); mesh.materials.append(face); mesh.materials.append(side)
        for p, src in zip(mesh.polygons, polys): p.material_index = 0 if src.normal.z > .9 else 1; p.use_smooth = False
        o = bpy.data.objects.new(text, mesh); s.collection.objects.link(o); o['letter'] = True; o.matrix_world = C @ at @ mv(mid, 0, 0) @ rz(q.uniform(-loose, loose)) @ ry(q.uniform(-loose, loose)*1.5); out.append((o, mid, b - a))
    return out
def dust(at, size, color, thick, seed=0, scale=1.6, edge=.45, glow=None):  # a cloud with volume: at = its middle, size = its half sizes, in game space
    bpy.ops.mesh.primitive_cube_add(size=2); o = bpy.context.object; o.location = G(at); o.scale = (size[0], size[2], size[1]); m = bpy.data.materials.new('dust'); m.use_nodes = True; n = N(m); n.n.clear(); p = n('TexCoord').node.outputs['Object']
    v = n('VectorMath', _op='ADD', i0=p, i1=(seed*7.3, seed*3.1, seed*1.7)); w = n('TexNoise', 1, Vector=v, Scale=scale*.8, Detail=2.); v = n('VectorMath', _op='ADD', i0=v, i1=n('VectorMath', _op='SCALE', i0=w, Scale=.35)); f = n('TexNoise', Vector=v, Scale=scale, Detail=7., Roughness=.58)
    r = n('VectorMath', 1, 'LENGTH', i0=p); d = n.math('SUBTRACT', n.math('ADD', n.math('MULTIPLY', f, 1.9), -.42), n.math('MULTIPLY', n.math('POWER', r, 1.6), 1.0)); d = n.math('MULTIPLY', n.math('MINIMUM', n.math('MAXIMUM', d, 0.), edge), thick/edge)
    x = n('VolumePrincipled', Color=(*color, 1), Density=d, Anisotropy=.25); k = n.n.new('ShaderNodeOutputMaterial'); n.l.new(x, k.inputs[1]); o.data.materials.append(m); o['card'] = True; return o
def clean(top, hide=True):                                              # draws only the lower part (0..top) again: without the title, or (hide=False) with a new one
    r = bpy.context.scene.render; r.use_border, r.use_crop_to_border = True, False; r.border_min_x, r.border_max_x, r.border_min_y, r.border_max_y = 0, 1, 0, top
    for o in bpy.data.objects:
        if hide and (o.get('letter') or o.get('title')): o.hide_render = True

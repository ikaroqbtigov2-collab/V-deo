"""The game's name in solid letters, on nothing. python titulo.py <out.png> <width> <samples> <font.ttf> <stack|line>"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
out, W, spp, font, how = sys.argv[-5], int(sys.argv[-4]), int(sys.argv[-3]), sys.argv[-2], sys.argv[-1]
s = start(W, int(W*(.42 if how == 'stack' else .16)), spp, os.environ['HDRI'] + '/kloofendal_48d_partly_cloudy_puresky.hdr', power=.55, turn=150); s.render.film_transparent = True
F = bpy.data.fonts.load(font)
def face(name, top, low, rough=.32):
    m, n, b = material(name, Roughness=rough, Metallic=.1); z = n('SeparateXYZ', Vector=n('TexCoord').node.outputs['Object']); g = n.math('ADD', z.node.outputs[1], 0.); c = n.ramp(g, (.0, low), (.72, top)); no = n('TexNoise', Vector=n('TexCoord').node.outputs['Object'], Scale=9., Detail=6., Roughness=.7); n.l.new(n.mix(1., c, n.ramp(no, (.3, (.88, .88, .88)), (.7, (1.04, 1.04, 1.04))), 'MULTIPLY'), b.inputs['Base Color']); n.l.new(n.ramp(no, (.35, (.22, .22, .22)), (.7, (.48, .48, .48))), b.inputs['Roughness']); b.inputs['Coat Weight'].default_value = .5; b.inputs['Coat Roughness'].default_value = .12; return m
steel, n, b = material('edge', Roughness=.24, Metallic=1.0); b.inputs['Base Color'].default_value = (.62, .60, .56, 1); dark, n, b = material('side', Roughness=.45, Metallic=.6); b.inputs['Base Color'].default_value = (.018, .02, .024, 1)
brass, n, b = material('brass', Roughness=.22, Metallic=1.0); b.inputs['Base Color'].default_value = hexc('d9ab4e')
def word(t, x, y, size, mat, align='CENTER', edge=steel):
    objs = []
    for k in range(2):                                           # the letter, and a dark body a little wider behind it
        c = bpy.data.curves.new(t, 'FONT'); c.body = t; c.font = F; c.size = size; c.align_x = align; c.space_character = 1.02; c.extrude = .16 if k == 0 else .20; c.bevel_depth = .026 if k == 0 else .03; c.bevel_resolution = 3; c.offset = 0 if k == 0 else .055; o = bpy.data.objects.new(t, c); s.collection.objects.link(o); o.location = (x, y, 0 if k == 0 else -.2); o.data.materials.append(mat if k == 0 else dark); objs.append(o)
    bpy.context.view_layer.update(); o = objs[0]; o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.convert(target='MESH'); o.data.materials.append(edge); hi = max(v.co.z for v in o.data.vertices)
    for p in o.data.polygons: p.material_index = 0 if p.normal.z > .98 and p.center.z > hi - .004 else 1
    o.select_set(False); return o
blue, redm = face('blue', (.13, .42, .86), (.018, .085, .27)), face('redm', (.86, .10, .075), (.25, .012, .016))
def wide(o): return min(v.co.x for v in o.data.vertices), max(v.co.x for v in o.data.vertices)
if how == 'stack':
    low = word('VARIANTES', 0, -.10, 1.5, redm); a, b_ = wide(low); L = [low, word('HERÓIS', a, 1.02, 1.74, blue, 'LEFT'), word('VS', b_ - .02, 1.02, 1.42, brass, 'RIGHT', edge=brass)]
else: L = [word('HERÓIS', -.42, 0, 1.2, blue, 'RIGHT'), word('VS', 0, .08, .8, brass, edge=brass), word('VARIANTES', .42, 0, 1.2, redm, 'LEFT')]
bpy.context.view_layer.update(); P = [o.matrix_world @ v.co for o in L for v in o.data.vertices]; x0, x1, y0, y1 = min(p.x for p in P), max(p.x for p in P), min(p.y for p in P), max(p.y for p in P); print('box', x1 - x0, y1 - y0)
c = bpy.data.cameras.new('c'); o = bpy.data.objects.new('c', c); s.collection.objects.link(o); s.camera = o; asp = s.render.resolution_y/W; w = max((x1 - x0)*1.06, (y1 - y0)*1.16/asp); c.angle = 24*D; dist = w/2/math.tan(12*D); mid = Vector(((x0 + x1)/2, (y0 + y1)/2, 0)); o.location = mid + Vector((0, -dist*.10, dist)); o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = (mid - o.location).to_track_quat('-Z', 'Y')
def li(p, e, col, size): d = bpy.data.lights.new('l', 'AREA'); d.energy = e; d.color = col; d.size = size; q = bpy.data.objects.new('l', d); s.collection.objects.link(q); q.location = p; q.rotation_mode = 'QUATERNION'; q.rotation_quaternion = (mid - Vector(p)).to_track_quat('-Z', 'Y')
li((-4, 4, 6), 230, (1, .96, .9), 3); li((5, -3, 5), 120, (1, .7, .45), 3); li((0, 7, 1.5), 170, (.8, .9, 1), 4)
s.view_settings.view_transform = 'Standard'; s.render.image_settings.file_format = 'PNG'; s.render.image_settings.color_mode = 'RGBA'; s.render.filepath = out; bpy.ops.render.render(write_still=True)

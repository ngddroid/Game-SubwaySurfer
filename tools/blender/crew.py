"""
Comet Couriers crew builder (Blender 5.2, headless):
  ~/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/crew.py -- [ids...] [--preview DIR]
Writes game/crew/models/<id>.glb: one smooth skinned courier (torso and limbs are one continuous mesh made by a
Skin modifier + subdivision, auto-weighted to a 16-bone rig) with rigid head, face, hair, hat, hands, shoes, bag.

- Colours are not baked: every face's UV points at a cell of a 4x4 palette (PAL). The game fills the palette from
  game/crew/cast.gd per outfit, so one model serves all three outfits.
- Ambient occlusion is ray-traced here per vertex and stored in UV2.x (the game's toy shader multiplies it in).
- Arms are modelled in an A-pose (better skinning); the game rotates them down (game/crew/character.gd).
- No animation clips: Godot poses the bones procedurally every frame.
Axes: Blender +Z up, +Y = the courier's front (becomes Godot -Z after glTF export), -X = the courier's left ("L").
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "game", "crew", "models")

# palette cells (must match game/crew/character.gd PALETTE_KEYS)
PAL = {"skin": 0, "hair": 1, "top": 2, "top2": 3, "bottom": 4, "shoe": 5, "shoe2": 6, "bag": 7,
       "acc": 8, "eyes": 9, "white": 10, "dark": 11, "blush": 12, "hat": 13, "metal": 14, "mouth": 15}

CAST = {
    "zia": dict(hair="ponytail", hat="goggles", extra="satchel", face="grin"),
    "kenji": dict(hair="short", hat="bucket", extra="headphones", face="cool"),
    "pip": dict(hair="curly", hat="propeller", extra="backpack", face="joy", freckles=True),
    "rani": dict(hair="braid", hat="hood", extra="umbrella", face="smirk"),
    "volt": dict(hair="none", hat="antenna", extra="screen", robot=True, face="led"),
    "yeti": dict(hair="fluff", hat="beanie", extra="scarf", furry=True, face="joy", fangs=True),
    "marina": dict(hair="bob", hat="fishbowl", extra="tank", flippers=True, face="grin", lashes=True),
    "cinder": dict(hair="spiky", hat="welder", extra="apron", glow_hands=True, face="smirk", brow_up=True),
}

ARM_A = math.radians(38.0)            # A-pose: arms this far out from hanging straight down
ARM_DIR = Vector((math.sin(ARM_A), 0.0, -math.cos(ARM_A)))
SH = Vector((0.255, 0.0, 1.26))
EL = SH + ARM_DIR * 0.235
WR = EL + ARM_DIR * 0.2
HIP = Vector((0.125, 0.0, 0.72))
KN = Vector((0.125, 0.015, 0.41))
AN = Vector((0.125, 0.0, 0.11))
HEAD_C = Vector((0, 0.0, 1.56))
HEAD_R = Vector((0.31, 0.29, 0.315))


# Face expressions: eyelid cover (0 = wide open .. 1 = half-lidded), lid tilt (+ = outer corner down, friendly),
# brow shape (inner/outer height offsets), mouth (width, height, corner lift, tilt for a lopsided smirk, tongue).
FACES = {
    "grin":  dict(lid=0.35, lid_tilt=0.12, brow=(0.0, 0.012), mouth=(0.074, 0.058, 0.9, 0.0), tongue=True, teeth=0.32),
    "joy":   dict(lid=0.2, lid_tilt=0.18, brow=(0.018, 0.02), mouth=(0.07, 0.078, 0.6, 0.0), tongue=True, teeth=0.26),
    "cool":  dict(lid=0.62, lid_tilt=-0.04, brow=(-0.012, 0.004), mouth=(0.064, 0.034, 1.1, 0.16), tongue=False, teeth=0.42),
    "smirk": dict(lid=0.5, lid_tilt=-0.1, brow=(-0.016, 0.01), mouth=(0.066, 0.04, 1.0, 0.24), tongue=False, teeth=0.4),
}


def mirror(v, sx):
    return Vector((v.x * sx, v.y, v.z))


def uv_for(pal):
    u = (pal % 4 + 0.5) / 4.0
    v = (pal // 4 + 0.5) / 4.0
    return (u, 1.0 - v)           # glTF flips V


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def new_obj(name, bm, smooth=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = smooth
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


_PART = [0]


def mark(ob, closed=True):
    """Tag every face with a part id (negative = open surface) for hidden-face removal after the join."""
    _PART[0] += 1
    me = ob.data
    a = me.attributes.get("part") or me.attributes.new("part", "INT", "FACE")
    a.data.foreach_set("value", [_PART[0] if closed else -_PART[0]] * len(me.polygons))
    return ob


def paint(ob, pal, bone=None):
    mark(ob)
    me = ob.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv = me.uv_layers.active.data
    u = uv_for(pal)
    for i in range(len(uv)):
        uv[i].uv = u
    if bone:
        g = ob.vertex_groups.new(name=bone)
        g.add(list(range(len(me.vertices))), 1.0, "REPLACE")
    return ob


DETAIL = 0.58     # global tessellation factor for the rigid parts (mobile triangle budget)


def sphere(c, r, pal, bone, segs=24, rings=14, smooth=True, mat=None):
    segs = max(8, round(segs * DETAIL))
    rings = max(5, round(rings * DETAIL))
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    m = Matrix.Diagonal((r[0], r[1], r[2], 1.0))
    if mat is not None:
        m = mat @ m
    bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(c)) @ m, verts=bm.verts)
    return paint(new_obj("s", bm, smooth), pal, bone)


def cyl(c, r0, r1, h, pal, bone, segs=20, rot=None, smooth=True, caps=True):
    segs = max(6, round(segs * DETAIL))
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=caps, cap_tris=False, segments=segs, radius1=r0, radius2=r1, depth=h)
    m = Matrix.Translation(Vector(c))
    if rot is not None:
        m = m @ rot
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    ob = new_obj("c", bm, smooth)
    if smooth and caps and max(r0, r1) < 0.2:
        # small parts: flat caps on smooth sides give a crisp rim for no extra triangles
        for poly in ob.data.polygons:
            poly.use_smooth = len(poly.vertices) == 4
    elif smooth and caps:
        # big brims: bevel the rims so caps read as soft edges, not smeared normals
        mod = ob.modifiers.new("bev", "BEVEL")
        mod.width = min(0.012, h * 0.2, r0 * 0.3 + 0.001)
        mod.segments = 2
        mod.harden_normals = True
        apply_mods(ob)
        ob.data.polygons.foreach_set("use_smooth", [True] * len(ob.data.polygons))
    return mark(paint(ob, pal, bone), caps)


def box(c, size, pal, bone, bevel=0.0, rot=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    m = Matrix.Translation(Vector(c))
    if rot is not None:
        m = m @ rot
    bmesh.ops.transform(bm, matrix=m @ Matrix.Diagonal((size[0], size[1], size[2], 1.0)), verts=bm.verts)
    ob = new_obj("b", bm, smooth=False)
    if bevel > 0:
        mod = ob.modifiers.new("bev", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.harden_normals = True
        apply_mods(ob)
        ob.data.polygons.foreach_set("use_smooth", [True] * len(ob.data.polygons))
    return paint(ob, pal, bone)


def apply_mods(ob):
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.selected_objects:
        o.select_set(False)
    ob.select_set(True)
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def along(p0, p1):
    """Rotation matrix taking +Z to the direction p0->p1."""
    d = Vector(p1) - Vector(p0)
    return d.to_track_quat("Z", "Y").to_matrix().to_4x4()


def capsule(p0, p1, r, pal, bone, segs=16, rings=10):
    p0, p1 = Vector(p0), Vector(p1)
    return sphere((p0 + p1) / 2, (r, r, (p1 - p0).length / 2 + r), pal, bone, segs, rings, mat=along(p0, p1))


def tube(pts, r, pal, bone, segs=10, flat=1.0, normals=None, caps=True):
    """A smooth tube through pts; cross-section radius r (x flat along the given normals for straps)."""
    pts = [Vector(p) for p in pts]
    bm = bmesh.new()
    rings = []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        n = Vector(normals[i]).normalized() if normals else (Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((0, 1, 0)))
        side = t.cross(n).normalized()
        n = side.cross(t).normalized()
        ring = []
        for k in range(segs):
            a = math.tau * k / segs
            ring.append(bm.verts.new(p + side * math.cos(a) * r + n * math.sin(a) * r * flat))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(segs):
            a, b = rings[i][k], rings[i][(k + 1) % segs]
            c, d = rings[i + 1][(k + 1) % segs], rings[i + 1][k]
            bm.faces.new((a, b, c, d))
    if caps:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mark(paint(new_obj("t", bm, True), pal, bone), caps)


def face_y(x, z, lift=0.0):
    """Front surface of the head ellipsoid at (x, z) relative to HEAD_C (+ lift outward)."""
    q = 1.0 - (x / HEAD_R.x) ** 2 - (z / HEAD_R.z) ** 2
    return HEAD_R.y * math.sqrt(max(q, 0.0)) + lift


def face_decal(cx, ztop, w, h, pal, lift, rows=6, cols=12, depth=0.006):
    """A D-shaped patch (flat top, round bottom) lying on the face: an open smile or the tongue inside it."""
    bm = bmesh.new()
    grid = []
    for i in range(rows + 1):
        u = i / rows
        z = ztop - u * h
        hw = w * math.sqrt(max(0.0, 1.0 - u * u))
        row = []
        for j in range(cols + 1):
            x = cx - hw + 2 * hw * j / cols
            row.append(bm.verts.new(HEAD_C + Vector((x, face_y(x, z, lift), z))))
        grid.append(row)
    back = []
    for i in range(rows + 1):
        back.append([bm.verts.new(v.co - Vector((0, depth, 0))) for v in grid[i]])
    for i in range(rows):
        for j in range(cols):
            if i == rows - 1:
                pass
            bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    for v in [v for v in bm.verts if not v.link_faces]:
        bm.verts.remove(v)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # make sure the patch faces outward (+Y)
    if sum(f.normal.y for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return mark(paint(new_obj("d", bm, True), pal, "head"), False)


def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return (p - (a + ab * t)).length, t


# ------------------------------------------------------------------ body

def body_mesh(spec):
    """Torso + limbs as one continuous smooth mesh from a Skin-modifier skeleton."""
    pts = {}
    order = []

    def add(key, p, r):
        pts[key] = (Vector(p), r)
        order.append(key)

    furry = spec.get("furry", False)
    robot = spec.get("robot", False)
    w = 1.08 if furry else 1.0
    add("pelvis", (0, 0, 0.77), (0.225 * w, 0.17 * w))
    add("belly", (0, 0.005, 0.95), (0.235 * w, 0.175 * w))
    add("chest", (0, 0.0, 1.12), (0.25 * w, 0.18 * w))
    add("neck", (0, 0, 1.3), (0.1, 0.1))
    arm_r = 0.088 if not furry else 0.1
    for side, sx in (("L", -1), ("R", 1)):
        add("sh" + side, mirror(SH, sx), (arm_r + 0.006, arm_r + 0.006))
        add("el" + side, mirror(EL, sx), (arm_r - 0.008, arm_r - 0.008))
        add("wr" + side, mirror(WR, sx), (arm_r - 0.02, arm_r - 0.02))
        add("hip" + side, mirror(HIP, sx), (0.12, 0.12))
        add("kn" + side, mirror(KN, sx), (0.098, 0.098))
        add("an" + side, mirror(AN, sx), (0.082, 0.082))
    edges = [("pelvis", "belly"), ("belly", "chest"), ("chest", "neck")]
    for side in "LR":
        edges += [("chest", "sh" + side), ("sh" + side, "el" + side), ("el" + side, "wr" + side),
                  ("pelvis", "hip" + side), ("hip" + side, "kn" + side), ("kn" + side, "an" + side)]
    me = bpy.data.meshes.new("body")
    idx = {k: i for i, k in enumerate(order)}
    me.from_pydata([pts[k][0] for k in order], [(idx[a], idx[b]) for a, b in edges], [])
    ob = bpy.data.objects.new("body", me)
    bpy.context.scene.collection.objects.link(ob)
    skin = ob.modifiers.new("skin", "SKIN")
    skin.branch_smoothing = 0.75
    skin.use_smooth_shade = True
    for i, k in enumerate(order):
        sv = me.skin_vertices[0].data[i]
        sv.radius = pts[k][1]
        if k == "pelvis":
            sv.use_root = True
    sub = ob.modifiers.new("sub", "SUBSURF")
    sub.levels = 2
    sub.render_levels = 2
    apply_mods(ob)
    print("crew: body tris", sum(len(p.vertices) - 2 for p in ob.data.polygons))
    for p in ob.data.polygons:
        p.use_smooth = True
    # palette per region
    me = ob.data
    me.uv_layers.new(name="UVMap")
    uv = me.uv_layers.active.data
    arms = []
    for sx in (-1, 1):
        arms.append((mirror(SH, sx), mirror(EL, sx), mirror(WR, sx)))
    for poly in me.polygons:
        c = poly.center
        fore = min(seg_dist(c, e, w)[0] for _, e, w in arms)
        upper = min(seg_dist(c, s_, e)[0] for s_, e, _ in arms)
        on_arm = min(fore, upper) < 0.115 and abs(c.x) > 0.2
        if furry:
            pal = PAL["top"]
        elif robot:
            if on_arm:
                pal = PAL["metal"] if fore < upper else PAL["top"]
            elif c.z < 0.7:
                pal = PAL["metal"]
            elif c.z < 0.86:
                pal = PAL["bottom"]
            else:
                pal = PAL["top"]
        elif on_arm:
            pal = PAL["skin"] if fore < upper - 0.01 else PAL["top"]    # rolled sleeve ends at the elbow
        elif c.z < 0.86:
            pal = PAL["bottom"]                   # shorts / trousers and legs
        elif c.z > 1.29 and abs(c.x) < 0.13:
            pal = PAL["skin"]                     # neck
        else:
            pal = PAL["top"]                      # jacket
        u = uv_for(pal)
        for li in poly.loop_indices:
            uv[li].uv = u
    return mark(ob)


# ------------------------------------------------------------------ head, face, hair, hats

class Face:
    """The sculpted head (a sphere with fuller cheeks and chin) and a ray-cast helper that puts features on it."""

    def __init__(self):
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=26, v_segments=17, radius=1.0)
        bumps = [  # direction, width, amount
            (Vector((0.62, 0.62, -0.42)), 0.42, 0.075),     # cheeks
            (Vector((-0.62, 0.62, -0.42)), 0.42, 0.075),
            (Vector((0.0, 0.72, -0.68)), 0.36, 0.06),       # chin
            (Vector((0.0, 0.25, -0.95)), 0.5, -0.06),       # tuck under the jaw
            (Vector((0.0, 1.0, 0.25)), 0.45, -0.025),       # slightly flatter brow plane for the eyes
        ]
        bumps = [(d.normalized(), w, a) for d, w, a in bumps]
        for v in bm.verts:
            d = v.co.normalized()
            k = 1.0
            for bd, w, a in bumps:
                ang = d.angle(bd)
                k += a * math.exp(-(ang / w) ** 2)
            v.co = HEAD_C + Vector((d.x * HEAD_R.x, d.y * HEAD_R.y, d.z * HEAD_R.z)) * k
        self.tree = BVHTree.FromBMesh(bm)
        self.mesh = paint(new_obj("head", bm, True), PAL["skin"], "head")

    def hit(self, x, z, lift=0.0):
        """Point on the face at (x, z) relative to the head centre, lifted along the surface normal; and the normal."""
        o = HEAD_C + Vector((x, 1.0, z))
        loc, n, _, _ = self.tree.ray_cast(o, Vector((0, -1, 0)), 2.0)
        if loc is None:
            return HEAD_C + Vector((x, 0.2, z)), Vector((0, 1, 0))
        return loc + n * lift, n

    def frame(self, n, roll=0.0):
        """Matrix whose +Y is the surface normal and +X runs across the face (rolled about the normal)."""
        xa = n.cross(Vector((0, 0, 1))).normalized()
        za = xa.cross(n).normalized()
        m = Matrix((xa, n, za)).transposed().to_4x4()
        return m @ Matrix.Rotation(roll, 4, "Y")

    def blob(self, x, z, r, pal, lift, bone="head", roll=0.0, segs=12, rings=8):
        loc, n = self.hit(x, z, 0.0)
        return sphere(loc + n * lift, r, pal, bone, segs, rings, mat=self.frame(n, roll))

    def line(self, pts_xz, r, pal, lift, bone="head", flat=0.55):
        pts, nrm = [], []
        for x, z in pts_xz:
            loc, n = self.hit(x, z, lift)
            pts.append(loc)
            nrm.append(n)
        return mark(tube(pts, r, pal, bone, 8, flat=flat, normals=nrm), False)

    def patch(self, shape, pal, lift, rows=7, cols=14, bone="head"):
        """A thin surface lying on the face; shape(u, v) -> (x, z) with u down the rows, v across."""
        bm = bmesh.new()
        grid = []
        for i in range(rows + 1):
            row = []
            for j in range(cols + 1):
                x, z = shape(i / rows, j / cols)
                loc, _ = self.hit(x, z, lift)
                row.append(bm.verts.new(loc))
            grid.append(row)
        for i in range(rows):
            for j in range(cols):
                bm.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if sum(f.normal.y for f in bm.faces) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        return mark(paint(new_obj("patch", bm, True), pal, bone), False)


def lid_cap(center, frame, r, cut, pal, bone):
    """Upper eyelid: the top of an ellipsoid above local height `cut` (-1..1), oriented by frame."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=max(12, round(22 * DETAIL)), v_segments=max(8, round(16 * DETAIL)), radius=1.0)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < cut - 1e-4], context="VERTS")
    bmesh.ops.transform(bm, matrix=Matrix.Translation(center) @ frame @ Matrix.Diagonal((r[0], r[1], r[2], 1.0)), verts=bm.verts)
    return mark(paint(new_obj("lid", bm, True), pal, bone), False)


def human_face(spec, fc):
    """Big glossy eyes under expressive lids with a lash line, thick brows, nose, cheeks, and a grin with teeth."""
    ex = FACES[spec.get("face", "grin")]
    p = []
    for sx in (-1, 1):
        x, z = sx * 0.112, 0.022
        loc, n = fc.hit(x, z)
        fr = fc.frame(n, 0.0)
        c = loc - n * 0.012
        ax = Vector((fr[0][0], fr[1][0], fr[2][0]))
        az = Vector((fr[0][2], fr[1][2], fr[2][2]))
        p.append(sphere(c, (0.072, 0.042, 0.09), PAL["white"], "eyes", 20, 14, mat=fr))
        ic = c + n * 0.031 - ax * sx * 0.006 - az * 0.006
        p.append(sphere(ic, (0.051, 0.013, 0.062), PAL["eyes"], "eyes", 18, 10, mat=fr))
        p.append(sphere(ic + n * 0.007, (0.027, 0.008, 0.034), PAL["dark"], "eyes", 12, 8, mat=fr))
        p.append(sphere(ic + n * 0.012 + ax * 0.018 + az * 0.024, (0.015, 0.005, 0.018), PAL["white"], "eyes", 8, 6, mat=fr))
        p.append(sphere(ic + n * 0.011 - ax * 0.016 - az * 0.026, (0.008, 0.004, 0.009), PAL["white"], "eyes", 6, 4, mat=fr))
        # eyelid + lash line; tilt rolls the lid about the eye's normal
        cut = 0.62 - ex["lid"] * 0.62
        roll = sx * ex["lid_tilt"]
        lfr = fc.frame(n, roll)
        lr = (0.081, 0.05, 0.098)
        p.append(lid_cap(c, lfr, lr, cut, PAL["skin"], "eyes"))
        rim = []
        rim_n = []
        rr = math.sqrt(max(0.0, 1 - cut * cut))
        for k in range(9):
            a = math.pi * (0.06 + 0.88 * k / 8)
            lp = Vector((math.cos(a) * rr * lr[0], math.sin(a) * rr * lr[1], cut * lr[2]))
            rim.append(c + (lfr @ lp.to_4d()).to_3d())
            rim_n.append((lfr @ Vector((0, 0, 1, 0))).to_3d())
        p.append(tube(rim, 0.0085 if not spec.get("lashes") else 0.011, PAL["dark"], "eyes", 8, flat=0.6, normals=rim_n))
        if spec.get("lashes"):
            # a little flick at the outer corner
            o = rim[0] if sx > 0 else rim[-1]
            o2 = o + ax * sx * 0.03 + az * 0.018
            p.append(capsule(o, o2, 0.007, PAL["dark"], "eyes", 8, 5))
        # brows: thick arcs, inner/outer height from the expression (Cinder raises one)
        bi, bo = ex["brow"]
        up = 0.03 if (spec.get("brow_up") and sx > 0) else 0.0
        pts = []
        for k in range(6):
            u = k / 5
            bx = sx * (0.05 + 0.13 * u)
            bz = 0.143 + up + bi * (1 - u) + bo * u + 0.016 * math.sin(math.pi * u)
            pts.append((bx, bz))
        p.append(fc.line(pts, 0.023, PAL["hair"], 0.013, flat=0.48))
        # cheeks and freckles
        p.append(fc.blob(sx * 0.19, -0.065, (0.055, 0.012, 0.034), PAL["blush"], 0.002))
        if spec.get("freckles"):
            for fx, fz in ((0.15, -0.035), (0.185, -0.025), (0.17, -0.055), (0.205, -0.05)):
                p.append(fc.blob(sx * fx, fz, (0.008, 0.004, 0.008), PAL["hair"], 0.002, segs=6, rings=4))
    # nose: a soft button with a highlight-catching tip
    p.append(fc.blob(0.0, -0.038, (0.034, 0.03, 0.028), PAL["skin"], 0.006, segs=14, rings=9))
    # mouth: corners lift into a grin; tilt makes a lopsided smirk; teeth along the top, tongue below
    w, h, lift_c, tilt = ex["mouth"]
    ztop = -0.098

    def top(x):
        return ztop + lift_c * h * (x / w) ** 2 * 0.5 + tilt * x

    def bot(x):
        return top(x) - h * math.sqrt(max(0.0, 1 - (x / w) ** 2))

    def mouth_shape(u, v, a=0.0, b=1.0):
        x = -w * math.cos(math.pi * v)
        return x, top(x) + (bot(x) - top(x)) * (a + (b - a) * u)

    p.append(fc.patch(lambda u, v: mouth_shape(u, v), PAL["mouth"], 0.003, bone="mouth"))
    p.append(fc.patch(lambda u, v: mouth_shape(u, v, 0.0, ex["teeth"]), PAL["white"], 0.0045, rows=3, bone="mouth"))
    if ex["tongue"]:
        tw = w * 0.5

        def tongue(u, v):
            x = -tw * math.cos(math.pi * v)
            zb = bot(0.0) + 0.006
            zt = zb + h * 0.42 * math.sqrt(max(0.0, 1 - (x / tw) ** 2))
            return x, zt + (zb - zt) * u
        p.append(fc.patch(tongue, PAL["blush"], 0.0045, rows=4, cols=10, bone="mouth"))
    if spec.get("fangs"):
        for sx in (-1, 1):
            fx = sx * w * 0.45
            p.append(fc.patch(lambda u, v, fx=fx: (fx + (v - 0.5) * 0.024 * (1 - u), top(fx) - 0.004 - u * 0.022), PAL["white"], 0.0055, rows=3, cols=4, bone="mouth"))
    # a crease at each mouth corner sells the smile
    for sx in (-1, 1):
        cx = sx * w
        cz = top(cx)
        p.append(fc.line([(cx - sx * 0.004, cz + 0.004), (cx + sx * 0.012, cz + 0.014)], 0.005, PAL["mouth"], 0.003, flat=0.6, bone="mouth"))
    # surprised "O" mouth on its own bone: the game shows it (and hides the grin) on a crash or a stumble
    def o_shape(u, v):
        a = math.tau * v
        rr = 0.038 * (1 - u)
        return math.cos(a) * rr * 0.85, -0.118 + math.sin(a) * rr * 1.15
    p.append(fc.patch(o_shape, PAL["mouth"], 0.005, rows=5, cols=18, bone="mouth_o"))
    p.append(fc.patch(lambda u, v: (math.cos(math.tau * v) * 0.018 * (1 - u), -0.135 + math.sin(math.tau * v) * 0.01 * (1 - u)), PAL["blush"], 0.0065, rows=3, cols=12, bone="mouth_o"))
    return p


def led_face(fc_center):
    """Volt's visor face: glowing happy-arc eyes and a smile, drawn as light tubes."""
    hc = HEAD_C
    p = []
    fy = 0.262
    for sx in (-1, 1):
        pts = []
        for k in range(7):
            a = math.pi * k / 6
            pts.append(hc + Vector((sx * 0.105 + math.cos(a) * 0.055, fy, 0.02 + math.sin(a) * 0.045)))
        p.append(tube(pts, 0.014, PAL["eyes"], "eyes", 8, flat=0.5, normals=[(0, 1, 0)] * 7))
    pts = []
    for k in range(9):
        a = math.pi * (1.15 + 0.7 * k / 8)
        pts.append(hc + Vector((math.cos(a) * 0.09, fy, -0.04 + math.sin(a) * 0.06)))
    p.append(tube(pts, 0.012, PAL["eyes"], "mouth", 8, flat=0.5, normals=[(0, 1, 0)] * 9))
    ring = [hc + Vector((math.cos(math.tau * k / 12) * 0.032, fy, -0.085 + math.sin(math.tau * k / 12) * 0.04)) for k in range(13)]
    p.append(tube(ring, 0.011, PAL["eyes"], "mouth_o", 8, flat=0.5, normals=[(0, 1, 0)] * 13, caps=False))
    for sx in (-1, 1):
        p.append(sphere(hc + Vector((sx * 0.17, fy, -0.07)), (0.03, 0.008, 0.018), PAL["blush"], "head", 10, 6))
    return p


def head_parts(spec):
    parts = []
    robot = spec.get("robot", False)
    hc = HEAD_C
    if robot:
        parts.append(box(hc, (0.58, 0.5, 0.5), PAL["top"], "head", bevel=0.1))
        parts.append(box(hc + Vector((0, 0.235, -0.005)), (0.48, 0.04, 0.36), PAL["dark"], "head", bevel=0.06))
        parts += led_face(hc)
        for sx in (-1, 1):
            parts.append(cyl(hc + Vector((sx * 0.3, 0, 0)), 0.085, 0.085, 0.07, PAL["metal"], "head", 18, Matrix.Rotation(math.pi / 2, 4, "Y")))
            parts.append(cyl(hc + Vector((sx * 0.34, 0, 0)), 0.05, 0.05, 0.03, PAL["acc"], "head", 14, Matrix.Rotation(math.pi / 2, 4, "Y")))
        parts += hat_parts(spec)
        return parts
    fc = Face()
    parts.append(fc.mesh)
    for sx in (-1, 1):
        parts.append(sphere(hc + Vector((sx * 0.305, -0.01, -0.01)), (0.05, 0.065, 0.08), PAL["skin"], "head", 12, 8))
        parts.append(sphere(hc + Vector((sx * 0.335, 0.0, -0.01)), (0.018, 0.035, 0.05), PAL["blush"], "head", 8, 6))
    parts += human_face(spec, fc)
    parts += hair_parts(spec)
    parts += hat_parts(spec)
    return parts


def hair_parts(spec):
    hc = HEAD_C
    style = spec.get("hair", "short")
    p = []
    if style == "none":
        return p
    if style == "fluff":
        for k in range(12):
            a = k / 12 * math.tau
            p.append(sphere(hc + Vector((math.cos(a) * 0.24, math.sin(a) * 0.2 - 0.06, 0.15 + 0.05 * math.sin(2 * a))), (0.13, 0.13, 0.12), PAL["hair"], "head", 14, 9))
        for sx in (-1, 1):
            p.append(sphere(hc + Vector((sx * 0.3, -0.02, 0.03)), (0.1, 0.11, 0.12), PAL["hair"], "head", 12, 8))
        return p
    # skull cap set back and up so the whole face shows, then a fringe of locks along the hairline
    p.append(sphere(hc + Vector((0, -0.06, 0.08)), (0.332, 0.305, 0.3), PAL["hair"], "head", 34, 20))
    if style != "spiky":
        for k in range(6):
            x = -0.2 + k * 0.08
            p.append(sphere(hc + Vector((x, 0.2 - abs(x) * 0.25, 0.215 - abs(x) * 0.22)), (0.075, 0.06, 0.065), PAL["hair"], "head", 12, 8,
                            mat=Matrix.Rotation(-x * 1.5, 4, "Y")))
    if style == "ponytail":
        p.append(cyl(hc + Vector((0, -0.31, 0.17)), 0.06, 0.06, 0.05, PAL["acc"], "head", 14, Matrix.Rotation(math.pi / 2 - 0.5, 4, "X")))
        p.append(capsule(hc + Vector((0, -0.34, 0.14)), hc + Vector((0, -0.42, -0.12)), 0.085, PAL["hair"], "tail"))
        p.append(sphere(hc + Vector((0, -0.42, -0.24)), (0.065, 0.065, 0.09), PAL["hair"], "tail", 12, 8))
    elif style == "braid":
        for k in range(6):
            p.append(sphere(hc + Vector((0, -0.31 - k * 0.012, -0.02 - k * 0.085)), (0.072 - k * 0.005, 0.066, 0.06), PAL["hair"], "tail", 12, 8))
        p.append(cyl(hc + Vector((0, -0.38, -0.54)), 0.04, 0.04, 0.04, PAL["acc"], "tail", 12))
        p.append(sphere(hc + Vector((0, -0.38, -0.6)), (0.045, 0.045, 0.05), PAL["hair"], "tail", 10, 6))
    elif style == "bob":
        for sx in (-1, 1):
            p.append(sphere(hc + Vector((sx * 0.26, -0.04, -0.06)), (0.1, 0.22, 0.21), PAL["hair"], "head", 14, 9))
        p.append(sphere(hc + Vector((0, -0.17, -0.06)), (0.29, 0.14, 0.23), PAL["hair"], "head", 16, 9))
    elif style == "curly":
        for k in range(12):
            a = k / 12 * math.tau
            p.append(sphere(hc + Vector((math.cos(a) * 0.27, math.sin(a) * 0.23 - 0.05, 0.17 + 0.05 * math.sin(3 * a))), (0.1, 0.1, 0.1), PAL["hair"], "head", 12, 8))
        p.append(sphere(hc + Vector((0, -0.05, 0.33)), (0.14, 0.14, 0.1), PAL["hair"], "head", 12, 8))
    elif style == "spiky":
        for k in range(9):
            x = -0.2 + k * 0.05
            tilt = Matrix.Rotation(-0.5 + (k % 3) * 0.25, 4, "X") @ Matrix.Rotation(-x * 1.6, 4, "Y")
            p.append(cyl(hc + Vector((x, -0.02 + (k % 2) * 0.09 - 0.04, 0.33 - abs(x) * 0.3)), 0.07, 0.004, 0.24, PAL["hair"], "head", 8, tilt, smooth=False))
    elif style == "short":
        for sx in (-1, 1):
            p.append(sphere(hc + Vector((sx * 0.27, 0.0, 0.08)), (0.07, 0.11, 0.1), PAL["hair"], "head", 10, 7))
    return p


def hat_parts(spec):
    hc = HEAD_C
    hat = spec.get("hat", "")
    p = []
    if hat in ("goggles", "welder"):
        p.append(cyl(hc + Vector((0, -0.04, 0.2)), 0.335, 0.33, 0.06, PAL["dark"], "head", 32, Matrix.Rotation(-0.12, 4, "X"), caps=False))
        for sx in (-1, 1):
            rot = Matrix.Rotation(math.pi / 2 - 0.55, 4, "X")
            rim = PAL["metal"] if hat == "goggles" else PAL["dark"]
            p.append(cyl(hc + Vector((sx * 0.11, 0.245, 0.25)), 0.095, 0.09, 0.08, rim, "head", 24, rot))
            p.append(sphere(hc + Vector((sx * 0.11, 0.282, 0.272)), (0.075, 0.075, 0.03), PAL["acc"], "head", 16, 8, mat=rot))
    elif hat == "bucket":
        p.append(cyl(hc + Vector((0, -0.03, 0.27)), 0.325, 0.285, 0.22, PAL["hat"], "head", 32))
        p.append(cyl(hc + Vector((0, -0.03, 0.17)), 0.45, 0.41, 0.04, PAL["hat"], "head", 36, Matrix.Rotation(0.06, 4, "X")))
        p.append(cyl(hc + Vector((0, -0.03, 0.22)), 0.33, 0.33, 0.05, PAL["dark"], "head", 32, caps=False))
    elif hat == "propeller":
        p.append(sphere(hc + Vector((0, -0.02, 0.16)), (0.335, 0.325, 0.22), PAL["hat"], "head", 28, 14))
        p.append(box(hc + Vector((0, 0.28, 0.13)), (0.36, 0.2, 0.035), PAL["acc"], "head", bevel=0.015, rot=Matrix.Rotation(-0.12, 4, "X")))
        p.append(cyl(hc + Vector((0, 0, 0.4)), 0.025, 0.025, 0.12, PAL["metal"], "head", 10))
        p.append(box(Vector((0, 0, 2.03)), (0.6, 0.075, 0.02), PAL["top2"], "prop", bevel=0.008, rot=Matrix.Rotation(0.15, 4, "X")))
        p.append(box(Vector((0, 0, 2.032)), (0.075, 0.6, 0.02), PAL["acc"], "prop", bevel=0.008, rot=Matrix.Rotation(-0.15, 4, "Y")))
        p.append(sphere(Vector((0, 0, 2.045)), (0.035, 0.035, 0.03), PAL["metal"], "prop", 10, 6))
    elif hat == "hood":
        p.append(sphere(hc + Vector((0, -0.09, 0.05)), (0.36, 0.33, 0.35), PAL["top"], "head", 28, 16))
        p.append(cyl(hc + Vector((0, 0.13, 0.02)), 0.305, 0.3, 0.07, PAL["top2"], "head", 28, Matrix.Rotation(math.pi / 2 - 0.2, 4, "X"), caps=False))
        p.append(sphere(hc + Vector((0, -0.4, -0.12)), (0.17, 0.08, 0.14), PAL["top"], "head", 14, 8))
    elif hat == "antenna":
        p.append(cyl(hc + Vector((0, 0, 0.36)), 0.018, 0.012, 0.26, PAL["metal"], "head", 8))
        p.append(sphere(hc + Vector((0, 0, 0.5)), (0.055, 0.055, 0.055), PAL["eyes"], "head", 12, 8))
    elif hat == "beanie":
        p.append(sphere(hc + Vector((0, -0.04, 0.17)), (0.33, 0.31, 0.24), PAL["acc"], "head", 24, 12))
        p.append(cyl(hc + Vector((0, -0.04, 0.13)), 0.335, 0.33, 0.1, PAL["acc"], "head", 28))
        for k in range(6):
            a = k / 6 * math.tau
            p.append(box(hc + Vector((math.sin(a) * 0.338, -0.04 + math.cos(a) * 0.318, 0.13)), (0.02, 0.02, 0.1), PAL["white"], "head", rot=Matrix.Rotation(-a, 4, "Z")))
        p.append(sphere(hc + Vector((0, -0.04, 0.43)), (0.085, 0.085, 0.08), PAL["white"], "head", 14, 8))
    elif hat == "fishbowl":
        # diving collar ring (the bowl itself is left out so the face stays readable)
        p.append(cyl(Vector((0, 0, 1.31)), 0.2, 0.2, 0.07, PAL["metal"], "chest", 28))
        for k in range(6):
            a = k / 6 * math.tau
            p.append(sphere(Vector((math.sin(a) * 0.2, math.cos(a) * 0.2, 1.31)), (0.025, 0.025, 0.025), PAL["acc"], "chest", 8, 5))
    if spec.get("extra") == "headphones":
        band = [hc + Vector((math.cos(a) * 0.345, -0.02, 0.0 + math.sin(a) * 0.37)) for a in [math.pi * k / 12 for k in range(13)]]
        p.append(tube(band, 0.026, PAL["dark"], "head", 10, flat=0.55, normals=[(math.cos(math.pi * k / 12), 0, math.sin(math.pi * k / 12)) for k in range(13)]))
        for sx in (-1, 1):
            p.append(cyl(hc + Vector((sx * 0.31, -0.01, -0.01)), 0.11, 0.1, 0.09, PAL["acc"], "head", 24, Matrix.Rotation(sx * math.pi / 2, 4, "Y")))
            p.append(cyl(hc + Vector((sx * 0.36, -0.01, -0.01)), 0.07, 0.07, 0.02, PAL["white"], "head", 18, Matrix.Rotation(sx * math.pi / 2, 4, "Y")))
    return p


# ------------------------------------------------------------------ hands, shoes, back items

def limb_parts(spec):
    p = []
    furry = spec.get("furry", False)
    for side, sx in (("L", -1), ("R", 1)):
        d = mirror(ARM_DIR, sx)
        wr = mirror(WR, sx)
        hand = PAL["acc"] if spec.get("glow_hands") else (PAL["top"] if spec.get("robot") or furry else PAL["skin"])
        rot = along(wr, wr + d)
        p.append(sphere(wr + d * 0.07, (0.075, 0.068, 0.088), hand, "forearm_" + side, 16, 10, mat=rot))
        # thumb pointing forward
        p.append(capsule(wr + d * 0.04 + Vector((0, 0.045, 0)), wr + d * 0.075 + Vector((-sx * 0.01, 0.085, 0)), 0.026, hand, "forearm_" + side, 10, 6))
        if not spec.get("robot") and not furry:
            p.append(cyl(wr - d * 0.005, 0.078, 0.078, 0.05, PAL["top2"], "forearm_" + side, 18, rot))   # cuff / wristband
        if not spec.get("robot") and not furry:
            el = mirror(EL, sx)
            p.append(cyl(el + d * 0.012, 0.096, 0.092, 0.055, PAL["top"], "upperarm_" + side, 20, along(el, el + d)))
        an = mirror(AN, sx)
        if not spec.get("robot") and not furry and not spec.get("flippers"):
            p.append(cyl(an + Vector((0, 0.0, 0.17)), 0.1, 0.098, 0.05, PAL["bottom"], "shin_" + side, 18))
        if spec.get("flippers"):
            p.append(box(an + Vector((0, 0.17, -0.075)), (0.2, 0.46, 0.04), PAL["shoe"], "shin_" + side, bevel=0.018))
            p.append(sphere(an + Vector((0, 0.03, -0.02)), (0.1, 0.13, 0.08), PAL["shoe2"], "shin_" + side, 14, 8))
        else:
            # chunky sneaker: upper, toe cap, thick sole, laces, collar
            p.append(sphere(an + Vector((0, 0.06, -0.025)), (0.105, 0.175, 0.085), PAL["shoe"], "shin_" + side, 22, 12))
            p.append(sphere(an + Vector((0, 0.15, -0.045)), (0.09, 0.09, 0.06), PAL["shoe"], "shin_" + side, 14, 8))
            p.append(cyl(an + Vector((0, 0.06, -0.09)), 0.1, 0.1, 0.045, PAL["shoe2"], "shin_" + side, 24,
                         Matrix.Diagonal((1.05, 1.85, 1.0, 1.0))))
            for k in range(3):
                p.append(box(an + Vector((0, 0.05 + k * 0.045, 0.045 - k * 0.012)), (0.11, 0.018, 0.016), PAL["shoe2"], "shin_" + side,
                             rot=Matrix.Rotation(-0.5, 4, "X")))
            p.append(cyl(an + Vector((0, -0.005, 0.045)), 0.088, 0.084, 0.05, PAL["shoe2"], "shin_" + side, 18))
        # sock band
        if not spec.get("robot") and not furry:
            p.append(cyl(an + Vector((0, 0, 0.1)), 0.082, 0.08, 0.05, PAL["white"], "shin_" + side, 14, caps=False))
    # back item (back = -Y), weighted to the chest
    e = spec.get("extra", "")
    ch = Vector((0, 0, 1.05))
    if e == "satchel":
        p.append(box(ch + Vector((0.05, -0.235, -0.04)), (0.4, 0.16, 0.32), PAL["bag"], "chest", bevel=0.055))
        p.append(box(ch + Vector((0.05, -0.32, 0.04)), (0.41, 0.03, 0.17), PAL["bag"], "chest", bevel=0.012, rot=Matrix.Rotation(0.08, 4, "X")))
        p.append(box(ch + Vector((0.05, -0.335, -0.02)), (0.08, 0.02, 0.06), PAL["acc"], "chest", bevel=0.01))
        p.append(box(ch + Vector((0.05, -0.3, -0.13)), (0.34, 0.02, 0.025), PAL["acc"], "chest"))
        # strap: front-right hip, across the chest, over the left shoulder, down the back to the bag
        path, nrm = [], []
        for k in range(8):
            u = k / 7
            x = 0.21 - 0.39 * u
            z = 0.88 + 0.4 * u
            ry = 0.185 if z > 0.95 else 0.175
            y = ry * math.sqrt(max(0.0, 1 - (x / 0.262) ** 2)) + 0.014
            path.append((x, y, z))
            nrm.append((x * 0.6, y, 0.0))
        path += [(-0.17, 0.02, 1.36), (-0.15, -0.14, 1.31), (-0.08, -0.22, 1.16)]
        nrm += [(0, 0, 1), (-0.3, -1, 0.4), (0, -1, 0)]
        p.append(tube(path, 0.032, PAL["bag"], "chest", 10, flat=0.28, normals=nrm))
    elif e in ("backpack", "tank", "screen", "headphones"):
        col = PAL["metal"] if e == "tank" else PAL["bag"]
        if e == "tank":
            for sx in (-1, 1):
                p.append(capsule(Vector((sx * 0.09, -0.27, 0.86)), Vector((sx * 0.09, -0.27, 1.22)), 0.1, col, "chest"))
            p.append(cyl(Vector((0, -0.27, 1.38)), 0.03, 0.03, 0.1, PAL["dark"], "chest", 10))
        else:
            p.append(box(ch + Vector((0, -0.245, 0.01)), (0.38, 0.18, 0.44), col, "chest", bevel=0.075))
            p.append(box(ch + Vector((0, -0.345, -0.09)), (0.28, 0.05, 0.16), PAL["acc"], "chest", bevel=0.025))
            p.append(box(ch + Vector((0, -0.34, 0.13)), (0.3, 0.02, 0.03), PAL["acc"], "chest"))
        for sx in (-1, 1):
            p.append(box(Vector((sx * 0.13, 0.12, 1.12)), (0.05, 0.12, 0.3), col if e != "tank" else PAL["dark"], "chest", bevel=0.01, rot=Matrix.Rotation(-0.15, 4, "X")))
        if e == "screen":
            p.append(box(ch + Vector((0, -0.34, 0.06)), (0.24, 0.015, 0.18), PAL["eyes"], "chest", bevel=0.01))
    elif e == "umbrella":
        p.append(box(ch + Vector((0, -0.235, 0.0)), (0.34, 0.14, 0.4), PAL["bag"], "chest", bevel=0.06))
        # a rolled umbrella strapped diagonally across the backpack: J handle low, closed canopy high
        a, b = Vector((-0.2, -0.33, 0.8)), Vector((0.24, -0.33, 1.42))
        d = (b - a).normalized()
        p.append(cyl((a + b) / 2, 0.016, 0.016, (b - a).length, PAL["dark"], "chest", 8, along(a, b)))
        c0 = a + d * 0.3
        p.append(cyl(c0 + d * 0.22, 0.075, 0.012, 0.44, PAL["acc"], "chest", 10, along(a, b), smooth=False))
        p.append(cyl(c0 + d * 0.02, 0.07, 0.075, 0.05, PAL["acc"], "chest", 10, along(a, b)))
        hook = [a + Vector((0, -0.005, 0)) - d * 0.0]
        for k in range(1, 6):
            t = math.pi * k / 5
            hook.append(a - d * (0.04 * math.sin(t)) + Vector((0.045 * (1 - math.cos(t)), 0, 0)).cross(Vector((0, 1, 0))).normalized() * 0.0
                        + (Vector((d.z, 0, -d.x)) * (0.05 * (1 - math.cos(t)))) - d * 0.05 * math.sin(t))
        p.append(tube(hook, 0.018, PAL["dark"], "chest", 8))
        for t in (0.35, 0.65):
            m = ch + Vector((0, -0.31, -0.1 + t * 0.4))
            p.append(box(m, (0.36, 0.02, 0.03), PAL["top2"], "chest"))
    elif e == "scarf":
        p.append(cyl(Vector((0, 0.0, 1.3)), 0.215, 0.19, 0.12, PAL["acc"], "chest", 24))
        p.append(box(Vector((0.11, 0.17, 1.14)), (0.11, 0.04, 0.3), PAL["acc"], "chest", bevel=0.02, rot=Matrix.Rotation(-0.15, 4, "Y")))
        for k in range(3):
            p.append(box(Vector((0.11 + (k - 1) * 0.035, 0.175, 0.97)), (0.018, 0.02, 0.06), PAL["white"], "chest"))
    elif e == "apron":
        # a leather apron that wraps the front of the torso, with a bib, a pocket and neck straps
        bm = bmesh.new()
        grid = []
        rows, cols = 10, 12
        for i in range(rows + 1):
            z = 0.62 + 0.62 * i / rows
            half = 0.2 if z < 1.02 else 0.2 - (z - 1.02) * 0.45
            row = []
            for j in range(cols + 1):
                x = -half + 2 * half * j / cols
                rx, ry = (0.262, 0.2) if z > 0.95 else (0.25, 0.192)
                y = ry * math.sqrt(max(0.0, 1 - (x / rx) ** 2)) + 0.016 + max(0.0, 0.86 - z) * 0.12
                row.append(bm.verts.new((x, y, z)))
            grid.append(row)
        for i in range(rows):
            for j in range(cols):
                bm.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if sum(f.normal.y for f in bm.faces) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        apron = new_obj("apron", bm, True)
        sol = apron.modifiers.new("thick", "SOLIDIFY")
        sol.thickness = 0.012
        sol.offset = -1
        apply_mods(apron)
        p.append(paint(apron, PAL["top2"], "chest"))
        p.append(box(Vector((0, 0.225, 0.8)), (0.2, 0.02, 0.1), PAL["bag"], "chest", bevel=0.012))
        for sx in (-1, 1):
            p.append(tube([(sx * 0.11, 0.2, 1.22), (sx * 0.12, 0.1, 1.32), (sx * 0.08, -0.06, 1.33)], 0.012, PAL["bag"], "chest", 8))
        p.append(box(ch + Vector((0, -0.23, 0.0)), (0.32, 0.13, 0.32), PAL["bag"], "chest", bevel=0.05))
    # jacket details on the front: zip, pocket patch, belt
    if not spec.get("robot") and not furry:
        if e != "apron":
            p.append(box(Vector((0, 0.18, 1.06)), (0.022, 0.03, 0.34), PAL["top2"], "chest"))
        p.append(cyl(Vector((0, 0.0, 0.85)), 0.232, 0.232, 0.06, PAL["dark"], "hips", 28))
        p.append(box(Vector((0, 0.23, 0.85)), (0.08, 0.02, 0.055), PAL["metal"], "hips", bevel=0.008))
    elif spec.get("robot"):
        p.append(box(Vector((0, 0.17, 1.08)), (0.3, 0.04, 0.22), PAL["dark"], "chest", bevel=0.03))
        for k in range(3):
            p.append(box(Vector((-0.08 + k * 0.08, 0.192, 1.08)), (0.05, 0.01, 0.05), PAL["eyes"], "chest", bevel=0.01))
        p.append(cyl(Vector((0, 0.0, 0.85)), 0.235, 0.235, 0.07, PAL["dark"], "hips", 28))
    elif furry:
        rng = random.Random(7)
        for k in range(10):
            a = rng.uniform(-0.9, 0.9) + (math.pi if k % 2 else 0)
            z = rng.uniform(0.85, 1.2)
            p.append(sphere(Vector((math.sin(a) * 0.24, math.cos(a) * 0.17, z)), (0.07, 0.07, 0.07), PAL["top"], "chest", 10, 7))
        p.append(sphere(Vector((0, 0.15, 1.0)), (0.17, 0.06, 0.2), PAL["skin"], "chest", 16, 10))
    return p


# ------------------------------------------------------------------ rig

def bones():
    b = [
        # name, head, tail, parent
        ("hips", (0, 0, 0.74), (0, 0, 0.82), None),
        ("chest", (0, 0, 0.82), (0, 0, 1.3), "hips"),
        ("head", (0, 0, 1.32), (0, 0, 1.75), "chest"),
        ("eyes", (0, 0.26, 1.58), (0, 0.33, 1.58), "head"),
        ("tail", (0, -0.33, 1.72), (0, -0.4, 1.3), "head"),
        ("prop", (0, 0, 1.98), (0, 0, 2.08), "head"),
        # expression bones: scaled to swap the grin and the "O" mouth (origins inside the head, so a collapsed shape hides)
        ("mouth", (0, 0.2, 1.44), (0, 0.27, 1.44), "head"),
        ("mouth_o", (0, 0.2, 1.44), (0, 0.27, 1.44), "head"),
    ]
    for side, sx in (("L", -1), ("R", 1)):
        b += [
            ("upperarm_" + side, mirror(SH, sx), mirror(EL, sx), "chest"),
            ("forearm_" + side, mirror(EL, sx), mirror(WR + ARM_DIR * 0.08, sx), "upperarm_" + side),
            ("thigh_" + side, mirror(HIP, sx), mirror(KN, sx), "hips"),
            ("shin_" + side, mirror(KN, sx), mirror(AN, sx), "thigh_" + side),
        ]
    return b


DEFORM_AUTO = {"hips", "chest", "upperarm_L", "upperarm_R", "forearm_L", "forearm_R", "thigh_L", "thigh_R", "shin_L", "shin_R"}


def armature():
    arm = bpy.data.armatures.new("rig")
    ob = bpy.data.objects.new("rig", arm)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    eb = {}
    for name, h, t, parent in bones():
        b = arm.edit_bones.new(name)
        b.head = Vector(h)
        b.tail = Vector(t)
        b.roll = 0.0
        if parent:
            b.parent = eb[parent]
            b.use_connect = False
        b.use_deform = True
        eb[name] = b
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob


def cull_hidden(mesh_ob):
    """Delete faces buried inside other closed parts (head under a hat, neck inside the head, hidden eyeball backs...).
    A vertex is buried when rays along its normal (and two tilted ones) first leave through the back of another
    closed part. Faces whose vertices are all buried go. Returns the number of faces removed."""
    me = mesh_ob.data
    part = [0] * len(me.polygons)
    me.attributes["part"].data.foreach_get("value", part)
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    tree = BVHTree.FromBMesh(bm)
    vpart = {}
    for f in bm.faces:
        for v in f.verts:
            vpart.setdefault(v.index, set()).add(part[f.index])

    def inside(o, d, own):
        for _ in range(6):
            loc, nrm, idx, dist = tree.ray_cast(o, d, 1.5)
            if loc is None:
                return False
            if part[idx] in own:
                o = loc + d * 1e-4
                continue
            return part[idx] > 0 and nrm.dot(d) > 0
        return False

    buried = [False] * len(bm.verts)
    for v in bm.verts:
        n = v.normal
        if n.length < 0.5:
            continue
        own = vpart.get(v.index, set())
        t = n.orthogonal().normalized()
        dirs = [n, (n + t * 0.6).normalized(), (n - t * 0.6).normalized()]
        o = v.co + n * 1e-4
        buried[v.index] = all(inside(o, d, own) for d in dirs)
    dead = [f for f in bm.faces if all(buried[v.index] for v in f.verts)]
    bmesh.ops.delete(bm, geom=dead, context="FACES_ONLY")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(me)
    bm.free()
    return len(dead)


def bake_ao(mesh_ob, rays=28, max_d=0.32):
    """Per-vertex ambient occlusion (self + ground plane) -> UV2.x. Rest pose."""
    me = mesh_ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    tree = BVHTree.FromBMesh(bm)
    rng = random.Random(11)
    dirs = []
    for i in range(rays):
        # cosine-weighted hemisphere samples around +Z (rotated per vertex)
        u, v = (i + 0.5) / rays, rng.random()
        r = math.sqrt(u)
        a = math.tau * (v + i * 0.618)
        dirs.append(Vector((r * math.cos(a), r * math.sin(a), math.sqrt(max(0.0, 1 - u)))))
    ao = []
    for vert in bm.verts:
        n = vert.normal
        q = Vector((0, 0, 1)).rotation_difference(n)
        o = vert.co + n * 0.003
        occ = 0.0
        for d0 in dirs:
            d = q @ d0
            hit = tree.ray_cast(o, d, max_d)
            dist = hit[3] if hit[0] is not None else None
            w = 1.0
            if d.z < -0.01:
                g = max(0.0, o.z) / -d.z
                if g < max_d and (dist is None or g < dist):
                    dist = g
                    w = 0.45          # the ground is soft-lit and the feet leave it while running
            if dist is not None:
                occ += (1.0 - (dist / max_d) ** 0.5 * 0.6) * w
        ao.append(max(0.42, 1.0 - occ / rays))
    bm.free()
    uv2 = me.uv_layers.new(name="AO")
    data = uv2.data
    for li, loop in enumerate(me.loops):
        data[li].uv = (ao[loop.vertex_index], 0.0)
    me.uv_layers.active_index = 0
    return sum(ao) / len(ao)


def build(cid):
    spec = CAST[cid]
    clear()
    rig = armature()
    body = body_mesh(spec)
    # auto-weight the body only (smooth joints), restricted to the limb/torso bones
    for name, *_ in bones():
        rig.data.bones[name].use_deform = name in DEFORM_AUTO
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    for name, *_ in bones():
        rig.data.bones[name].use_deform = True
    body.modifiers.clear()
    body.parent = None
    parts = head_parts(spec) + limb_parts(spec)
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    mesh = bpy.context.view_layer.objects.active
    mesh.name = cid
    culled = cull_hidden(mesh)
    print(f"crew: {cid} culled {culled} hidden faces")
    mean_ao = bake_ao(mesh)
    mat = bpy.data.materials.new("courier")
    mesh.data.materials.append(mat)
    mod = mesh.modifiers.new("rig", "ARMATURE")
    mod.object = rig
    mesh.parent = rig
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, cid + ".glb")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=False,
                              export_skins=True, export_animations=False, export_morph=False, export_yup=True,
                              export_materials="EXPORT", export_vertex_color="NONE")
    tris = sum(len(p.vertices) - 2 for p in mesh.data.polygons)
    print(f"crew: {cid} -> {os.path.relpath(path, ROOT)}  ({len(mesh.data.vertices)} verts, ~{tris} tris, mean AO {mean_ao:.2f})")
    return rig, mesh


# ------------------------------------------------------------------ preview (Blender render, for iterating on shapes)

PREVIEW_PAL = {
    "skin": "c98e6b", "hair": "2b1d1a", "top": "ff7a2f", "top2": "ffd166", "bottom": "27355e", "shoe": "f5f7fa",
    "shoe2": "2fc6c0", "bag": "8b5a2b", "acc": "2fc6c0", "eyes": "2b1d1a", "white": "fbfdff", "dark": "1d1f29",
    "blush": "ff8a8a", "hat": "f5f5f4", "metal": "b8c2cf", "mouth": "6e1f2b",
}


def cast_colors(cid):
    """Base-outfit colours of a courier, read from game/crew/cast.gd (preview only)."""
    import re
    src = open(os.path.join(ROOT, "game", "crew", "cast.gd")).read()
    ids = re.search(r'IDS: Array\[String\] = \[([^\]]*)\]', src).group(1)
    order = [x.strip().strip('"') for x in ids.split(",")]
    blocks = re.split(r"\n\t\t(?:\d+|_):\n", src)[1:]
    blk = blocks[order.index(cid)].split("outfits")[0]
    pal = dict(PREVIEW_PAL)
    for k, v in re.findall(r'(\w+) = Color\("([0-9a-fA-F]{6})"\)', blk):
        if k in pal:
            pal[k] = v
    spec = CAST[cid]
    pal["hat"] = {"bucket": "f5f5f4", "propeller": "3b82f6"}.get(spec.get("hat"), pal["acc"])
    if spec.get("robot"):
        pal["metal"] = "8f9bb0"
    return pal


def _hex(h):
    return [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]


def preview(rig, mesh, out_png, pose, cid="zia", views=("front", "back")):
    sc = bpy.context.scene
    colors = cast_colors(cid)
    img = bpy.data.images.new("pal", 4, 4)
    px = [0.0] * 64
    for k, i in PAL.items():
        x, y = i % 4, 3 - i // 4
        c = _hex(colors[k])
        px[(y * 4 + x) * 4:(y * 4 + x) * 4 + 4] = c + [1.0]
    img.pixels = px
    mat = mesh.data.materials[0]
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    uvn = nt.nodes.new("ShaderNodeUVMap")
    uvn.uv_map = "UVMap"
    nt.links.new(uvn.outputs[0], tex.inputs[0])
    aon = nt.nodes.new("ShaderNodeUVMap")
    aon.uv_map = "AO"
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(aon.outputs[0], sep.inputs[0])
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs[0].default_value = 1.0
    nt.links.new(tex.outputs[0], mul.inputs[6])
    nt.links.new(sep.outputs[0], mul.inputs[7])
    nt.links.new(mul.outputs[2], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.6
    for name, rot in pose.items():
        pb = rig.pose.bones[name]
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = rot
    world = bpy.data.worlds.new("w")
    sc.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.6, 0.85, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.8
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(50), 0, math.radians(30))
    sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 70
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = 600
    sc.render.resolution_y = 600
    sc.render.film_transparent = True
    for pos, tag in [((2.2, 4.6, 1.6), "front"), ((-2.6, -4.2, 1.7), "back")]:
        if tag not in views:
            continue
        cam.location = pos
        d = Vector((0, 0, 1.05)) - Vector(pos)
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = out_png.replace(".png", f"_{tag}.png")
        bpy.ops.render.render(write_still=True)


POSES = {
    "rest": {},
    "run": {"upperarm_L": (0.9, 0, 0.5), "upperarm_R": (-0.9, 0, -0.5), "forearm_L": (1.2, 0, 0), "forearm_R": (1.2, 0, 0),
            "thigh_L": (0.9, 0, 0), "thigh_R": (-0.6, 0, 0), "shin_L": (-1.0, 0, 0), "shin_R": (-1.5, 0, 0), "chest": (0.25, 0, 0)},
}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    prev_dir = None
    if "--preview" in argv:
        i = argv.index("--preview")
        prev_dir = argv[i + 1]
        argv = argv[:i] + argv[i + 2:]
    rest_only = "--rest-only" in argv
    argv = [a for a in argv if a != "--rest-only"]
    ids = argv or list(CAST.keys())
    for cid in ids:
        rig, mesh = build(cid)
        if prev_dir:
            for pname, pose in POSES.items():
                if rest_only and pname != "rest":
                    continue
                rig2, mesh2 = (rig, mesh) if pname == "rest" else build(cid)
                preview(rig2, mesh2, os.path.join(prev_dir, f"{cid}_{pname}.png"), pose, cid,
                        ("front",) if rest_only else ("front", "back"))

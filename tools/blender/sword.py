"""Builds the player's one-handed swords and exports them for Godot.

    blender -b --factory-startup -P tools/blender/sword.py -- <out_dir> shortsword
    blender -b --factory-startup -P tools/blender/sword.py -- <out_dir> longsword

Same conventions as dagger.py: the origin is the centre of the grip and the blade points along
Blender +Y, which is Godot's -Z (forward), so the sword points where the controller points.
The game reads the blade from two markers in the .tscn wrapper (BladeBase and Tip), so the
numbers printed at the end ("blade_base", "tip") are what those markers should be set to.

Original designs, in the dagger's family: a fullered blade, a blackened crossguard, a leather
grip and a System-blue gem in the pommel.
  shortsword  Iron Shortsword: a short, broad, dull-iron blade with a straight guard.
  longsword   Knight's Longsword: a long, narrow steel blade, a longer grip, down-swept quillons
              and a glowing System-blue line along the fuller.
"""

import math
import os
import sys

import bpy
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import V, activate, apply_modifiers, args, assign, export_glb, join, pbr, render_views, reset_scene, setup_render  # noqa: E402

OUT_DIR, VARIANT = args()

SPECS = {
    "shortsword": {
        "name": "iron_shortsword",
        "grip_half": 0.05,
        "blade_len": 0.5,
        "half_width": 0.024,
        "thickness": 0.0055,
        "taper": 0.25,
        "tip_frac": 0.2,
        "guard_half": 0.075,
        "quillon_drop": 0.0,
        "steel": (0.36, 0.36, 0.37),
        "steel_rough": 0.55,
        "leather": (0.06, 0.035, 0.02),
        "inlay": False,
    },
    "longsword": {
        "name": "knight_longsword",
        "grip_half": 0.07,
        "blade_len": 0.8,
        "half_width": 0.021,
        "thickness": 0.0052,
        "taper": 0.35,
        "tip_frac": 0.16,
        "guard_half": 0.1,
        "quillon_drop": 0.016,
        "steel": (0.55, 0.56, 0.58),
        "steel_rough": 0.38,
        "leather": (0.025, 0.04, 0.07),
        "inlay": True,
    },
}
if VARIANT not in SPECS:
    VARIANT = "shortsword"
S = SPECS[VARIANT]
NAME = S["name"]
GRIP_HALF = S["grip_half"]
GUARD_Y = GRIP_HALF + 0.009
BLADE_START = GRIP_HALF + 0.018
BLADE_LEN = S["blade_len"]


def smooth_by_angle(obj, degrees):
    activate(obj)
    try:
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(degrees))
    except Exception:
        bpy.ops.object.shade_flat()


def half_width(s):
    """Blade half-width at fraction s of its length: straight taper, then a curved point."""
    w_body = S["half_width"] * (1.0 - S["taper"] * min(s, 1.0 - S["tip_frac"]))
    if s < 1.0 - S["tip_frac"]:
        return w_body
    return w_body * math.sqrt(max(0.0, (1.0 - s) / S["tip_frac"]))


def thickness(s):
    return S["thickness"] * (1.0 - 0.5 * s)


def fuller(s):
    """1 where the fuller (the groove down the middle) is full depth, fading to 0 before the point."""
    end = 1.0 - S["tip_frac"] - 0.08
    return 1.0 if s < end else max(0.0, 1.0 - (s - end) / 0.1)


def build_blade():
    bm = bmesh.new()
    sections = 40
    rings = []
    for i in range(sections):
        s = i / sections
        y = BLADE_START + s * BLADE_LEN
        w = half_width(s)
        t = thickness(s)
        f = fuller(s)
        ridge = t * (1.0 - 0.45 * f)
        side = t * (0.65 + 0.2 * f)
        prof = [(-w, 0.0), (-0.35 * w, side), (0.0, ridge), (0.35 * w, side),
                (w, 0.0), (0.35 * w, -side), (0.0, -ridge), (-0.35 * w, -side)]
        rings.append([bm.verts.new((x, y, z)) for x, z in prof])
    tip = bm.verts.new((0.0, BLADE_START + BLADE_LEN, 0.0))
    n = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    for k in range(n):
        bm.faces.new((rings[-1][k], rings[-1][(k + 1) % n], tip))
    bm.faces.new(list(reversed(rings[0])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("Blade")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("Blade", me)
    bpy.context.collection.objects.link(obj)
    smooth_by_angle(obj, 30)
    assign(obj, pbr(NAME + "_steel", S["steel"], 0.85, S["steel_rough"]))
    return obj


def build_inlay():
    """A thin glowing strip that sits just above the fuller on both faces of the blade."""
    bm = bmesh.new()
    steps = 24
    end = 1.0 - S["tip_frac"] - 0.12
    for face in (1.0, -1.0):
        rows = []
        for i in range(steps + 1):
            s = 0.04 + (end - 0.04) * i / steps
            y = BLADE_START + s * BLADE_LEN
            z = face * (thickness(s) * (1.0 - 0.45 * fuller(s)) + 0.0004)
            hw = 0.0018
            rows.append((bm.verts.new((-hw, y, z)), bm.verts.new((hw, y, z))))
        for (a0, a1), (b0, b1) in zip(rows, rows[1:]):
            quad = (a0, a1, b1, b0) if face > 0 else (a0, b0, b1, a1)
            bm.faces.new(quad)
    me = bpy.data.meshes.new("Inlay")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("Inlay", me)
    bpy.context.collection.objects.link(obj)
    assign(obj, pbr(NAME + "_inlay", (0.08, 0.35, 0.7), 0.0, 0.3, emission=(0.247, 0.722, 1.0), strength=4.0))
    return obj


def build_guard():
    gh = S["guard_half"]
    # The crossbar is a box swept along X in a dozen steps, so the longsword's quillons can sweep
    # down toward the grip (toward -Y) without subdividing the whole mesh.
    bm = bmesh.new()
    steps = 12
    hy, hz = 0.008, 0.011
    rings = []
    for i in range(steps + 1):
        x = -gh + 2 * gh * i / steps
        y = GUARD_Y - S["quillon_drop"] * (x / gh) ** 2
        rings.append([bm.verts.new((x, y + dy, dz)) for dy, dz in ((-hy, -hz), (hy, -hz), (hy, hz), (-hy, hz))])
    for a, b in zip(rings, rings[1:]):
        for k in range(4):
            bm.faces.new((a[k], b[k], b[(k + 1) % 4], a[(k + 1) % 4]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("Bar")
    bm.to_mesh(me)
    bm.free()
    bar = bpy.data.objects.new("Bar", me)
    bpy.context.collection.objects.link(bar)
    bev = bar.modifiers.new("Bevel", "BEVEL")
    bev.width = 0.0025
    bev.segments = 2
    bev.limit_method = "ANGLE"
    apply_modifiers(bar)
    caps = []
    for side in (1, -1):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6, radius=0.011, location=(gh * side, GUARD_Y - S["quillon_drop"], 0))
        caps.append(bpy.context.active_object)
    # A small langet where the blade meets the guard.
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, GUARD_Y + 0.012, 0))
    langet = bpy.context.active_object
    langet.scale = (S["half_width"] * 1.25, 0.014, 0.012)
    bpy.ops.object.transform_apply(scale=True)
    guard = join([bar, langet] + caps, "Guard")
    smooth_by_angle(guard, 40)
    assign(guard, pbr(NAME + "_dark_steel", (0.06, 0.065, 0.075), 0.9, 0.5))
    return guard


def build_grip():
    bm = bmesh.new()
    seg, rings_n = 20, 32
    rings = []
    for i in range(rings_n + 1):
        y = -GRIP_HALF + 2 * GRIP_HALF * i / rings_n
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg
            phase = (y / 0.0115 + a / (2 * math.pi)) % 1.0
            groove = 1.0 - min(1.0, phase / 0.16) if phase < 0.16 else 0.0
            swell = 1.0 + 0.08 * math.cos(math.pi * y / GRIP_HALF * 0.5)
            r = (0.0135 - 0.0012 * groove) * swell
            ring.append(bm.verts.new((math.cos(a) * r, y, math.sin(a) * r)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            bm.faces.new((a[k], b[k], b[(k + 1) % seg], a[(k + 1) % seg]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("Grip")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("Grip", me)
    bpy.context.collection.objects.link(obj)
    activate(obj)
    bpy.ops.object.shade_smooth()
    assign(obj, pbr(NAME + "_leather", S["leather"], 0.0, 0.72))
    return obj


def build_pommel():
    y = -GRIP_HALF - 0.014
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.021, depth=0.018, location=(0, y, 0), rotation=(math.pi / 2, 0, 0))
    disc = bpy.context.active_object
    bev = disc.modifiers.new("Bevel", "BEVEL")
    bev.width = 0.004
    bev.segments = 3
    apply_modifiers(disc)
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.0125, depth=0.008, location=(0, -GRIP_HALF - 0.002, 0), rotation=(math.pi / 2, 0, 0))
    collar = bpy.context.active_object
    pommel = join([disc, collar], "Pommel")
    bpy.ops.object.shade_smooth()
    assign(pommel, pbr(NAME + "_dark_steel_p", (0.06, 0.065, 0.075), 0.9, 0.5))
    # The gem sits in the flat face of the disc, so it shows from both sides of the hand.
    gems = []
    for side in (1, -1):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.0075, location=(0, y, side * 0.0085))
        g = bpy.context.active_object
        g.scale = (1.0, 1.0, 0.55)
        bpy.ops.object.transform_apply(scale=True)
        gems.append(g)
    gem = join(gems, "Gem")
    bpy.ops.object.shade_flat()
    assign(gem, pbr(NAME + "_gem", (0.08, 0.35, 0.7), 0.0, 0.08, emission=(0.247, 0.722, 1.0), strength=3.0))
    return pommel, gem


def main():
    scene = reset_scene()
    parts = [build_blade(), build_guard(), build_grip()]
    pommel, gem = build_pommel()
    parts += [pommel, gem]
    if S["inlay"]:
        parts.append(build_inlay())
    sword = join(parts, NAME.replace("_", " ").title().replace(" ", ""))
    print("%s tris: %d" % (NAME, sum(len(p.vertices) - 2 for p in sword.data.polygons)))
    # Godot markers (metres along -Z from the grip centre).
    print("blade_base: %.4f  tip: %.4f" % (BLADE_START, BLADE_START + BLADE_LEN))
    export_glb([sword], os.path.join(OUT_DIR, NAME + ".glb"))
    setup_render(scene, res=800, samples=48, world=(0.18, 0.2, 0.24))
    sword.rotation_euler = (0, math.radians(-90), math.radians(90))   # lay it across the frame for the preview
    # That rotation turns the blade (+Y) toward world -X, so aim the camera at the sword's middle.
    centre = (BLADE_START + BLADE_LEN - GRIP_HALF - 0.03) * 0.5
    render_views(scene, OUT_DIR, NAME, target=V((-centre, 0, 0)), dist=0.3 + BLADE_LEN * 1.4, views=(("side", 0), ("angle", 35)), lens=50, height=0.25)


main()

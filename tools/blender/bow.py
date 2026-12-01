"""Builds the player's Mana Bow and exports it for Godot.

    blender -b --factory-startup -P tools/blender/bow.py -- <out_dir>

Godot conventions (Blender +Y is Godot -Z, Blender +Z is Godot +Y): the origin is the centre of
the grip, the limbs run up and down (Godot Y), arrows fly toward Godot -Z, and the string sits
behind the grip on the archer's side. The string itself is drawn by the game so it can follow the
drawing hand; the numbers printed at the end are the markers for the .tscn wrapper
(LimbTop, LimbBottom, StringRest, ArrowRest).

Original design: a short recurve bow in blackened lacquer with a leather-wrapped grip, a
System-blue line glowing along each limb and a blue gem in the riser.
"""

import math
import os
import sys

import bpy
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import V, activate, apply_modifiers, args, assign, export_glb, join, pbr, render_views, reset_scene, setup_render  # noqa: E402

OUT_DIR, _ = args()
NAME = "mana_bow"
RISER_HALF = 0.1          # riser from z = -0.1 to 0.1
LIMB_END = 0.56           # tip height
BRACE = 0.2               # how far the limb tips sit behind the grip (toward the archer)
RECURVE = 0.045           # the tips flick forward again by this much
ARROW_HEIGHT = 0.035      # the arrow sits just above the hand


def limb_back(s):
    """How far behind the grip (Blender -Y) the limb centre is at fraction s from riser to tip."""
    flick = max(0.0, (s - 0.8) / 0.2) ** 2
    return (BRACE + RECURVE) * s ** 1.5 - RECURVE * flick


def limb_point(s, sign):
    z = sign * (RISER_HALF + s * (LIMB_END - RISER_HALF))
    return V((0.0, -limb_back(s), z))


def build_limb(sign, inlay=False):
    """Sweeps a tapered rectangle along the limb curve. With inlay, a thin strip on the front face."""
    bm = bmesh.new()
    steps = 24
    rings = []
    for i in range(steps + 1):
        s = i / steps
        p = limb_point(s, sign)
        ahead = limb_point(min(1.0, s + 0.01), sign) - limb_point(max(0.0, s - 0.01), sign)
        t = ahead.normalized()
        n = V((0.0, t.z, -t.y)) * sign       # in the YZ plane, pointing to the front (+Y) of the bow
        if n.y < 0:
            n = -n
        if inlay:
            half_w, front, back = 0.0035, 0.0062 * (1.0 - 0.35 * s) + 0.0008, 0.0062 * (1.0 - 0.35 * s) - 0.0004
        else:
            half_w = 0.017 * (1.0 - 0.55 * s)
            front = back = 0.0062 * (1.0 - 0.35 * s)
            back = -back
        corners = ((-half_w, back), (half_w, back), (half_w, front), (-half_w, front))
        rings.append([bm.verts.new(p + V((x, 0, 0)) + n * d) for x, d in corners])
    for a, b in zip(rings, rings[1:]):
        for k in range(4):
            bm.faces.new((a[k], b[k], b[(k + 1) % 4], a[(k + 1) % 4]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("Limb")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("Inlay" if inlay else "Limb", me)
    bpy.context.collection.objects.link(obj)
    activate(obj)
    bpy.ops.object.shade_flat() if inlay else bpy.ops.object.shade_smooth()
    return obj


def build_riser():
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.004, 0))
    riser = bpy.context.active_object
    riser.scale = (0.03, 0.042, RISER_HALF * 2 + 0.02)
    bpy.ops.object.transform_apply(scale=True)
    bev = riser.modifiers.new("Bevel", "BEVEL")
    bev.width = 0.008
    bev.segments = 3
    apply_modifiers(riser)
    bpy.ops.object.shade_smooth()
    assign(riser, pbr(NAME + "_riser", (0.05, 0.055, 0.07), 0.6, 0.45))
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.019, depth=0.1, location=(0, -0.006, -0.01))
    grip = bpy.context.active_object
    grip.scale = (0.95, 1.15, 1.0)
    bpy.ops.object.transform_apply(scale=True)
    bpy.ops.object.shade_smooth()
    assign(grip, pbr(NAME + "_leather", (0.045, 0.028, 0.018), 0.0, 0.72))
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.009, location=(0, -0.019, 0.07))
    gem = bpy.context.active_object
    gem.scale = (1.0, 0.6, 1.0)
    bpy.ops.object.transform_apply(scale=True)
    bpy.ops.object.shade_flat()
    assign(gem, pbr(NAME + "_gem", (0.08, 0.35, 0.7), 0.0, 0.08, emission=(0.247, 0.722, 1.0), strength=3.0))
    return [riser, grip, gem]


def main():
    scene = reset_scene()
    lacquer = pbr(NAME + "_limb", (0.04, 0.045, 0.06), 0.2, 0.5)
    glow = pbr(NAME + "_inlay", (0.08, 0.35, 0.7), 0.0, 0.3, emission=(0.247, 0.722, 1.0), strength=4.0)
    parts = build_riser()
    for sign in (1, -1):
        limb = build_limb(sign)
        assign(limb, lacquer)
        inlay = build_limb(sign, inlay=True)
        assign(inlay, glow)
        tip = limb_point(1.0, sign)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.007, location=tip)
        nock = bpy.context.active_object
        assign(nock, pbr(NAME + "_nock_%d" % (sign + 1), (0.06, 0.065, 0.075), 0.9, 0.5))
        parts += [limb, inlay, nock]
    bow = join(parts, "ManaBow")
    print("%s tris: %d" % (NAME, sum(len(p.vertices) - 2 for p in bow.data.polygons)))
    tip = limb_point(1.0, 1)
    # Blender (x, y, z) -> Godot (x, z, -y).
    print("LimbTop: (0, %.4f, %.4f)  LimbBottom: (0, %.4f, %.4f)" % (tip.z, -tip.y, -tip.z, -tip.y))
    print("StringRest: (0, %.4f, %.4f)  ArrowRest: (-0.022, %.4f, 0)" % (ARROW_HEIGHT, -tip.y, ARROW_HEIGHT))
    export_glb([bow], os.path.join(OUT_DIR, NAME + ".glb"))
    setup_render(scene, res=800, samples=48, world=(0.18, 0.2, 0.24))
    bow.rotation_euler = (0, 0, math.radians(90))   # side view: limbs up, arrows to the left
    render_views(scene, OUT_DIR, NAME, target=V((0, 0, 0)), dist=1.7, views=(("side", 0), ("angle", 35)), lens=50, height=0.1)


main()

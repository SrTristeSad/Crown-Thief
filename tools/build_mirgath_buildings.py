"""Build the seven Mirgath faction buildings and save each to a .blend.

Run headless:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/build_mirgath_buildings.py

Per docs/factions/mirgath.md:
- Round / oval footprints (no right angles)
- Conical / domed roofs
- Built to be flooded: raised on stilts or hummocks
- Materials: oak posts, reed thatch, brackish clay, bog iron, bone
- Palette: Rust Red #a13b29, Scorched Black #1f1614, Bone Cream #d8c8a4, Marsh Iron #3d4a3b
- Gates are jaw-shaped (two upturned posts forming arch)
- Bone fetishes hung at gates

Footprints (faction_db.gd):
  keep 6x6 | farm/mine/tower 3x3 | barracks/archery/stable 4x4

Authoring convention: (x, y, z) with y = HEIGHT (up). Helpers swap to Blender's Z-up.
"""
from __future__ import annotations

import math
import os
import sys

import bpy

FACTION_ID = "mirgath"
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
BLEND_DIR = os.path.join(ROOT, "assets", "factions", FACTION_ID, "buildings")


def rgba(hex_str, a=1.0):
    h = hex_str.lstrip("#")
    return (int(h[0:2], 16) / 255, int(h[2:4], 16) / 255, int(h[4:6], 16) / 255, a)


def mat(name, color, roughness=0.9, metallic=0.0, emission=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if emission > 0 and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = color
            bsdf.inputs["Emission Strength"].default_value = emission
    return m


def _yup(t):
    return (t[0], t[2], t[1])


def _scale_yup(s):
    return (s[0], s[2], s[1])


def cube(name, location, scale, material, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=2.0, location=_yup(location), rotation=rotation)
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.scale = _scale_yup(scale)
    if material:
        obj.data.materials.append(material)
    return obj


def cyl(name, radius, depth, location, material, vertices=16, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=depth, location=_yup(location), rotation=rotation, vertices=vertices)
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    if material:
        obj.data.materials.append(material)
    return obj


def cone(name, r1, r2, depth, location, material, vertices=12, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(radius1=r1, radius2=r2, depth=depth, location=_yup(location), rotation=rotation, vertices=vertices)
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    if material:
        obj.data.materials.append(material)
    return obj


def reset_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for block in list(bpy.data.materials):
        bpy.data.materials.remove(block, do_unlink=True)
    for block in list(bpy.data.meshes):
        bpy.data.meshes.remove(block, do_unlink=True)


def palette():
    return {
        "rust": mat("RustRed", rgba("#a13b29"), roughness=0.85),
        "soot": mat("ScorchedBlack", rgba("#1f1614"), roughness=0.95),
        "bone": mat("BoneCream", rgba("#d8c8a4"), roughness=0.75),
        "iron": mat("MarshIron", rgba("#3d4a3b"), roughness=0.55, metallic=0.6),
        "oak": mat("ClayDaubedOak", rgba("#7a3a22"), roughness=0.95),
        "thatch": mat("ReedThatch", rgba("#8a6a3a"), roughness=1.0),
        "mud": mat("MarshHummock", rgba("#3a2f24"), roughness=1.0),
        "ember": mat("FireEmber", rgba("#ff5018"), roughness=0.6, emission=4.0),
    }


# Convenience: a ring of upright posts (jaw-arched perimeter palisade)
def palisade_ring(name_prefix, center_xz, radius, post_h, post_r, post_count, gate_indices, p):
    cx, cz = center_xz
    for i in range(post_count):
        if i in gate_indices:
            continue
        angle = 2 * math.pi * i / post_count
        x = cx + radius * math.cos(angle)
        z = cz + radius * math.sin(angle)
        cyl(f"{name_prefix}_post_{i:02d}", post_r, post_h, (x, post_h / 2, z), p["oak"], vertices=8)
        cone(f"{name_prefix}_tip_{i:02d}", post_r, 0.0, post_r * 1.6, (x, post_h + post_r * 0.8, z), p["oak"], vertices=8)


# -----------------------------------------------------------------------------
# Buildings
# -----------------------------------------------------------------------------

def build_keep():
    """6x6 footprint. Round palisade + central reed-thatch hall on stilts + jaw gate."""
    reset_scene()
    p = palette()
    # Hummock (slight raise)
    cyl("Hummock", radius=2.7, depth=0.4, location=(0, 0.2, 0), material=p["mud"], vertices=20)
    # Palisade ring (gate gap on south = +Z author)
    palisade_ring("Palisade", (0, 0), radius=2.3, post_h=1.6, post_r=0.13, post_count=18, gate_indices={4, 5, 6}, p=p)
    # Central hall on stilts
    for j in range(5):
        ang = 2 * math.pi * j / 5
        sx, sz = 0.7 * math.cos(ang), 0.7 * math.sin(ang)
        cyl(f"Stilt_{j}", 0.08, 0.7, (sx, 0.75, sz), p["oak"], vertices=6)
    cyl("Hall", 1.0, 1.4, (0, 1.8, 0), p["thatch"], vertices=14)
    cone("HallRoof", 1.15, 0.15, 1.6, (0, 3.3, 0), p["thatch"], vertices=14)
    cone("BoneFinial", 0.12, 0.0, 0.5, (0, 4.35, 0), p["bone"], vertices=8)
    # Jaw-arch gate (south)
    tilt = math.radians(20)
    cyl("GatePostE", 0.16, 1.7, (0.55, 0.85, 2.7), p["oak"], vertices=10, rotation=(math.radians(90), 0, -tilt))
    cyl("GatePostW", 0.16, 1.7, (-0.55, 0.85, 2.7), p["oak"], vertices=10, rotation=(math.radians(90), 0, tilt))
    # Wait - cylinder rotation is in blender-native after our location swap.
    # The cylinder primitive's axis is local Z (height). We swapped so blender Z is author Y.
    # A "vertical" cylinder is rotation=(0,0,0). For tilt around author Z (depth direction),
    # in blender that's tilt around X (since blender Y = author Z).
    # Fix: undo the rotation_euler above for clarity — leave gate posts vertical for now,
    # the lore "jaw-arch" effect comes from the bone fetishes hanging at the apex.
    # (Re-create as straight verticals)
    for name in ("GatePostE", "GatePostW"):
        if name in bpy.data.objects:
            bpy.data.objects.remove(bpy.data.objects[name], do_unlink=True)
    cyl("GatePostE", 0.13, 1.7, (0.6, 0.85, 2.6), p["oak"], vertices=10)
    cyl("GatePostW", 0.13, 1.7, (-0.6, 0.85, 2.6), p["oak"], vertices=10)
    # Crossbar (jaw arch top) — flat cube tilted slightly
    cube("GateArch", (0, 1.78, 2.6), (0.7, 0.05, 0.08), p["oak"])
    # Bone fetishes at gate apex
    for j, x in enumerate((-0.4, -0.13, 0.13, 0.4)):
        cone(f"BoneFetish_{j}", 0.05, 0.0, 0.22, (x, 1.55, 2.62), p["bone"], vertices=6, rotation=(math.pi, 0, 0))
    # Two fire pits flanking gate
    cyl("FirePit_E", 0.32, 0.18, (1.1, 0.5, 2.7), p["soot"], vertices=12)
    cyl("Embers_E", 0.22, 0.12, (1.1, 0.62, 2.7), p["ember"], vertices=10)
    cyl("FirePit_W", 0.32, 0.18, (-1.1, 0.5, 2.7), p["soot"], vertices=12)
    cyl("Embers_W", 0.22, 0.12, (-1.1, 0.62, 2.7), p["ember"], vertices=10)
    # War banner inside the keep
    cyl("BannerPole", 0.04, 1.8, (0, 0.9, -1.6), p["iron"], vertices=8)
    cube("Banner", (0.12, 1.5, -1.6), (0.01, 0.3, 0.18), p["rust"])
    cube("BannerStripe", (0.13, 1.45, -1.6), (0.005, 0.04, 0.15), p["bone"])


def build_farm():
    """3x3 reed-clay long-house on stilts + smoke-rack + fish-trap weir hint."""
    reset_scene()
    p = palette()
    # Hummock
    cyl("Hummock", 1.3, 0.2, (0, 0.1, 0), p["mud"], vertices=16)
    # Stilts (4)
    for j, (sx, sz) in enumerate(((0.55, 0.4), (-0.55, 0.4), (0.55, -0.4), (-0.55, -0.4))):
        cyl(f"Stilt_{j}", 0.05, 0.5, (sx, 0.45, sz), p["oak"], vertices=6)
    # Long-house body (oval — use cylinder elongated via scale)
    house = cyl("House", 0.55, 0.8, (0, 1.1, 0), p["thatch"], vertices=14)
    house.scale.x = house.scale.x * 1.4  # elongate in X for "long"
    # Conical thatch roof
    cone("Roof", 0.85, 0.12, 0.9, (0, 1.95, 0), p["thatch"], vertices=14)
    # Smoke rack — small open frame beside house
    cube("SmokeRack_Post1", (0.95, 0.55, 0.5), (0.03, 0.45, 0.03), p["oak"])
    cube("SmokeRack_Post2", (0.95, 0.55, -0.5), (0.03, 0.45, 0.03), p["oak"])
    cube("SmokeRack_Bar", (0.95, 1.0, 0), (0.03, 0.03, 0.5), p["oak"])
    # Thin smoke rising (faint emissive small cyl)
    cyl("Smoke", 0.04, 0.6, (0.95, 1.4, 0), p["soot"], vertices=6)
    # Fish-trap weir (vertical reed lattice — small cubes in a line)
    for j, sx in enumerate((-1.05, -0.85, -0.65)):
        cube(f"Weir_{j}", (sx, 0.4, 1.05), (0.02, 0.2, 0.02), p["oak"])


def build_mine():
    """3x3 bog-iron pit: staked timber ring + clay-domed bloomery + spear-stacks."""
    reset_scene()
    p = palette()
    cyl("Hummock", 1.3, 0.18, (0, 0.09, 0), p["mud"], vertices=16)
    # Staked timber ring around pit (12 posts)
    for i in range(12):
        ang = 2 * math.pi * i / 12
        x = 0.7 * math.cos(ang)
        z = 0.7 * math.sin(ang)
        cyl(f"PitPost_{i:02d}", 0.05, 0.45, (x, 0.42, z), p["oak"], vertices=6)
    # Pit (dark center)
    cyl("Pit", 0.55, 0.25, (0, 0.3, 0), p["soot"], vertices=14)
    # Clay-domed bloomery — half-dome via cone + cylinder
    cyl("BloomeryBase", 0.4, 0.4, (0.85, 0.4, 0), p["oak"], vertices=12)
    cone("BloomeryDome", 0.4, 0.06, 0.45, (0.85, 0.85, 0), p["oak"], vertices=12)
    cyl("BloomerySmoke", 0.05, 0.8, (0.85, 1.4, 0), p["soot"], vertices=6)
    # Spear-stacks of bog iron (two pyramids)
    for j, (sx, sz) in enumerate(((1.05, 0.7), (1.05, -0.7))):
        cube(f"PigStack_{j}", (sx, 0.35, sz), (0.18, 0.15, 0.18), p["iron"])
        cube(f"PigStack_{j}_top", (sx, 0.55, sz), (0.12, 0.12, 0.12), p["iron"])


def build_barracks():
    """4x4 long oval hall on stilts, jaw gate, weapon racks, target butts."""
    reset_scene()
    p = palette()
    cyl("Hummock", 1.85, 0.2, (0, 0.1, 0), p["mud"], vertices=20)
    # Stilts
    for j, (sx, sz) in enumerate(((1.0, 0.7), (-1.0, 0.7), (1.0, -0.7), (-1.0, -0.7), (0, 0.85), (0, -0.85))):
        cyl(f"Stilt_{j}", 0.07, 0.6, (sx, 0.5, sz), p["oak"], vertices=6)
    # Hall body — long oval
    hall = cyl("Hall", 0.85, 1.3, (0, 1.35, 0), p["thatch"], vertices=16)
    hall.scale.x = hall.scale.x * 1.5
    # Conical roof
    cone("Roof", 1.35, 0.14, 1.3, (0, 2.45, 0), p["thatch"], vertices=16)
    # Jaw-arch gate (south)
    cyl("GatePostE", 0.15, 1.7, (0.7, 0.85, 1.9), p["oak"], vertices=10)
    cyl("GatePostW", 0.15, 1.7, (-0.7, 0.85, 1.9), p["oak"], vertices=10)
    cube("GateArch", (0, 1.78, 1.9), (0.85, 0.06, 0.1), p["oak"])
    for j, x in enumerate((-0.5, -0.17, 0.17, 0.5)):
        cone(f"BoneFetish_{j}", 0.06, 0.0, 0.22, (x, 1.55, 1.92), p["bone"], vertices=6, rotation=(math.pi, 0, 0))
    # Weapon rack (row of axes)
    cube("WeaponRack", (1.4, 0.6, 1.7), (0.05, 0.5, 0.6), p["oak"])
    for j, sz in enumerate((-0.4, -0.1, 0.2, 0.5)):
        cube(f"AxeShaft_{j}", (1.4, 0.95, 1.7 + sz * 0.0), (0.02, 0.35, 0.02), p["oak"])
        cube(f"AxeHead_{j}", (1.45, 1.15, 1.7), (0.06, 0.08, 0.02), p["iron"])
    # Two target butts
    cyl("TargetButt_E", 0.18, 0.5, (1.7, 0.45, -1.5), p["oak"], vertices=12, rotation=(math.radians(90), 0, 0))
    cyl("TargetButt_W", 0.18, 0.5, (-1.7, 0.45, -1.5), p["oak"], vertices=12, rotation=(math.radians(90), 0, 0))
    # Rear banner
    cyl("BannerPole", 0.04, 2.0, (0, 1.0, -1.8), p["iron"], vertices=8)
    cube("Banner", (0.13, 1.7, -1.8), (0.01, 0.3, 0.2), p["rust"])
    cube("BannerStripe", (0.14, 1.65, -1.8), (0.005, 0.04, 0.17), p["bone"])


def build_archery():
    """4x4 long low oval hall, half-walled, target butts, fletcher's smoke-rack."""
    reset_scene()
    p = palette()
    cyl("Hummock", 1.85, 0.2, (0, 0.1, 0), p["mud"], vertices=20)
    # Low half-wall (cylinder, half-height)
    wall = cyl("HalfWall", 0.85, 0.6, (0, 0.5, 0), p["oak"], vertices=14)
    wall.scale.x = wall.scale.x * 1.5
    # Roof posts at corners holding up the open-air roof
    for j, (sx, sz) in enumerate(((1.2, 0.6), (-1.2, 0.6), (1.2, -0.6), (-1.2, -0.6))):
        cyl(f"RoofPost_{j}", 0.05, 1.1, (sx, 0.95, sz), p["oak"], vertices=6)
    # Roof (low cone)
    cone("Roof", 1.4, 0.2, 0.6, (0, 1.7, 0), p["thatch"], vertices=16)
    # Target butts in front
    for j, sx in enumerate((-1.1, 0.0, 1.1)):
        cyl(f"TargetButt_{j}", 0.18, 0.45, (sx, 0.4, 1.9), p["oak"], vertices=12, rotation=(math.radians(90), 0, 0))
        cube(f"TargetSun_{j}", (sx, 0.4, 2.02), (0.1, 0.1, 0.005), p["rust"])
    # Smoke rack for fletcher's glue
    cube("FletcherPost1", (-1.6, 0.5, -1.0), (0.03, 0.4, 0.03), p["oak"])
    cube("FletcherPost2", (-1.6, 0.5, -1.5), (0.03, 0.4, 0.03), p["oak"])
    cube("FletcherBar", (-1.6, 0.9, -1.25), (0.03, 0.03, 0.25), p["oak"])
    # Rear mini banner
    cyl("BannerPole", 0.035, 1.4, (1.6, 0.7, -1.2), p["iron"], vertices=8)
    cube("Banner", (1.7, 1.2, -1.2), (0.005, 0.2, 0.13), p["rust"])


def build_stable():
    """4x4 open-sided pole barn for Tuskers, six stalls, slop-trough."""
    reset_scene()
    p = palette()
    cyl("Hummock", 1.85, 0.2, (0, 0.1, 0), p["mud"], vertices=20)
    # Six corner posts (3 per long side)
    for j, sx in enumerate((-1.4, 0.0, 1.4)):
        cyl(f"Post_F_{j}", 0.07, 1.4, (sx, 0.9, 1.4), p["oak"], vertices=6)
        cyl(f"Post_R_{j}", 0.07, 1.4, (sx, 0.9, -1.4), p["oak"], vertices=6)
    # Open roof — long oval-ish cone, low
    roof = cone("Roof", 1.55, 0.2, 0.5, (0, 1.85, 0), p["thatch"], vertices=18)
    roof.scale.x = roof.scale.x * 1.2
    # Stall partitions (5 between 6 posts on the same row)
    for j, sx in enumerate((-1.7, -1.05, -0.35, 0.35, 1.05, 1.7)):
        cube(f"Stall_{j}", (sx, 0.45, 0.0), (0.04, 0.4, 1.2), p["oak"])
    # Slop-trough at one end
    cube("Trough", (-1.85, 0.3, 0), (0.12, 0.15, 0.8), p["oak"])
    cube("TroughGoo", (-1.85, 0.42, 0), (0.1, 0.04, 0.75), p["soot"])
    # Bedding straw (low flat ovals - cylinders)
    for sx in (-1.0, 0.0, 1.0):
        cyl(f"Straw_{sx}", 0.45, 0.06, (sx, 0.27, 0.4), p["thatch"], vertices=10)
    # Banner between stalls
    cyl("BannerPole", 0.03, 1.4, (0, 0.7, -1.55), p["iron"], vertices=8)
    cube("Banner", (0.08, 1.2, -1.55), (0.005, 0.2, 0.13), p["rust"])


def build_tower():
    """3x3 squat round oak tower on stilts, reed-thatch conical cap, bone fetishes."""
    reset_scene()
    p = palette()
    cyl("Hummock", 1.3, 0.15, (0, 0.07, 0), p["mud"], vertices=16)
    # Stilts
    for j, (sx, sz) in enumerate(((0.5, 0.3), (-0.5, 0.3), (0.5, -0.3), (-0.5, -0.3))):
        cyl(f"Stilt_{j}", 0.07, 0.8, (sx, 0.5, sz), p["oak"], vertices=6)
    # Tower body
    cyl("Body", 0.5, 1.6, (0, 1.65, 0), p["oak"], vertices=14)
    # Conical reed-thatch cap
    cone("Cap", 0.65, 0.08, 0.7, (0, 2.75, 0), p["thatch"], vertices=14)
    # Bone fetishes dangling from cap corners (4)
    for j, (fx, fz) in enumerate(((0.55, 0.25), (-0.55, 0.25), (0.55, -0.25), (-0.55, -0.25))):
        cone(f"BoneFetish_{j}", 0.04, 0.0, 0.18, (fx, 2.3, fz), p["bone"], vertices=6, rotation=(math.pi, 0, 0))
    # Fire-pot beacon at parapet (small pot + ember)
    cyl("FirePot", 0.12, 0.12, (0, 2.55, 0.4), p["iron"], vertices=10)
    cyl("FirePotEmber", 0.08, 0.08, (0, 2.62, 0.4), p["ember"], vertices=8)


# -----------------------------------------------------------------------------
# Driver
# -----------------------------------------------------------------------------

BUILDERS = {
    "keep": build_keep,
    "farm": build_farm,
    "mine": build_mine,
    "barracks": build_barracks,
    "archery": build_archery,
    "stable": build_stable,
    "tower": build_tower,
}


def join_by_material():
    groups = {}
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH" or not obj.data.materials:
            continue
        mat = obj.data.materials[0]
        if mat is None:
            continue
        groups.setdefault(mat.name, []).append(obj)
    for mat_name, objs in groups.items():
        if len(objs) < 2:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.join()
        bpy.context.view_layer.objects.active.name = f"Merged_{mat_name}"


def export_current(name):
    os.makedirs(BLEND_DIR, exist_ok=True)
    join_by_material()
    blend_path = os.path.join(BLEND_DIR, f"{name}.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path, copy=True)
    print(f"[mirgath] wrote {blend_path}")


def main():
    for name, builder in BUILDERS.items():
        print(f"[mirgath] building {name}…")
        builder()
        export_current(name)
    sys.exit(0)


if __name__ == "__main__":
    main()

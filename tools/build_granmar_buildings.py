"""Build the seven Granmar faction buildings as .blend files.

Per docs/factions/granmar.md:
- Vertical / tiered architecture carved into cirque walls
- Granite + pale stone walls, flat or shed-pitched slate roofs
- Tundra-elk antler finials at gables (signature visual)
- Hammered-silver tall doors in deeply recessed arched portals
- Hearth-copper braziers (continuously lit)
- Small deeply-recessed windows
- Palette: Glacier White #dceaf2 / Slate Cliff #3a4858 / Hearth Copper #a87852 / Stone Grey #7a808a

Authoring convention: (x, y_up, z_depth). Helpers swap to Blender Z-up.
"""
from __future__ import annotations

import math
import os
import sys

import bpy

FACTION_ID = "granmar"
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
        "glacier": mat("GlacierWhite", rgba("#dceaf2"), roughness=0.7),
        "slate": mat("SlateCliff", rgba("#3a4858"), roughness=0.6),
        "copper": mat("HearthCopper", rgba("#a87852"), roughness=0.45, metallic=0.75),
        "stone": mat("StoneGrey", rgba("#7a808a"), roughness=0.85),
        "granite": mat("Granite", rgba("#454d54"), roughness=0.9),
        "silver": mat("HammeredSilver", rgba("#c4cdd2"), roughness=0.35, metallic=0.9),
        "antler": mat("ElkAntler", rgba("#e6dbc4"), roughness=0.65),
        "oak": mat("BleachedOak", rgba("#a48a6a"), roughness=0.95),
        "ember": mat("BrazierEmber", rgba("#ffaa55"), roughness=0.6, emission=4.0),
        "turf": mat("Turf", rgba("#4a5230"), roughness=1.0),
    }


def antler_finial(name, xz, base_y, p):
    """Tundra-elk antler finial: a vertical post with two upturned forks."""
    cx, cz = xz
    cyl(f"{name}_post", 0.04, 0.45, (cx, base_y + 0.22, cz), p["antler"], vertices=6)
    # Two upward-angled forks at the top
    cyl(f"{name}_forkL", 0.025, 0.35, (cx - 0.12, base_y + 0.55, cz), p["antler"], vertices=6, rotation=(0, 0, math.radians(25)))
    cyl(f"{name}_forkR", 0.025, 0.35, (cx + 0.12, base_y + 0.55, cz), p["antler"], vertices=6, rotation=(0, 0, math.radians(-25)))


def hearth_brazier(name, xz, base_y, p):
    cx, cz = xz
    cyl(f"{name}_post", 0.045, 0.4, (cx, base_y + 0.2, cz), p["granite"], vertices=8)
    cyl(f"{name}_bowl", 0.14, 0.08, (cx, base_y + 0.46, cz), p["copper"], vertices=12)
    cyl(f"{name}_fire", 0.11, 0.07, (cx, base_y + 0.52, cz), p["ember"], vertices=10)


# -----------------------------------------------------------------------------
# Buildings
# -----------------------------------------------------------------------------

def build_keep():
    """6x6. Multi-tiered hold carved into cliff: 6 storeys, granite lower + pale
    upper, 2 antler finials, hammered-silver door in recessed arch, two braziers."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.15, 0), (2.7, 0.15, 2.7), p["granite"])
    # 6 tiered storeys, each set deeper into the "cliff" (Z- direction)
    storey_h = 0.75
    base_w = 2.4
    for s in range(6):
        w = base_w * (1.0 - 0.06 * s)
        cy = 0.45 + s * storey_h
        # Each storey shifts back along -Z (into the cliff) by 0.18 per level
        cz = -0.15 * s
        # Lower 3 storeys = darker granite, upper 3 = pale stone
        m = p["granite"] if s < 3 else p["stone"]
        cube(f"Storey_{s}", (0, cy, cz), (w, storey_h / 2, w), m)
        # Small recessed window slits on front face
        if s in (1, 2, 3, 4):
            for wx in (-w * 0.5, 0, w * 0.5):
                cube(f"Window_{s}_{wx:.2f}", (wx, cy, w + cz - 0.01), (0.08, 0.16, 0.02), p["slate"])
    # Antler finials at the front gable (top storey)
    antler_finial("FinialL", (-1.0, -0.95), 0.45 + 6 * storey_h, p)
    antler_finial("FinialR", (1.0, -0.95), 0.45 + 6 * storey_h, p)
    # Recessed arched portal — deep slate recess
    cube("EntryRecess", (0, 0.6, 2.3), (0.6, 0.55, 0.2), p["slate"])
    # Hammered-silver tall door
    cube("SilverDoor", (0, 0.6, 2.48), (0.55, 0.5, 0.02), p["silver"])
    cube("DoorPanelSplit", (0, 0.6, 2.49), (0.01, 0.5, 0.003), p["slate"])
    # Two hearth-copper braziers flanking entry
    hearth_brazier("Brazier_E", (1.0, 2.45), 0.3, p)
    hearth_brazier("Brazier_W", (-1.0, 2.45), 0.3, p)
    # Banner pole + glacier-white banner at front gable
    cyl("BannerPole", 0.03, 1.1, (0, 0.45 + 6 * storey_h + 0.3, -0.9), p["silver"], vertices=8)
    cube("Banner", (0.12, 0.45 + 6 * storey_h + 0.5, -0.9), (0.005, 0.4, 0.22), p["glacier"])
    cube("BannerCharge", (0.13, 0.45 + 6 * storey_h + 0.45, -0.9), (0.003, 0.12, 0.12), p["slate"])


def build_farm():
    """3x3. Half-buried turf-stone longhouse, sloped turf roof, silver smokestack,
    fenced animal pen with tundra-cattle, smoke-rack."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.4, 0.1, 1.4), p["granite"])
    # Half-buried turf+stone longhouse
    cube("StoneBase", (0, 0.4, 0), (1.2, 0.3, 1.2), p["granite"])
    cube("TurfWalls", (0, 0.75, 0), (1.15, 0.25, 1.15), p["turf"])
    # Sloped turf roof (low pyramid via cone with 4 verts)
    cone("Roof", 1.3, 0.0, 0.5, (0, 1.25, 0), p["turf"], vertices=4, rotation=(0, 0, math.radians(45)))
    # Silver smokestack rising from center
    cyl("Smokestack", 0.06, 0.4, (0, 1.55, 0), p["silver"], vertices=8)
    # Fenced animal pen beside the house
    for j, (px, pz) in enumerate(((1.5, 0.4), (1.5, -0.4), (1.5, 0.0))):
        cyl(f"FencePost_{j}", 0.03, 0.4, (px, 0.3, pz), p["oak"], vertices=6)
    cube("FenceRail_T", (1.5, 0.45, 0), (0.02, 0.02, 0.5), p["oak"])
    cube("FenceRail_M", (1.5, 0.3, 0), (0.02, 0.02, 0.5), p["oak"])
    # Tundra cattle (2 small shaggy rust-cubes)
    cube("Cattle_1", (1.55, 0.25, 0.15), (0.12, 0.12, 0.18), p["copper"])
    cube("Cattle_2", (1.55, 0.25, -0.2), (0.12, 0.12, 0.18), p["copper"])
    # Smoke-rack
    cube("RackPost_1", (-1.5, 0.4, 0.3), (0.025, 0.4, 0.025), p["oak"])
    cube("RackPost_2", (-1.5, 0.4, -0.3), (0.025, 0.4, 0.025), p["oak"])
    cube("RackBar", (-1.5, 0.75, 0), (0.025, 0.025, 0.3), p["oak"])


def build_mine():
    """3x3. Vein-cut shaft into cliff, silver-banded oak doors, silver pig stacks,
    bloomery furnace beside the shaft."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.4, 0.1, 1.4), p["granite"])
    # Cliff face (slab behind shaft)
    cube("CliffFace", (0, 0.9, -1.0), (1.4, 0.8, 0.3), p["granite"])
    # Dark shaft opening
    cube("ShaftOpening", (0, 0.7, -0.7), (0.55, 0.55, 0.1), p["slate"])
    # Silver-banded oak doors (open)
    cube("DoorL", (-0.3, 0.55, -0.65), (0.25, 0.4, 0.02), p["oak"])
    cube("DoorR", (0.3, 0.55, -0.65), (0.25, 0.4, 0.02), p["oak"])
    cube("DoorBandL", (-0.3, 0.7, -0.64), (0.25, 0.03, 0.005), p["silver"])
    cube("DoorBandR", (0.3, 0.7, -0.64), (0.25, 0.03, 0.005), p["silver"])
    # Silver pig stacks (two short pyramids)
    for j, (sx, sz) in enumerate(((0.9, 0.6), (-0.9, 0.6))):
        cube(f"PigStack_{j}", (sx, 0.32, sz), (0.18, 0.15, 0.18), p["silver"])
        cube(f"PigStack_{j}_top", (sx, 0.52, sz), (0.12, 0.1, 0.12), p["silver"])
    # Bloomery furnace beside shaft
    cyl("BloomeryBase", 0.25, 0.3, (0.95, 0.3, 0.0), p["granite"], vertices=12)
    cone("BloomeryDome", 0.25, 0.04, 0.3, (0.95, 0.6, 0.0), p["granite"], vertices=12)
    cyl("BloomeryEmber", 0.08, 0.04, (0.95, 0.46, 0.0), p["ember"], vertices=8)
    cyl("BloomerySmoke", 0.05, 0.5, (0.95, 0.95, 0.0), p["slate"], vertices=6)


def build_barracks():
    """4x4. Long heavy-stone hall, granite walls + shed-pitched slate roof, 2 antler
    finials, antler-rack weapon stands, two stone training pillars outside."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.9, 0.1, 1.9), p["granite"])
    # Heavy granite hall
    cube("Hall", (0, 0.85, 0), (1.75, 0.7, 1.75), p["granite"])
    # Shed-pitched slate roof — slab tilted toward back
    cube("RoofFront", (0, 1.65, 0.5), (1.85, 0.06, 1.3), p["slate"])
    cube("RoofBack", (0, 1.85, -0.8), (1.85, 0.06, 0.6), p["slate"])
    # Antler finials front gable
    antler_finial("FinialL", (-1.2, 1.78), 1.7, p)
    antler_finial("FinialR", (1.2, 1.78), 1.7, p)
    # Recessed arched entry
    cube("EntryRecess", (0, 0.7, 1.6), (0.5, 0.55, 0.18), p["slate"])
    cube("EntryDoor", (0, 0.65, 1.78), (0.45, 0.5, 0.02), p["silver"])
    # Two stone training pillars outside, carved with runes (slate marks)
    for j, sx in enumerate((-1.4, 1.4)):
        cube(f"TrainingPillar_{j}", (sx, 0.7, 2.05), (0.18, 0.7, 0.18), p["granite"])
        cube(f"PillarRune1_{j}", (sx, 0.95, 2.16), (0.13, 0.04, 0.005), p["slate"])
        cube(f"PillarRune2_{j}", (sx, 0.6, 2.16), (0.13, 0.04, 0.005), p["slate"])
    # Weapon rack visible at side
    cube("RackPost1", (1.78, 0.55, -0.6), (0.02, 0.4, 0.025), p["antler"])
    cube("RackPost2", (1.78, 0.55, 0.4), (0.02, 0.4, 0.025), p["antler"])
    cube("RackBar", (1.79, 0.85, -0.1), (0.005, 0.025, 0.55), p["antler"])
    for j, sz in enumerate((-0.4, 0.0, 0.3)):
        cube(f"AxeShaft_{j}", (1.8, 0.65, sz), (0.005, 0.3, 0.015), p["oak"])
        cube(f"AxeHead_{j}", (1.83, 0.83, sz), (0.025, 0.05, 0.02), p["stone"])
    # Banner at rear
    cyl("BannerPole", 0.035, 1.5, (0, 0.75, -1.85), p["silver"], vertices=8)
    cube("Banner", (0.12, 1.15, -1.85), (0.005, 0.35, 0.2), p["glacier"])
    cube("BannerCharge", (0.13, 1.15, -1.85), (0.003, 0.12, 0.12), p["slate"])


def build_archery():
    """4x4. Open-faced training range, stone target butts, throwing-axe pell-stakes."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.9, 0.1, 1.9), p["granite"])
    # Rear wall (open front)
    cube("RearWall", (0, 0.7, -0.9), (1.75, 0.55, 0.85), p["granite"])
    cube("RearWallTop", (0, 1.3, -0.9), (1.75, 0.1, 0.85), p["slate"])
    # Side walls (low)
    cube("SideWallE", (1.65, 0.4, 0.4), (0.1, 0.25, 1.1), p["granite"])
    cube("SideWallW", (-1.65, 0.4, 0.4), (0.1, 0.25, 1.1), p["granite"])
    # Roof posts at corners
    for j, (sx, sz) in enumerate(((1.55, 1.55), (-1.55, 1.55))):
        cyl(f"RoofPost_{j}", 0.05, 1.0, (sx, 0.9, sz), p["granite"], vertices=6)
    # Shed-pitched slate roof front
    cube("RoofFront", (0, 1.5, 0.6), (1.85, 0.06, 1.1), p["slate"])
    # Throwing-axe pell-stakes (3 wooden posts as targets)
    for j, sx in enumerate((-1.1, 0.0, 1.1)):
        cyl(f"PellStake_{j}", 0.1, 1.0, (sx, 0.6, 2.1), p["oak"], vertices=8)
        # Axe embedded in stake
        cube(f"AxeStuck_{j}", (sx, 0.85, 2.18), (0.04, 0.06, 0.02), p["stone"])
        cube(f"AxeHaft_{j}", (sx, 0.78, 2.18), (0.015, 0.15, 0.015), p["oak"])
    # Rear banner mini
    cyl("BannerPole", 0.03, 1.4, (1.5, 0.8, -1.8), p["silver"], vertices=8)
    cube("Banner", (1.6, 1.2, -1.8), (0.005, 0.3, 0.18), p["glacier"])


def build_stable():
    """4x4. Dug-into-cliff stable for Tundra Wolfbacks, 6 stalls with fur-rugs."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.9, 0.1, 1.9), p["granite"])
    # Cliff wall (rear)
    cube("CliffWall", (0, 1.0, -1.5), (1.85, 0.9, 0.3), p["granite"])
    cube("CliffWallTop", (0, 1.9, -1.5), (1.85, 0.1, 0.3), p["stone"])
    # Hall body partly buried
    cube("Hall", (0, 0.6, 0), (1.75, 0.45, 1.35), p["granite"])
    # Slate shed roof
    cube("Roof", (0, 1.12, 0), (1.85, 0.06, 1.4), p["slate"])
    # 6 stall partitions visible from front
    for j, sx in enumerate((-1.4, -0.84, -0.28, 0.28, 0.84, 1.4)):
        cube(f"StallDiv_{j}", (sx, 0.5, 1.34), (0.04, 0.35, 0.2), p["oak"])
        # Fur-rug bedding inside each stall (small light pad)
        cube(f"FurRug_{j}", (sx, 0.25, 1.1), (0.18, 0.04, 0.18), p["glacier"])
    # Antler finial above center
    antler_finial("Finial", (0, 1.45), 1.2, p)
    # Banner at side
    cyl("BannerPole", 0.03, 1.2, (-1.85, 0.7, -0.5), p["silver"], vertices=8)
    cube("Banner", (-1.93, 1.0, -0.5), (0.005, 0.25, 0.16), p["glacier"])


def build_tower():
    """3x3. Vertical signal-spire, hexagonal pale stone, silver-domed cap, brazier."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.3, 0.1, 1.3), p["granite"])
    # Hexagonal pale stone shaft (use 6-vert cylinder)
    cyl("Shaft", 0.55, 3.0, (0, 1.7, 0), p["stone"], vertices=6)
    # Bands of slate at intervals (visual courses)
    for fy in (0.7, 1.5, 2.3):
        cyl(f"Band_{fy:.1f}", 0.57, 0.05, (0, fy, 0), p["slate"], vertices=6)
    # Small recessed window slits
    for fy in (1.0, 1.8, 2.6):
        cube(f"Slit_{fy:.1f}", (0, fy, 0.56), (0.04, 0.18, 0.015), p["slate"])
    # Silver-domed cap
    cyl("CapBase", 0.7, 0.1, (0, 3.25, 0), p["stone"], vertices=6)
    cone("Dome", 0.65, 0.0, 0.55, (0, 3.55, 0), p["silver"], vertices=12)
    # Signal brazier at parapet (open ring on top of cap base)
    cyl("BrazierBowl", 0.32, 0.12, (0, 3.4, 0.4), p["copper"], vertices=12)
    cyl("BrazierFire", 0.25, 0.14, (0, 3.5, 0.4), p["ember"], vertices=10)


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
        mat_ = obj.data.materials[0]
        if mat_ is None:
            continue
        groups.setdefault(mat_.name, []).append(obj)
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
    print(f"[granmar] wrote {blend_path}")


def main():
    for name, builder in BUILDERS.items():
        print(f"[granmar] building {name}…")
        builder()
        export_current(name)
    sys.exit(0)


if __name__ == "__main__":
    main()

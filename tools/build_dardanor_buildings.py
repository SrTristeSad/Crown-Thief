"""Build the seven Dardanor faction buildings and export each to a GLB.

Run headless:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/build_dardanor_buildings.py

Per docs/factions/dardanor.md:
- Limestone ivory walls (#e8e6da), basalt foundations (#3a3a3e), cobalt-slate roofs.
- Rectangular footprints, square towers, horizontal crenellations.
- Chevron-arched gates, iron banding at floor lines, banner pole at central gable.
- No spires / minarets / pointy roofs.

Buildings (footprint sizes match faction_db.gd):
  keep         6x6  - 4 corner towers + taller central keep, slate roof
  farm         3x3  - single-storey limestone + silo with bronze cap
  mine         3x3  - squat rectangle, sooted lower wall, chimney, stockpile bins
  barracks     4x4  - 2-storey hall, cobalt banding, banner pole
  archery      4x4  - long single-storey, arrow slits, banner pole
  stable       4x4  - long low limestone, six oak half-doors
  tower        3x3  - narrow basalt shaft, ivory crenellated capstone
"""
from __future__ import annotations

import math
import os
import sys

import bpy

FACTION_ID = "dardanor"
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
BLEND_DIR = os.path.join(ROOT, "assets", "factions", FACTION_ID, "buildings")


def rgba(hex_str: str, a: float = 1.0):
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


# Authoring convention used below: (x, y, z) where y is HEIGHT (Y-up).
# Blender's native is Z-up, so we swap Y and Z when handing tuples to bpy.
def _yup_to_zup(t):
    return (t[0], t[2], t[1])


def _scale_yup_to_zup(s):
    return (s[0], s[2], s[1])


def cube(name, location, scale, material, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=2.0, location=_yup_to_zup(location), rotation=rotation)
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.scale = _scale_yup_to_zup(scale)
    if material:
        obj.data.materials.append(material)
    return obj


def cyl(name, radius, depth, location, material, vertices=16, rotation=(0, 0, 0)):
    # Cylinder's height runs along its local Z; in author space height is Y.
    # Apply +90° about X so the cylinder stands upright in Z-up after swap.
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=depth, location=_yup_to_zup(location), rotation=rotation, vertices=vertices)
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    if material:
        obj.data.materials.append(material)
    return obj


def cone(name, r1, r2, depth, location, material, vertices=12, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(radius1=r1, radius2=r2, depth=depth, location=_yup_to_zup(location), rotation=rotation, vertices=vertices)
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
        "ivory": mat("LimestoneIvory", rgba("#e8e6da"), roughness=0.88),
        "basalt": mat("Basalt", rgba("#3a3a3e"), roughness=0.9),
        "slate": mat("CobaltSlate", rgba("#3b4d6a"), roughness=0.65),
        "cobalt": mat("Cobalt", rgba("#3b6db4"), roughness=0.85),
        "iron": mat("Iron", rgba("#7a808a"), roughness=0.55, metallic=0.7),
        "oak": mat("Oak", rgba("#5a3d28"), roughness=0.95),
        "gold": mat("MarshalGold", rgba("#d6c47a"), roughness=0.4, metallic=0.8),
        "silver": mat("Silver", rgba("#dadddf"), roughness=0.35, metallic=0.85),
        "soot": mat("Soot", rgba("#2a2522"), roughness=0.95),
        "bronze": mat("Bronze", rgba("#8a6a2a"), roughness=0.5, metallic=0.7),
    }


def crenellate(name_prefix, cx, cz, half_x, half_z, top_y, mat_ivory, count_per_side=3):
    """Add a ring of small crenel cubes around a rectangle on top of a wall."""
    crenel_h = 0.18
    cy = top_y + crenel_h
    step_x = (2 * half_x) / (count_per_side + 1)
    step_z = (2 * half_z) / (count_per_side + 1)
    for i in range(count_per_side):
        ox = -half_x + step_x * (i + 1)
        cube(f"{name_prefix}_N_{i}", (cx + ox, cy, cz + half_z), (0.12, crenel_h, 0.07), mat_ivory)
        cube(f"{name_prefix}_S_{i}", (cx + ox, cy, cz - half_z), (0.12, crenel_h, 0.07), mat_ivory)
        oz = -half_z + step_z * (i + 1)
        cube(f"{name_prefix}_E_{i}", (cx + half_x, cy, cz + oz), (0.07, crenel_h, 0.12), mat_ivory)
        cube(f"{name_prefix}_W_{i}", (cx - half_x, cy, cz + oz), (0.07, crenel_h, 0.12), mat_ivory)


# -----------------------------------------------------------------------------
# Buildings
# -----------------------------------------------------------------------------

def build_keep():
    """6x6 footprint. Square fortress, 4 corner towers, central tower one storey
    taller, slate roof, cobalt banner pole."""
    reset_scene()
    p = palette()

    # Basalt foundation
    cube("Foundation", (0, 0.15, 0), (2.7, 0.15, 2.7), p["basalt"])
    # Ivory walls
    cube("Walls", (0, 1.7, 0), (2.5, 1.3, 2.5), p["ivory"])
    # Iron band mid-wall
    for axis_idx, (cx, cz, sx, sz) in enumerate([(0, 2.55, 2.5, 0.05), (0, -2.55, 2.5, 0.05), (2.55, 0, 0.05, 2.5), (-2.55, 0, 0.05, 2.5)]):
        cube(f"IronBand_{axis_idx}", (cx, 1.7, cz), (sx, 0.05, sz), p["iron"])
    # 4 corner towers
    for tx, tz, suffix in [(2.3, 2.3, "NE"), (-2.3, 2.3, "NW"), (2.3, -2.3, "SE"), (-2.3, -2.3, "SW")]:
        cube(f"Tower_{suffix}", (tx, 2.0, tz), (0.5, 1.6, 0.5), p["ivory"])
        crenellate(f"TowerCren_{suffix}", tx, tz, 0.5, 0.5, 3.6, p["ivory"], count_per_side=2)
        # Cobalt accent slab atop tower under crenels
        cube(f"TowerAccent_{suffix}", (tx, 3.55, tz), (0.55, 0.04, 0.55), p["cobalt"])
    # Wall crenellations (along the curtain wall between towers)
    crenellate("WallCren", 0, 0, 2.5, 2.5, 3.0, p["ivory"], count_per_side=3)
    # Central keep (taller)
    cube("CentralKeep", (0, 2.5, 0), (0.9, 2.0, 0.9), p["ivory"])
    # Slate roof cap
    cube("CentralKeepRoof", (0, 4.65, 0), (1.0, 0.18, 1.0), p["slate"])
    # Banner pole + cobalt banner with silver chevron bar
    cyl("BannerPole", 0.025, 1.2, (0, 5.4, 0), p["iron"], vertices=8)
    cube("Banner", (0.13, 5.5, 0), (0.01, 0.16, 0.11), p["cobalt"])
    cube("ChevronBar", (0.15, 5.58, 0), (0.005, 0.11, 0.018), p["silver"])
    # Oak gate (south face) with iron chevron studs
    cube("Gate", (0, 0.95, 2.52), (0.45, 0.7, 0.05), p["oak"])
    for sy, sx in [(1.4, 0), (1.15, 0.2), (1.15, -0.2), (0.9, 0.4), (0.9, -0.4)]:
        cube(f"GateStud_{sy}_{sx}", (sx, sy, 2.55), (0.03, 0.03, 0.01), p["iron"])
    # Two stone braziers flanking gate
    cyl("Brazier_E", 0.13, 0.35, (0.7, 0.5, 2.7), p["basalt"], vertices=10)
    cyl("Brazier_W", 0.13, 0.35, (-0.7, 0.5, 2.7), p["basalt"], vertices=10)


def build_farm():
    """3x3 single-storey limestone farmhouse + low silo + small cobalt pennant."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.4, 0.1, 1.4), p["basalt"])
    # Main house
    cube("House", (0, 0.85, 0), (1.2, 0.65, 1.2), p["ivory"])
    # Pitched slate roof (low pyramid via cone)
    cone("Roof", r1=1.3, r2=0.0, depth=0.6, location=(0, 1.8, 0), material=p["slate"], vertices=4, rotation=(0, 0, math.radians(45)))
    # Wait: cone with 4 verts oriented this way → rotated. Simpler: small slate slab.
    # Replace with a flat slab roof + ridge cube
    # (remove the cone)
    bpy.data.objects["Roof"].select_set(True)
    bpy.ops.object.delete()
    cube("RoofSlab", (0, 1.55, 0), (1.25, 0.1, 1.25), p["slate"])
    cube("RoofRidge", (0, 1.7, 0), (0.2, 0.1, 1.2), p["slate"])
    # Silo (clay-coated wood + bronze cap)
    cyl("Silo", 0.28, 1.1, (1.0, 0.65, -0.9), p["oak"], vertices=12)
    cone("SiloCap", 0.3, 0.05, 0.2, (1.0, 1.3, -0.9), p["bronze"], vertices=12)
    # Cobalt pennant on silo
    cyl("PennantPole", 0.015, 0.4, (1.0, 1.6, -0.9), p["iron"], vertices=6)
    cube("Pennant", (1.06, 1.7, -0.9), (0.005, 0.06, 0.08), p["cobalt"])
    # Oak door
    cube("Door", (0, 0.55, 1.21), (0.18, 0.3, 0.02), p["oak"])


def build_mine():
    """3x3 squat rectangle, sooted lower wall, chimney, stockpile bins."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.4, 0.1, 1.4), p["basalt"])
    # Lower (sooted) wall
    cube("WallLower", (0, 0.5, 0), (1.2, 0.35, 1.2), p["soot"])
    # Upper (ivory) wall
    cube("WallUpper", (0, 1.1, 0), (1.2, 0.25, 1.2), p["ivory"])
    # Slate roof slab
    cube("Roof", (0, 1.45, 0), (1.25, 0.08, 1.25), p["slate"])
    # Stone chimney at rear
    cube("Chimney", (0, 1.75, -1.0), (0.18, 0.45, 0.18), p["basalt"])
    # Iron-banded oak doors south face (two halves)
    cube("DoorL", (-0.25, 0.6, 1.21), (0.22, 0.4, 0.02), p["oak"])
    cube("DoorR", (0.25, 0.6, 1.21), (0.22, 0.4, 0.02), p["oak"])
    # Iron bands across doors
    cube("DoorBand", (0, 0.85, 1.22), (0.5, 0.04, 0.01), p["iron"])
    # Stockpile bins outside south face
    cube("BinStone", (-0.85, 0.4, 1.6), (0.2, 0.2, 0.18), p["basalt"])
    cube("BinIron", (0.85, 0.4, 1.6), (0.2, 0.2, 0.18), p["iron"])


def build_barracks():
    """4x4 two-storey rectangular hall, cobalt banding, banner pole, oak door
    with iron chevron studs."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.9, 0.1, 1.9), p["basalt"])
    # Ground storey ivory walls
    cube("Floor1", (0, 0.85, 0), (1.75, 0.7, 1.75), p["ivory"])
    # Horizontal cobalt band at floor line between storeys
    for cx, cz, sx, sz in [(0, 1.78, 1.75, 0.02), (0, -1.78, 1.75, 0.02), (1.78, 0, 0.02, 1.75), (-1.78, 0, 0.02, 1.75)]:
        cube(f"CobaltBand_{cx}_{cz}", (cx, 1.6, cz), (sx, 0.06, sz), p["cobalt"])
    # Upper storey
    cube("Floor2", (0, 2.3, 0), (1.75, 0.65, 1.75), p["ivory"])
    # Slate roof slab
    cube("Roof", (0, 3.05, 0), (1.85, 0.1, 1.85), p["slate"])
    cube("RoofRidge", (0, 3.18, 0), (0.25, 0.06, 1.8), p["slate"])
    # Banner pole + cobalt banner on front gable
    cyl("BannerPole", 0.025, 1.0, (0, 3.7, 1.0), p["iron"], vertices=8)
    cube("Banner", (0.12, 3.8, 1.0), (0.005, 0.12, 0.18), p["cobalt"])
    cube("ChevronBar", (0.14, 3.86, 1.0), (0.003, 0.08, 0.025), p["silver"])
    # Oak door (south) with iron chevron studs
    cube("Door", (0, 0.5, 1.76), (0.28, 0.45, 0.02), p["oak"])
    for sy, sx in [(0.85, 0), (0.6, 0.15), (0.6, -0.15), (0.35, 0.25), (0.35, -0.25)]:
        cube(f"GateStud_{sy}_{sx}", (sx, sy, 1.78), (0.025, 0.025, 0.01), p["iron"])
    # Stone benches flanking door
    cube("BenchE", (0.7, 0.18, 2.0), (0.18, 0.08, 0.12), p["basalt"])
    cube("BenchW", (-0.7, 0.18, 2.0), (0.18, 0.08, 0.12), p["basalt"])


def build_archery():
    """4x4 long single-storey hall with arrow slits along front."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.9, 0.1, 1.9), p["basalt"])
    cube("Hall", (0, 0.8, 0), (1.75, 0.6, 1.75), p["ivory"])
    cube("Roof", (0, 1.55, 0), (1.85, 0.1, 1.85), p["slate"])
    cube("RoofRidge", (0, 1.7, 0), (0.25, 0.08, 1.75), p["slate"])
    # Arrow slits along front (south face)
    for sx in [-1.3, -0.65, 0.0, 0.65, 1.3]:
        cube(f"Slit_{sx}", (sx, 0.95, 1.76), (0.03, 0.25, 0.015), p["soot"])
    # Banner pole at rear gable
    cyl("BannerPole", 0.025, 0.9, (0, 2.05, -1.5), p["iron"], vertices=8)
    cube("Banner", (0.1, 2.15, -1.5), (0.005, 0.1, 0.15), p["cobalt"])
    cube("ChevronBar", (0.12, 2.2, -1.5), (0.003, 0.07, 0.022), p["silver"])
    # Target butts outside front
    cyl("TargetButt_E", 0.18, 0.4, (1.0, 0.4, 2.2), p["oak"], vertices=12, rotation=(math.pi / 2, 0, 0))
    cyl("TargetButt_W", 0.18, 0.4, (-1.0, 0.4, 2.2), p["oak"], vertices=12, rotation=(math.pi / 2, 0, 0))
    # Open front door
    cube("Door", (0, 0.55, 1.76), (0.3, 0.4, 0.02), p["oak"])


def build_stable():
    """4x4 long low limestone hall with six oak half-doors south."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.9, 0.1, 1.9), p["basalt"])
    cube("Hall", (0, 0.75, 0), (1.75, 0.55, 1.75), p["ivory"])
    cube("Roof", (0, 1.42, 0), (1.85, 0.08, 1.85), p["slate"])
    # Six oak half-doors along south face (3 visible front-row)
    for i, sx in enumerate([-1.4, -0.84, -0.28, 0.28, 0.84, 1.4]):
        cube(f"HalfDoor_{i}", (sx, 0.5, 1.76), (0.22, 0.3, 0.02), p["oak"])
        cube(f"DoorBand_{i}", (sx, 0.65, 1.78), (0.22, 0.025, 0.005), p["iron"])
    # Saddle rack near front door (small wooden box)
    cube("SaddleRack", (-1.5, 0.35, 2.05), (0.2, 0.15, 0.1), p["oak"])


def build_tower():
    """3x3 tall narrow basalt shaft with ivory limestone crenellated capstone."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.4, 0.1, 1.4), p["basalt"])
    # Basalt shaft
    cube("Shaft", (0, 1.6, 0), (0.6, 1.5, 0.6), p["basalt"])
    # Ivory capstone
    cube("Capstone", (0, 3.2, 0), (0.75, 0.15, 0.75), p["ivory"])
    crenellate("CapCren", 0, 0, 0.75, 0.75, 3.35, p["ivory"], count_per_side=2)
    # Cobalt accent under crenels
    cube("CobaltAccent", (0, 3.32, 0), (0.78, 0.03, 0.78), p["cobalt"])
    # Narrow firing slot 2/3 up
    cube("Slot", (0, 2.5, 0.61), (0.05, 0.3, 0.015), p["soot"])
    # Pennant pole
    cyl("PennantPole", 0.02, 0.6, (0, 3.85, 0), p["iron"], vertices=6)
    cube("Pennant", (0.07, 3.95, 0), (0.005, 0.07, 0.1), p["cobalt"])
    cube("ChevronBar", (0.08, 4.0, 0), (0.003, 0.05, 0.015), p["silver"])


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
    """Collapse all mesh objects sharing a material into one mesh per material.
    Drastically reduces node count and per-instance overhead at runtime — without
    this each building would spawn 30-70 MeshInstance3D nodes in Godot."""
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


def export_current(name: str):
    os.makedirs(BLEND_DIR, exist_ok=True)
    join_by_material()
    blend_path = os.path.join(BLEND_DIR, f"{name}.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path, copy=True)
    print(f"[dardanor] wrote {blend_path}")


def main():
    for name, builder in BUILDERS.items():
        print(f"[dardanor] building {name}…")
        builder()
        export_current(name)
    sys.exit(0)


if __name__ == "__main__":
    main()

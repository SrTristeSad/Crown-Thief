"""Build the seven Ashen faction buildings as .blend files.

Run headless:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/build_ashen_buildings.py

Per docs/factions/ashen.md:
- Tall narrow, tiered-terrace builds (vertical, not spread out)
- Volcanic basalt foundations + pale tuff stone walls
- Bone-fetter strips at structural floor lines (each strip inscribed with a name)
- Copper door fittings, never iron
- Deep low arched entrances; building floors step *down* below ground level
- Brazier-shafts on every roof emitting slow ember glow
- Flat or shallow-domed roofs, used as secondary courtyards
- Palette: Violet #5a2f6e, Bone Cream #cbc4b4, Ember Coal #a14a2c, Ash Grey #6e6068

Authoring convention: (x, y_up, z_depth). Helpers swap to Blender Z-up.
"""
from __future__ import annotations

import math
import os
import sys

import bpy

FACTION_ID = "ashen"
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
        "violet": mat("MourningViolet", rgba("#5a2f6e"), roughness=0.85),
        "bone": mat("BoneCream", rgba("#cbc4b4"), roughness=0.7),
        "ember": mat("EmberCoal", rgba("#a14a2c"), roughness=0.55, emission=4.0),
        "ash": mat("AshGrey", rgba("#6e6068"), roughness=0.95),
        "basalt": mat("VolcanicBasalt", rgba("#2a242c"), roughness=0.9),
        "tuff": mat("PaleTuff", rgba("#b8b0a2"), roughness=0.95),
        "copper": mat("Copper", rgba("#b87333"), roughness=0.45, metallic=0.8),
        "wool": mat("BlackWool", rgba("#1a1218"), roughness=1.0),
    }


def brazier_shaft(name, xz, base_y, h, p):
    cx, cz = xz
    cyl(f"{name}_shaft", 0.04, h, (cx, base_y + h / 2, cz), p["basalt"], vertices=8)
    cyl(f"{name}_bowl", 0.07, 0.05, (cx, base_y + h + 0.04, cz), p["copper"], vertices=8)
    cyl(f"{name}_ember", 0.05, 0.04, (cx, base_y + h + 0.08, cz), p["ember"], vertices=6)


def bone_fetter_strip(name, center, scale, p):
    """Thin bone-cream horizontal strip used at floor lines."""
    cube(name, center, scale, p["bone"])


# -----------------------------------------------------------------------------
# Buildings
# -----------------------------------------------------------------------------

def build_keep():
    """6x6. Tall narrow 5-storey tuff keep with stepped recess, bone-fetter strips
    at every floor line, copper double doors, two violet banners, brazier-shafts."""
    reset_scene()
    p = palette()
    # Basalt foundation (sunken — building steps DOWN)
    cube("Foundation", (0, 0.15, 0), (2.7, 0.15, 2.7), p["basalt"])
    # 5 tiered storeys (each slightly recessed)
    storey_h = 0.95
    base_w = 2.3
    for s in range(5):
        w = base_w * (1.0 - 0.07 * s)
        cy = 0.45 + s * storey_h
        cube(f"Storey_{s}", (0, cy, 0), (w, storey_h / 2, w), p["tuff"])
        # Bone-fetter strip at this storey's floor line
        for face_z in (w + 0.01, -(w + 0.01)):
            bone_fetter_strip(f"Fetter_{s}_z{face_z:.2f}", (0, cy - storey_h / 2 + 0.05, face_z), (w, 0.04, 0.02), p)
        for face_x in (w + 0.01, -(w + 0.01)):
            bone_fetter_strip(f"Fetter_{s}_x{face_x:.2f}", (face_x, cy - storey_h / 2 + 0.05, 0), (0.02, 0.04, w), p)
        # Brazier-shaft on each storey's roof corner
        brazier_shaft(f"BrazierS{s}", (w * 0.85, w * 0.85), cy + storey_h / 2, 0.25, p)
    # Low arched entry — deep, with copper door (south face)
    cube("EntryRecess", (0, 0.65, 2.3), (0.6, 0.55, 0.15), p["basalt"])  # dark recess
    cube("CopperDoor", (0, 0.6, 2.42), (0.55, 0.5, 0.03), p["copper"])
    # Two violet banners flanking entrance
    for side, sx in (("E", 0.9), ("W", -0.9)):
        cyl(f"BannerPole_{side}", 0.025, 1.1, (sx, 0.95, 2.4), p["basalt"], vertices=8)
        cube(f"Banner_{side}", (sx + 0.1, 1.2, 2.4), (0.005, 0.45, 0.18), p["violet"])
        cube(f"BannerRing_{side}", (sx + 0.11, 1.2, 2.4), (0.003, 0.1, 0.1), p["bone"])


def build_farm():
    """3x3. Half-buried clay-tuff dwelling, flat roof drying-bed, brazier-shafts,
    bone-fetter posts holding leather windbreak."""
    reset_scene()
    p = palette()
    # Basalt sunken foundation
    cube("Foundation", (0, 0.1, 0), (1.3, 0.1, 1.3), p["basalt"])
    # Half-buried (low) tuff dwelling
    cube("Dwelling", (0, 0.5, 0), (1.1, 0.4, 1.1), p["tuff"])
    # Flat roof drying-bed
    cube("Roof", (0, 0.95, 0), (1.2, 0.04, 1.2), p["ash"])
    # Drying crops scattered on roof
    for j, (rx, rz) in enumerate(((0.4, 0.4), (-0.4, 0.4), (0.4, -0.4), (-0.4, -0.4), (0, 0))):
        cube(f"CropPile_{j}", (rx, 1.0, rz), (0.15, 0.03, 0.15), p["bone"])
    # Two brazier-shafts at corners
    brazier_shaft("BrazierE", (1.05, 1.05), 0.95, 0.4, p)
    brazier_shaft("BrazierW", (-1.05, 1.05), 0.95, 0.4, p)
    # Two bone-fetter posts holding leather windbreak
    cyl("FetterPostE", 0.04, 0.8, (0.6, 0.5, 1.35), p["bone"], vertices=6)
    cyl("FetterPostW", 0.04, 0.8, (-0.6, 0.5, 1.35), p["bone"], vertices=6)
    cube("Windbreak", (0, 0.65, 1.35), (0.6, 0.3, 0.02), p["wool"])
    # Copper door (south)
    cube("Door", (0, 0.45, 1.11), (0.2, 0.3, 0.02), p["copper"])


def build_mine():
    """3x3. Tuff-walled vent-shaft pit fenced with bone-fetter posts, copper ore
    stacks, clay-domed bloomery."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.3, 0.1, 1.3), p["basalt"])
    # Tuff ring (low wall) around pit
    for i in range(16):
        ang = 2 * math.pi * i / 16
        x = 0.55 * math.cos(ang)
        z = 0.55 * math.sin(ang)
        cube(f"RingBlock_{i:02d}", (x, 0.35, z), (0.12, 0.25, 0.12), p["tuff"])
    # Dark pit (vent shaft)
    cyl("Pit", 0.48, 0.4, (0, 0.4, 0), p["basalt"], vertices=14)
    # Bone-fetter posts around the pit (4 cardinal)
    for j, (fx, fz) in enumerate(((0.85, 0), (-0.85, 0), (0, 0.85), (0, -0.85))):
        cyl(f"FetterPost_{j}", 0.04, 0.6, (fx, 0.5, fz), p["bone"], vertices=6)
    # Clay-domed bloomery beside pit
    cyl("BloomeryBase", 0.25, 0.3, (0.95, 0.3, 0), p["tuff"], vertices=12)
    cone("BloomeryDome", 0.25, 0.04, 0.3, (0.95, 0.6, 0), p["tuff"], vertices=12)
    cyl("BloomeryEmber", 0.06, 0.04, (0.95, 0.46, 0), p["ember"], vertices=8)
    # Copper ore stacks
    for j, (sx, sz) in enumerate(((-0.95, 0.4), (-0.95, -0.4))):
        cube(f"OreStack_{j}", (sx, 0.32, sz), (0.16, 0.22, 0.16), p["copper"])


def build_barracks():
    """4x4. Long low tuff hall partly buried, deep arched entry, copper-banded door,
    bone-fetter weapon racks, two slow braziers flanking entry."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.9, 0.1, 1.9), p["basalt"])
    # Long low tuff hall
    cube("Hall", (0, 0.7, 0), (1.75, 0.55, 1.75), p["tuff"])
    # Slightly recessed second storey (small step-back)
    cube("HallTop", (0, 1.32, 0), (1.6, 0.07, 1.6), p["tuff"])
    # Flat roof drying-bed surface
    cube("Roof", (0, 1.43, 0), (1.65, 0.04, 1.65), p["ash"])
    # Bone-fetter strips at floor lines
    for face_z in (1.76, -1.76):
        bone_fetter_strip(f"Fetter_z{face_z:.2f}", (0, 1.27, face_z), (1.6, 0.04, 0.02), p)
    for face_x in (1.76, -1.76):
        bone_fetter_strip(f"Fetter_x{face_x:.2f}", (face_x, 1.27, 0), (0.02, 0.04, 1.6), p)
    # Deep arched entry recess
    cube("EntryRecess", (0, 0.55, 1.6), (0.5, 0.45, 0.18), p["basalt"])
    # Copper-banded door
    cube("CopperDoor", (0, 0.5, 1.78), (0.45, 0.4, 0.02), p["copper"])
    cube("DoorBand1", (0, 0.6, 1.79), (0.45, 0.04, 0.005), p["copper"])
    cube("DoorBand2", (0, 0.4, 1.79), (0.45, 0.04, 0.005), p["copper"])
    # Two braziers flanking entry
    for side, sx in (("E", 0.85), ("W", -0.85)):
        cyl(f"Brazier_{side}_post", 0.04, 0.5, (sx, 0.35, 1.85), p["basalt"], vertices=8)
        cyl(f"Brazier_{side}_bowl", 0.13, 0.08, (sx, 0.64, 1.85), p["copper"], vertices=10)
        cyl(f"Brazier_{side}_ember", 0.1, 0.07, (sx, 0.7, 1.85), p["ember"], vertices=8)
    # Bone-fetter weapon racks (wall along east face)
    cube("Rack_E", (1.78, 0.55, 0.5), (0.02, 0.35, 0.6), p["bone"])
    for j, sz in enumerate((0.2, 0.5, 0.8)):
        cube(f"RackWeapon_{j}", (1.79, 0.55, sz - 0.4), (0.005, 0.32, 0.025), p["ash"])
    # Banner pole + violet banner with bone ring at rear
    cyl("BannerPole", 0.04, 1.6, (0, 0.8, -1.85), p["basalt"], vertices=8)
    cube("Banner", (0.12, 1.2, -1.85), (0.005, 0.4, 0.22), p["violet"])
    cube("BannerRing", (0.13, 1.2, -1.85), (0.003, 0.12, 0.12), p["bone"])
    # Brazier-shafts on roof corners
    brazier_shaft("Roof_NE", (1.55, 1.55), 1.47, 0.3, p)
    brazier_shaft("Roof_SW", (-1.55, -1.55), 1.47, 0.3, p)


def build_archery():
    """4x4. Tuff-walled long range, partly open at front, pyre training-pits."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.9, 0.1, 1.9), p["basalt"])
    # Hall: rear half is walled, front half has just low half-wall + roof posts
    cube("RearWall", (0, 0.7, -0.85), (1.75, 0.55, 0.9), p["tuff"])
    cube("HalfWall_E", (1.65, 0.4, 0.4), (0.1, 0.25, 1.1), p["tuff"])
    cube("HalfWall_W", (-1.65, 0.4, 0.4), (0.1, 0.25, 1.1), p["tuff"])
    cube("HalfWall_F", (0, 0.4, 1.65), (1.5, 0.25, 0.1), p["tuff"])
    # Roof posts (4 around front opening)
    for j, (sx, sz) in enumerate(((1.6, 1.5), (-1.6, 1.5), (1.6, -0.85), (-1.6, -0.85))):
        cyl(f"RoofPost_{j}", 0.05, 1.1, (sx, 0.95, sz), p["basalt"], vertices=6)
    # Flat roof
    cube("Roof", (0, 1.55, 0), (1.85, 0.05, 1.85), p["ash"])
    # Bone-fetter strip at roof line
    bone_fetter_strip("FetterFront", (0, 1.48, 1.78), (1.5, 0.04, 0.02), p)
    # Pyre training-pits in front (3 small earth fire-pits)
    for j, sx in enumerate((-1.0, 0.0, 1.0)):
        cyl(f"PyrePit_{j}", 0.18, 0.1, (sx, 0.2, 2.05), p["basalt"], vertices=10)
        cyl(f"PyreEmber_{j}", 0.12, 0.08, (sx, 0.28, 2.05), p["ember"], vertices=8)
    # Bone-cream banner at rear
    cyl("BannerPole", 0.035, 1.6, (1.5, 0.8, -1.8), p["basalt"], vertices=8)
    cube("Banner", (1.6, 1.2, -1.8), (0.005, 0.35, 0.18), p["bone"])
    cube("BannerCharge", (1.61, 1.2, -1.8), (0.003, 0.1, 0.1), p["violet"])


def build_stable():
    """4x4. Half-buried covered hall with 6 stalls for Pale Chargers."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.9, 0.1, 1.9), p["basalt"])
    # Buried tuff hall
    cube("Hall", (0, 0.55, 0), (1.75, 0.4, 1.75), p["tuff"])
    # Flat ash roof
    cube("Roof", (0, 1.0, 0), (1.85, 0.05, 1.85), p["ash"])
    # Stall partitions (5 dividers between 6 stalls along south face)
    for j, sx in enumerate((-1.45, -0.87, -0.29, 0.29, 0.87, 1.45)):
        cube(f"StallDiv_{j}", (sx, 0.4, 1.76), (0.04, 0.3, 0.18), p["basalt"])
        # Bone fetter at gate
        cube(f"StallFetter_{j}", (sx, 0.4, 1.78), (0.05, 0.03, 0.005), p["bone"])
    # Two brazier-shafts on roof
    brazier_shaft("Roof_E", (1.55, 1.55), 1.05, 0.28, p)
    brazier_shaft("Roof_W", (-1.55, 1.55), 1.05, 0.28, p)
    # Banner at rear
    cyl("BannerPole", 0.03, 1.4, (0, 0.7, -1.85), p["basalt"], vertices=8)
    cube("Banner", (0.08, 1.05, -1.85), (0.005, 0.3, 0.18), p["violet"])
    cube("BannerRing", (0.09, 1.05, -1.85), (0.003, 0.1, 0.1), p["bone"])


def build_tower():
    """3x3. Tall narrow tuff shaft with brazier-crowned platform on top."""
    reset_scene()
    p = palette()
    cube("Foundation", (0, 0.1, 0), (1.3, 0.1, 1.3), p["basalt"])
    # Tall narrow shaft
    cube("Shaft", (0, 1.7, 0), (0.55, 1.6, 0.55), p["tuff"])
    # Bone-fetter strips at three intervals up the shaft
    for fy in (0.7, 1.7, 2.7):
        for face_z in (0.56, -0.56):
            bone_fetter_strip(f"Fetter_z{fy:.1f}_{face_z:.2f}", (0, fy, face_z), (0.55, 0.04, 0.02), p)
        for face_x in (0.56, -0.56):
            bone_fetter_strip(f"Fetter_x{fy:.1f}_{face_x:.2f}", (face_x, fy, 0), (0.02, 0.04, 0.55), p)
    # Platform / parapet at top
    cube("Platform", (0, 3.35, 0), (0.7, 0.06, 0.7), p["tuff"])
    # Brazier crown (large signal brazier)
    cyl("BrazierBowl", 0.35, 0.16, (0, 3.5, 0), p["copper"], vertices=14)
    cyl("BrazierFire", 0.28, 0.16, (0, 3.62, 0), p["ember"], vertices=12)
    # Copper door at base (south)
    cube("CopperDoor", (0, 0.55, 0.57), (0.18, 0.4, 0.02), p["copper"])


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
    print(f"[ashen] wrote {blend_path}")


def main():
    for name, builder in BUILDERS.items():
        print(f"[ashen] building {name}…")
        builder()
        export_current(name)
    sys.exit(0)


if __name__ == "__main__":
    main()

"""Build Mirgath capital (Daorson keep) and export to GLB.

Run headless:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/build_daorson_keep.py

Lore constraints (docs/factions/mirgath.md):
- Round / oval footprints (no right angles)
- Conical / domed roofs
- Marsh hummock base raised ~2m
- Sharpened oak palisade ring, clay-daubed
- Central reed-thatched hall on stilts with bone finial
- Jaw-arch gate of two upturned posts
- Two large fire pits flanking gate
- Palette: Rust #a13b29, Black #1f1614, Bone #d8c8a4, Iron-green #3d4a3b
"""
from __future__ import annotations

import math
import os
import sys

import bpy

OUTPUT_PATH = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "assets", "factions", "mirgath", "landmarks", "daorson_keep.blend"))


def rgba(hex_str: str, a: float = 1.0):
    h = hex_str.lstrip("#")
    r = int(h[0:2], 16) / 255.0
    g = int(h[2:4], 16) / 255.0
    b = int(h[4:6], 16) / 255.0
    return (r, g, b, a)


def make_material(name: str, color, roughness: float = 0.9, metallic: float = 0.0, emission_strength: float = 0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is None:
        return mat
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission_strength > 0.0 and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = color
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_cylinder(name, radius, depth, location=(0, 0, 0), rotation=(0, 0, 0), vertices=24, material=None):
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=depth, location=location, rotation=rotation, vertices=vertices)
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    if material:
        obj.data.materials.append(material)
    return obj


def add_cone(name, radius1, radius2, depth, location=(0, 0, 0), rotation=(0, 0, 0), vertices=24, material=None):
    bpy.ops.mesh.primitive_cone_add(radius1=radius1, radius2=radius2, depth=depth, location=location, rotation=rotation, vertices=vertices)
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    if material:
        obj.data.materials.append(material)
    return obj


def add_cube(name, size, location=(0, 0, 0), scale=(1, 1, 1), rotation=(0, 0, 0), material=None):
    bpy.ops.mesh.primitive_cube_add(size=size, location=location, rotation=rotation)
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.scale = scale
    if material:
        obj.data.materials.append(material)
    return obj


def clear_scene():
    # Wipe everything we shouldn't keep so the export is just our build.
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for block in list(bpy.data.materials):
        bpy.data.materials.remove(block, do_unlink=True)
    for block in list(bpy.data.meshes):
        bpy.data.meshes.remove(block, do_unlink=True)


def build():
    clear_scene()

    # Materials
    rust = make_material("RustRed", rgba("#a13b29"), roughness=0.85)
    soot = make_material("ScorchedBlack", rgba("#1f1614"), roughness=0.95)
    bone = make_material("BoneCream", rgba("#d8c8a4"), roughness=0.75)
    iron = make_material("MarshIron", rgba("#3d4a3b"), roughness=0.55, metallic=0.6)
    oak = make_material("ClayDaubedOak", rgba("#7a3a22"), roughness=0.95)  # red clay over oak
    thatch = make_material("ReedThatch", rgba("#8a6a3a"), roughness=1.0)
    mud = make_material("MarshHummock", rgba("#3a2f24"), roughness=1.0)
    ember = make_material("FireEmber", rgba("#ff5018"), roughness=0.6, emission_strength=4.0)

    # 1. Marsh hummock — wide low oval (use two cylinders for a slightly oval feel)
    add_cylinder("MarshHummock", radius=16.0, depth=2.0, location=(0, 0, 1.0), vertices=32, material=mud)

    # 2. Outer palisade ring — ~20 sharpened oak posts around r=12
    post_count = 22
    palisade_r = 12.0
    for i in range(post_count):
        angle = 2 * math.pi * i / post_count
        # Skip 3 posts on the south arc for the gate opening
        # South is at angle = 1.5*pi (i.e. -y direction in Blender). Skip i=15,16,17 (close to 1.5pi)
        if i in (15, 16, 17):
            continue
        x = palisade_r * math.cos(angle)
        y = palisade_r * math.sin(angle)
        # Post body
        add_cylinder(f"PalisadePost_{i:02d}", radius=0.35, depth=5.0, location=(x, y, 4.5), vertices=8, material=oak)
        # Sharpened tip cone
        add_cone(f"PalisadeTip_{i:02d}", radius1=0.35, radius2=0.0, depth=0.7, location=(x, y, 7.35), vertices=8, material=oak)

    # 3. Central reed-thatched hall (on hummock, raised slightly on implicit stilts)
    # Stilts
    stilt_r = 4.5
    for i in range(6):
        angle = 2 * math.pi * i / 6
        sx = stilt_r * math.cos(angle)
        sy = stilt_r * math.sin(angle)
        add_cylinder(f"Stilt_{i}", radius=0.3, depth=2.5, location=(sx, sy, 3.25), vertices=8, material=oak)

    # Hall body (cylinder)
    add_cylinder("Hall", radius=5.0, depth=4.5, location=(0, 0, 6.75), vertices=20, material=thatch)
    # Reed thatch conical roof
    add_cone("HallRoof", radius1=5.6, radius2=0.6, depth=5.0, location=(0, 0, 11.5), vertices=20, material=thatch)
    # Roof cap (small cylinder at peak)
    add_cylinder("RoofCap", radius=0.4, depth=0.6, location=(0, 0, 14.0), vertices=8, material=oak)
    # Bone finial — small white cone at top
    add_cone("BoneFinial", radius1=0.35, radius2=0.0, depth=1.6, location=(0, 0, 15.1), vertices=8, material=bone)

    # 4. Jaw-arch gate — two oak posts tilted inward forming an arch
    # Gate opens to south (negative Y). Posts tilted 25° inward toward each other.
    tilt = math.radians(25)
    gate_y = -14.0
    add_cylinder("GatePostE", radius=0.5, depth=6.5, location=(2.0, gate_y, 4.25), rotation=(tilt, 0, 0), vertices=10, material=oak)
    add_cylinder("GatePostW", radius=0.5, depth=6.5, location=(-2.0, gate_y, 4.25), rotation=(-tilt, 0, 0), vertices=10, material=oak)
    # Bone fetishes dangling at gate apex — small bone cones
    for j, x in enumerate((-1.5, -0.5, 0.5, 1.5)):
        add_cone(f"BoneFetish_{j}", radius1=0.15, radius2=0.0, depth=0.6, location=(x, gate_y, 6.8), rotation=(math.pi, 0, 0), vertices=6, material=bone)

    # 5. Two fire pits flanking the gate (just outside)
    add_cylinder("FirePit_E", radius=1.4, depth=0.6, location=(5.0, -13.0, 2.3), vertices=16, material=soot)
    add_cylinder("FireEmbers_E", radius=1.0, depth=0.5, location=(5.0, -13.0, 2.7), vertices=12, material=ember)
    add_cylinder("FirePit_W", radius=1.4, depth=0.6, location=(-5.0, -13.0, 2.3), vertices=16, material=soot)
    add_cylinder("FireEmbers_W", radius=1.0, depth=0.5, location=(-5.0, -13.0, 2.7), vertices=12, material=ember)

    # 6. Rust war-banners on tall poles inside the keep
    for j, (bx, by) in enumerate(((-6.0, 4.0), (6.0, 4.0))):
        add_cylinder(f"BannerPole_{j}", radius=0.1, depth=8.0, location=(bx, by, 6.0), vertices=8, material=iron)
        # Banner cloth (cube scaled flat)
        add_cube(f"Banner_{j}", size=2.0, location=(bx + 0.4, by, 8.5), scale=(0.04, 0.5, 1.1), material=rust)


def save_blend():
    os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUTPUT_PATH, copy=True)
    print(f"[daorson] wrote {OUTPUT_PATH}")


if __name__ == "__main__":
    build()
    save_blend()
    # blender --background returns exit code from python; use a clean exit.
    sys.exit(0)

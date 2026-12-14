"""Build the nine Dardanor unit models, rigged + animated, saved as .blend files.

Run headless:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/build_dardanor_units.py

Per docs/factions/dardanor.md:
- Primary cobalt #3b6db4, limestone ivory #e8e6da, Dardanor steel #a8b0bc,
  iron slate #7a808a, marshal gold #d6c47a, deep cobalt #1f3056.
- Boxy-upright silhouette: broad shoulders, rectangular shields, straight
  lines and right angles. Silver chevron charge. No glow, no curves except
  structural.

Units (heights match scripts/core/unit.gd procedural visuals — infantry
~1.6-1.8 m standing on y=0, cavalry ~2.0 m tall / ~2.2 m long body):
  mason              builder; leather apron, hammer, no armor
  footguard          sword + tall rectangular cobalt shield, silver chevron
  longbow_marshal    longbow, quiver, light armor, cobalt hood
  lance_knight       horse + rider, lance + small shield, cobalt caparison
  sunward_templar    elite: greatshield + blade, gold sunburst accents
  captain_lieutenant hero: cape, crested helm, sword raised-ready
  lance_orin         hero: young lancer on foot, lance + light cape
  marshal_theoda     hero: marshal's cloak, sword + banner-spear on back
  commander_bevan    hero: heaviest armor, command cape, greatsword

Rig: one Armature ("Rig") per unit, <=10 bones. Mesh parts are joined into
one object per bone and rigid bone-parented (no weight painting).
Animations: three actions on the armature named exactly "idle" (2.0 s loop),
"walk" (1.0 s loop), "attack" (0.8 s one-shot), each stashed on its own NLA
track (track name == action name) so Godot's importer exposes them. No root
motion — everything animates in place.

Authoring convention: positions/sizes below are in GODOT space (y up,
+z forward = the direction the unit faces). Godot (x, y, z) maps to
Blender (x, -z, y); Godot's .blend importer (glTF, +Y up) maps Blender
(x, y, z) -> Godot (x, z, -y), so the round trip is identity.
"""
from __future__ import annotations

import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

FACTION_ID = "dardanor"
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
BLEND_DIR = os.path.join(ROOT, "assets", "factions", FACTION_ID, "units")

FPS = 30
IDLE_END = 61   # 2.0 s loop
WALK_END = 31   # 1.0 s loop
ATTACK_END = 25  # 0.8 s one-shot

# Mesh parts get collected per bone name, then joined + bone-parented.
_PARTS: dict[str, list] = {}


# -----------------------------------------------------------------------------
# Axis conversion (Godot author space -> Blender)
# -----------------------------------------------------------------------------

def g2b(v):
    return (v[0], -v[2], v[1])


def g2b_scale(s):
    return (s[0], s[2], s[1])


def g2b_rot(r):
    # godot euler degrees (rx, ry, rz) -> blender euler radians.
    # godot X -> blender X, godot Y -> blender Z, godot Z -> blender -Y.
    # Safe for the single-axis rotations used here.
    return (math.radians(r[0]), math.radians(-r[2]), math.radians(r[1]))


# -----------------------------------------------------------------------------
# Materials
# -----------------------------------------------------------------------------

def rgba(hex_str: str, a: float = 1.0):
    h = hex_str.lstrip("#")
    return (int(h[0:2], 16) / 255, int(h[2:4], 16) / 255, int(h[4:6], 16) / 255, a)


def mat(name, color, roughness=0.9, metallic=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
    return m


def palette():
    return {
        "cobalt": mat("Cobalt", rgba("#3b6db4"), 0.85),
        "deep_cobalt": mat("DeepCobalt", rgba("#1f3056"), 0.85),
        "ivory": mat("LimestoneIvory", rgba("#e8e6da"), 0.88),
        "steel": mat("DardanorSteel", rgba("#a8b0bc"), 0.45, metallic=0.8),
        "iron": mat("IronSlate", rgba("#7a808a"), 0.55, metallic=0.7),
        "gold": mat("MarshalGold", rgba("#d6c47a"), 0.4, metallic=0.8),
        "silver": mat("Silver", rgba("#dadddf"), 0.35, metallic=0.85),
        "leather": mat("Leather", rgba("#5a3d28"), 0.95),
        "dark_leather": mat("DarkLeather", rgba("#3a2a1c"), 0.95),
        "wood": mat("Oak", rgba("#7a5a36"), 0.9),
        "skin": mat("SkinOlive", rgba("#c89a72"), 0.9),
        "hair_brown": mat("HairBrown", rgba("#3a261a"), 0.95),
        "hair_grey": mat("HairGrey", rgba("#8d8d8d"), 0.95),
        "wool": mat("DarkWool", rgba("#4a4a50"), 0.95),
        "horse": mat("HorseBrown", rgba("#4e3a28"), 0.92),
        "string": mat("BowString", rgba("#d8d4c4"), 0.9),
    }


# -----------------------------------------------------------------------------
# Primitive helpers (author in Godot space; track bone assignment)
# -----------------------------------------------------------------------------

def _register(obj, bone):
    _PARTS.setdefault(bone, []).append(obj)
    return obj


def gbox(name, loc, half, material, rot=(0, 0, 0), bone="spine"):
    """Box at godot loc with godot HALF extents (matches buildings pipeline)."""
    bpy.ops.mesh.primitive_cube_add(size=2.0, location=g2b(loc), rotation=g2b_rot(rot))
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.scale = g2b_scale(half)
    if material:
        obj.data.materials.append(material)
    return _register(obj, bone)


def gcyl(name, radius, depth, loc, material, axis="y", vertices=10, tilt=0.0,
         brot=None, bone="spine"):
    """Cylinder. axis='y' upright, 'z' along godot forward, 'x' sideways.
    tilt (deg) pitches a 'z' cylinder upward. brot overrides blender euler."""
    if brot is not None:
        rot = brot
    elif axis == "y":
        rot = (0.0, 0.0, 0.0)
    elif axis == "z":
        rot = (math.pi / 2 - math.radians(tilt), 0.0, 0.0)
    else:  # x
        rot = (0.0, math.pi / 2, 0.0)
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=depth,
                                        location=g2b(loc), rotation=rot,
                                        vertices=vertices)
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    if material:
        obj.data.materials.append(material)
    return _register(obj, bone)


def gcone(name, r1, r2, depth, loc, material, vertices=10, brot=(0, 0, 0), bone="spine"):
    bpy.ops.mesh.primitive_cone_add(radius1=r1, radius2=r2, depth=depth,
                                    location=g2b(loc), rotation=brot,
                                    vertices=vertices)
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    if material:
        obj.data.materials.append(material)
    return _register(obj, bone)


def chevron(prefix, center, bar_half, material, bone, spread=32.0, gap=0.045):
    """Apex-up silver chevron (two mirrored bars) on a +z-facing surface."""
    x, y, z = center
    gbox(f"{prefix}_L", (x - gap, y, z), bar_half, material, rot=(0, 0, -spread), bone=bone)
    gbox(f"{prefix}_R", (x + gap, y, z), bar_half, material, rot=(0, 0, spread), bone=bone)


def sunburst(prefix, center, r_disc, ray_len, material, bone, rays=8):
    """Flat geometric gold sunburst: disc + radiating bars (no glow)."""
    x, y, z = center
    gcyl(f"{prefix}_disc", r_disc, 0.018, (x, y, z), material, axis="z",
         vertices=12, bone=bone)
    for i in range(rays):
        a = 2.0 * math.pi * i / rays
        rx = x + math.cos(a) * (r_disc + ray_len * 0.75)
        ry = y + math.sin(a) * (r_disc + ray_len * 0.75)
        gbox(f"{prefix}_ray{i}", (rx, ry, z), (0.011, ray_len * 0.5, 0.009),
             material, rot=(0, 0, math.degrees(a) - 90.0), bone=bone)


def lance(prefix, center, length, tilt_up, radius, shaft_mat, tip_mat, bone):
    """Lance shaft + steel tip, pointing godot +z, pitched up by tilt_up deg."""
    t = math.radians(tilt_up)
    d = (0.0, math.sin(t), math.cos(t))
    gcyl(f"{prefix}_shaft", radius, length, center, shaft_mat, axis="z",
         tilt=tilt_up, vertices=8, bone=bone)
    tip_c = (center[0], center[1] + d[1] * (length / 2 + 0.07),
             center[2] + d[2] * (length / 2 + 0.07))
    gcone(f"{prefix}_tip", radius * 1.7, 0.0, 0.16, tip_c, tip_mat, vertices=8,
          brot=(math.pi / 2 - t, 0, 0), bone=bone)
    return d


# -----------------------------------------------------------------------------
# Scene / armature
# -----------------------------------------------------------------------------

def reset_scene():
    global _PARTS
    _PARTS = {}
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for coll in (bpy.data.actions, bpy.data.materials, bpy.data.meshes, bpy.data.armatures):
        for block in list(coll):
            coll.remove(block)
    bpy.context.scene.render.fps = FPS
    bpy.context.scene.frame_set(1)


def make_armature(bone_list):
    """bone_list: (name, head_godot, tail_godot, parent_name)."""
    arm_data = bpy.data.armatures.new("Rig")
    arm_obj = bpy.data.objects.new("Rig", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = arm_obj
    arm_obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    made = {}
    for name, head, tail, parent in bone_list:
        eb = arm_data.edit_bones.new(name)
        eb.head = g2b(head)
        eb.tail = g2b(tail)
        if parent:
            eb.parent = made[parent]
        made[name] = eb
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "XYZ"
    return arm_obj


def humanoid_bones(s=1.0, hip=0.14, shoulder=0.31):
    return [
        ("root", (0, 0, 0), (0, 0.25, 0), None),
        ("spine", (0, 0.90 * s, 0), (0, 1.34 * s, 0), "root"),
        ("head", (0, 1.38 * s, 0), (0, 1.66 * s, 0), "spine"),
        ("arm_L", (-shoulder, 1.30 * s, 0), (-shoulder - 0.04, 0.84 * s, 0), "spine"),
        ("arm_R", (shoulder, 1.30 * s, 0), (shoulder + 0.04, 0.84 * s, 0), "spine"),
        ("leg_L", (-hip, 0.90 * s, 0), (-hip, 0.05, 0), "root"),
        ("leg_R", (hip, 0.90 * s, 0), (hip, 0.05, 0), "root"),
    ]  # 7 bones


def cavalry_bones():
    return [
        ("root", (0, 0, 0), (0, 0.25, 0), None),
        ("horse_body", (0, 0.90, -0.75), (0, 0.90, 0.75), "root"),
        ("horse_head", (0, 1.00, 0.70), (0, 1.35, 1.05), "horse_body"),
        ("legs_F", (0, 0.78, 0.48), (0, 0.06, 0.48), "horse_body"),
        ("legs_B", (0, 0.78, -0.48), (0, 0.06, -0.48), "horse_body"),
        ("rider_spine", (0, 1.20, -0.05), (0, 1.65, -0.05), "horse_body"),
        ("rider_head", (0, 1.67, -0.05), (0, 1.93, -0.05), "rider_spine"),
        ("arm_L", (-0.26, 1.60, -0.05), (-0.29, 1.22, -0.05), "rider_spine"),
        ("arm_R", (0.26, 1.60, -0.05), (0.29, 1.22, -0.05), "rider_spine"),
    ]  # 9 bones


def join_parts_and_parent(arm_obj):
    """Join all parts sharing a bone into one mesh, then rigid bone-parent."""
    for bone_name, objs in _PARTS.items():
        objs = [o for o in objs if o.name in bpy.data.objects]
        if not objs:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        if len(objs) > 1:
            bpy.ops.object.join()
        merged = bpy.context.view_layer.objects.active
        merged.name = f"Geo_{bone_name}"
        # rigid bone parenting, preserving world transform
        merged.parent = arm_obj
        merged.parent_type = "BONE"
        merged.parent_bone = bone_name
        b = arm_obj.data.bones[bone_name]
        bone_mat = arm_obj.matrix_world @ b.matrix_local @ Matrix.Translation(Vector((0, b.length, 0)))
        merged.matrix_parent_inverse = bone_mat.inverted()


# -----------------------------------------------------------------------------
# Animation helpers
# -----------------------------------------------------------------------------

def reset_pose(arm_obj):
    for pb in arm_obj.pose.bones:
        pb.location = (0, 0, 0)
        pb.rotation_euler = (0, 0, 0)
        pb.scale = (1, 1, 1)


def new_action(arm_obj, name):
    ad = arm_obj.animation_data or arm_obj.animation_data_create()
    act = bpy.data.actions.new(name)
    ad.action = act
    if hasattr(act, "slots"):  # Blender 4.4+ slotted actions
        slot = act.slots.new(id_type="OBJECT", name=arm_obj.name)
        ad.action_slot = slot
    return act


def key(arm_obj, frame, bone, rot=None, loc=None):
    # Keys are shifted to be 0-based so the exported glTF animation length is
    # exactly (frames-1)/FPS with no padded hold frame.
    pb = arm_obj.pose.bones[bone]
    if rot is not None:
        pb.rotation_euler = tuple(math.radians(v) for v in rot)
        pb.keyframe_insert("rotation_euler", frame=frame - 1)
    if loc is not None:
        pb.location = loc
        pb.keyframe_insert("location", frame=frame - 1)


def stash(arm_obj, act):
    """Push an action onto its own NLA track so it survives into the .blend
    and Godot's importer (NLA-track or action mode) exposes it by name."""
    ad = arm_obj.animation_data
    track = ad.nla_tracks.new()
    track.name = act.name
    track.strips.new(act.name, int(act.frame_range[0]), act)


# Pose-sign cheat sheet (verified empirically):
#   down-pointing bones (arms, legs):  rot.x + = swing BACKWARD, - = FORWARD
#   up-pointing bones (root/spine/head): rot.x + = lean FORWARD (godot +z)
#                                        loc.y  = vertical, loc local space


def action_idle(arm, sway_bones=("arm_R", "arm_L")):
    reset_pose(arm)
    act = new_action(arm, "idle")
    for f, a in [(1, 0.0), (31, 1.0), (IDLE_END, 0.0)]:
        key(arm, f, "spine", rot=(1.6 * a, 0, 0), loc=(0, 0.014 * a, 0))
        key(arm, f, "head", rot=(-1.4 * a, 0, 0))
        if "arm_R" in sway_bones:
            key(arm, f, "arm_R", rot=(-3.5 * a, 0, 1.6 * a))
        if "arm_L" in sway_bones:
            key(arm, f, "arm_L", rot=(0, 0, -1.6 * a))
        key(arm, f, "root", loc=(0, 0, 0))
    stash(arm, act)


def action_walk(arm, leg_swing=26.0, arm_l=14.0, arm_r=10.0):
    # Frame 1/31 is the passing pose (limbs ~vertical) so the un-animated
    # default pose that Godot sees at import is near rest.
    reset_pose(arm)
    act = new_action(arm, "walk")
    for f, ph in [(1, 0.0), (8, 1.0), (16, 0.0), (23, -1.0), (WALK_END, 0.0)]:
        key(arm, f, "leg_L", rot=(-leg_swing * ph, 0, 0))
        key(arm, f, "leg_R", rot=(leg_swing * ph, 0, 0))
        key(arm, f, "arm_L", rot=(arm_l * ph, 0, 0))
        key(arm, f, "arm_R", rot=(-arm_r * ph, 0, 0))
        key(arm, f, "spine", rot=(4, 0, 0))
        key(arm, f, "head", rot=(-3, 0, 0))
    for f, up in [(1, 1.0), (8, -1.0), (16, 1.0), (23, -1.0), (WALK_END, 1.0)]:
        key(arm, f, "root", loc=(0, 0.012 * up, 0))
    stash(arm, act)


def action_attack(arm, style):
    reset_pose(arm)
    act = new_action(arm, "attack")
    E = ATTACK_END
    if style == "slash":
        for f, r in [(1, (0, 0, 0)), (7, (55, 0, -10)), (12, (-75, 0, 8)),
                     (17, (-45, 0, 5)), (E, (0, 0, 0))]:
            key(arm, f, "arm_R", rot=r)
        for f, x in [(1, 0), (7, -4), (12, 10), (17, 6), (E, 0)]:
            key(arm, f, "spine", rot=(x, 0, 0))
        for f, y in [(1, 0.0), (12, -0.02), (E, 0.0)]:
            key(arm, f, "root", loc=(0, y, 0))
    elif style == "thrust":
        for f, r in [(1, (0, 0, 0)), (8, (35, 0, 0)), (13, (-50, 0, 0)),
                     (18, (-30, 0, 0)), (E, (0, 0, 0))]:
            key(arm, f, "arm_R", rot=r)
        for f, x in [(1, 0), (8, -5), (13, 12), (E, 0)]:
            key(arm, f, "spine", rot=(x, 0, 0))
        for f, y in [(1, 0.0), (13, -0.02), (E, 0.0)]:
            key(arm, f, "root", loc=(0, y, 0))
    elif style == "hammer":
        for f, r in [(1, (0, 0, 0)), (9, (80, 0, -6)), (14, (-55, 0, 4)),
                     (18, (-55, 0, 4)), (E, (0, 0, 0))]:
            key(arm, f, "arm_R", rot=r)
        for f, x in [(1, 0), (9, -6), (14, 14), (18, 12), (E, 0)]:
            key(arm, f, "spine", rot=(x, 0, 0))
        for f, y in [(1, 0.0), (14, -0.03), (E, 0.0)]:
            key(arm, f, "root", loc=(0, y, 0))
    elif style == "bow":
        for f, r in [(1, (0, 0, 0)), (8, (-50, 0, 0)), (15, (-50, 0, 0)),
                     (18, (-48, 0, 0)), (E, (0, 0, 0))]:
            key(arm, f, "arm_L", rot=r)  # bow arm raises forward
        for f, r in [(1, (0, 0, 0)), (8, (-40, 0, 6)), (15, (28, 0, 10)),
                     (17, (38, 0, 10)), (E, (0, 0, 0))]:
            key(arm, f, "arm_R", rot=r)  # draw hand: reach, draw, release
        for f, r in [(1, (0, 0, 0)), (8, (2, -6, 0)), (17, (2, -6, 0)), (E, (0, 0, 0))]:
            key(arm, f, "spine", rot=r)
        for f, r in [(1, (0, 0, 0)), (8, (-3, 0, 0)), (17, (-3, 0, 0)), (E, (0, 0, 0))]:
            key(arm, f, "head", rot=r)
    elif style == "greatsword":
        for f, r in [(1, (0, 0, 0)), (9, (60, 0, -8)), (15, (-70, 0, 6)),
                     (19, (-50, 0, 4)), (E, (0, 0, 0))]:
            key(arm, f, "arm_R", rot=r)
            key(arm, f, "arm_L", rot=r)
        for f, x in [(1, 0), (9, -8), (15, 14), (E, 0)]:
            key(arm, f, "spine", rot=(x, 0, 0))
        for f, y in [(1, 0.0), (15, -0.035), (E, 0.0)]:
            key(arm, f, "root", loc=(0, y, 0))
    stash(arm, act)


def humanoid_actions(arm, style, leg_swing=26.0, arm_l=14.0, arm_r=10.0):
    action_idle(arm)
    action_walk(arm, leg_swing=leg_swing, arm_l=arm_l, arm_r=arm_r)
    action_attack(arm, style)
    arm.animation_data.action = None
    reset_pose(arm)


def cavalry_actions(arm):
    # idle: breathing bob, head dip, rider sway
    reset_pose(arm)
    act = new_action(arm, "idle")
    for f, a in [(1, 0.0), (31, 1.0), (IDLE_END, 0.0)]:
        key(arm, f, "root", loc=(0, 0.012 * a, 0))
        key(arm, f, "horse_head", rot=(6 * a, 0, 0))
        key(arm, f, "rider_spine", rot=(1.5 * a, 0, 0), loc=(0, 0.008 * a, 0))
        key(arm, f, "arm_R", rot=(-3 * a, 0, 1.2 * a))
    stash(arm, act)
    # walk: front/back leg pairs alternate, rider bobs (frame 1 = passing pose)
    reset_pose(arm)
    act = new_action(arm, "walk")
    for f, ph in [(1, 0.0), (8, 1.0), (16, 0.0), (23, -1.0), (WALK_END, 0.0)]:
        key(arm, f, "legs_F", rot=(-30 * ph, 0, 0))
        key(arm, f, "legs_B", rot=(30 * ph, 0, 0))
        key(arm, f, "rider_spine", rot=(3, 0, 0))
    for f, up in [(1, 1.0), (8, -1.0), (16, 1.0), (23, -1.0), (WALK_END, 1.0)]:
        key(arm, f, "root", loc=(0, 0.01 * up, 0))
        key(arm, f, "horse_head", rot=(3 * up + 3, 0, 0))
    stash(arm, act)
    # attack: lance dip-thrust
    reset_pose(arm)
    act = new_action(arm, "attack")
    E = ATTACK_END
    for f, r in [(1, (0, 0, 0)), (6, (20, 0, 0)), (12, (-38, 0, 0)),
                 (18, (-22, 0, 0)), (E, (0, 0, 0))]:
        key(arm, f, "arm_R", rot=r)
    for f, x in [(1, 0), (12, 12), (E, 0)]:
        key(arm, f, "rider_spine", rot=(x, 0, 0))
    for f, x in [(1, 0), (12, 8), (E, 0)]:
        key(arm, f, "horse_head", rot=(x, 0, 0))
    for f, y in [(1, 0.0), (12, -0.02), (E, 0.0)]:
        key(arm, f, "root", loc=(0, y, 0))
    stash(arm, act)
    arm.animation_data.action = None
    reset_pose(arm)


# -----------------------------------------------------------------------------
# Shared body pieces
# -----------------------------------------------------------------------------

def body_base(p, s=1.0, torso=None, pelvis=None, legs=None, boots=None,
              arms=None, width=1.0):
    """Plain humanoid: pelvis, torso, legs+boots, arms+hands, neck+head."""
    torso = torso or p["ivory"]
    pelvis = pelvis or torso
    legs = legs or p["wool"]
    boots = boots or p["dark_leather"]
    arms = arms or torso
    w = width
    gbox("Pelvis", (0, 0.82 * s, 0), (0.17 * w, 0.09 * s, 0.12), pelvis, bone="root")
    gbox("Torso", (0, 1.10 * s, 0), (0.21 * w, 0.21 * s, 0.14), torso, bone="spine")
    for side, bone in [(-1, "leg_L"), (1, "leg_R")]:
        gbox(f"Leg{bone[-1]}", (side * 0.14, 0.48 * s, 0), (0.075 * w, 0.34 * s, 0.09), legs, bone=bone)
        gbox(f"Boot{bone[-1]}", (side * 0.14, 0.08, 0.03), (0.085 * w, 0.08, 0.13), boots, bone=bone)
    for side, bone in [(-1, "arm_L"), (1, "arm_R")]:
        gbox(f"Arm{bone[-1]}", (side * 0.345, 1.04 * s, 0), (0.065 * w, 0.23 * s, 0.075), arms, bone=bone)
        gbox(f"Hand{bone[-1]}", (side * 0.35, 0.78 * s, 0.01), (0.05, 0.045, 0.055), p["skin"], bone=bone)
    gbox("Neck", (0, 1.40 * s, 0), (0.05, 0.035 * s, 0.05), p["skin"], bone="head")
    gbox("Head", (0, 1.54 * s, 0), (0.10, 0.105 * s, 0.10), p["skin"], bone="head")


def sword(p, s=1.0, x=0.36, blade_mat=None, blade_half=0.30):
    """Arming sword in the right hand, tip up-forward."""
    blade_mat = blade_mat or p["steel"]
    gcyl("SwordGrip", 0.022, 0.14, (x, 0.80 * s, 0.03), p["dark_leather"],
         axis="y", vertices=8, bone="arm_R")
    gbox("SwordGuard", (x, 0.88 * s, 0.03), (0.075, 0.016, 0.026), p["iron"], bone="arm_R")
    gbox("SwordBlade", (x, (0.88 + blade_half) * s, 0.06), (0.026, blade_half * s, 0.013),
         blade_mat, rot=(-8, 0, 0), bone="arm_R")
    gbox("SwordPommel", (x, 0.72 * s, 0.03), (0.03, 0.025, 0.03), p["gold"], bone="arm_R")


def boxy_pauldrons(p, s=1.0, material=None, half=(0.10, 0.055, 0.11)):
    material = material or p["steel"]
    for side, bone in [(-1, "arm_L"), (1, "arm_R")]:
        gbox(f"Pauldron{bone[-1]}", (side * 0.32, 1.345 * s, 0), half, material, bone=bone)
        gbox(f"PauldronStep{bone[-1]}", (side * 0.33, 1.285 * s, 0),
             (half[0] * 0.8, half[1] * 0.7, half[2] * 0.9), material, bone=bone)


def helmet_sallet(p, s=1.0, crest=False, crest_mat=None, plume=False):
    gbox("Helm", (0, 1.575 * s, -0.005), (0.115, 0.115 * s, 0.115), p["steel"], bone="head")
    gbox("HelmSlit", (0, 1.565 * s, 0.108), (0.085, 0.012, 0.012), p["deep_cobalt"], bone="head")
    if crest:
        gbox("HelmCrest", (0, 1.72 * s, -0.01), (0.02, 0.05 * s, 0.10), crest_mat or p["cobalt"], bone="head")
    if plume:
        gbox("HelmPlume", (0, 1.755 * s, -0.03), (0.026, 0.07 * s, 0.055), p["cobalt"], bone="head")


def cape(p, name, material, s=1.0, half=(0.20, 0.40, 0.025), y=1.02, z=-0.20,
         hem_mat=None):
    gbox(name, (0, y * s, z), (half[0], half[1] * s, half[2]), material, bone="spine")
    if hem_mat:
        gbox(f"{name}Hem", (0, (y - half[1] + 0.04) * s, z + 0.005),
             (half[0] * 0.92, 0.035, half[2]), hem_mat, bone="spine")


# -----------------------------------------------------------------------------
# Unit builders
# -----------------------------------------------------------------------------

def build_mason():
    p = palette()
    arm = make_armature(humanoid_bones(1.0))
    body_base(p, 1.0, torso=p["ivory"], legs=p["wool"], arms=p["ivory"])
    gbox("Hair", (0, 1.645, -0.015), (0.105, 0.045, 0.10), p["hair_brown"], bone="head")
    # leather apron over chest + thighs
    gbox("Apron", (0, 0.96, 0.135), (0.16, 0.30, 0.026), p["leather"], bone="spine")
    gbox("ApronStrap", (0, 1.26, 0.142), (0.05, 0.06, 0.02), p["leather"], bone="spine")
    gbox("Belt", (0, 0.86, 0), (0.18, 0.035, 0.13), p["dark_leather"], bone="root")
    # cobalt upper-arm sash (the only color cue)
    gbox("Sash", (-0.345, 1.20, 0), (0.075, 0.04, 0.085), p["cobalt"], bone="arm_L")
    # iron square-rule at the belt
    gbox("SquareRuleV", (-0.16, 0.78, 0.13), (0.012, 0.06, 0.012), p["iron"], bone="root")
    gbox("SquareRuleH", (-0.12, 0.73, 0.13), (0.05, 0.012, 0.012), p["iron"], bone="root")
    # mason's hammer in the right hand
    gcyl("HammerHaft", 0.022, 0.55, (0.37, 0.95, 0.07), p["wood"], axis="y",
         vertices=8, bone="arm_R")
    gbox("HammerHead", (0.37, 1.20, 0.07), (0.09, 0.055, 0.055), p["steel"], bone="arm_R")
    join_parts_and_parent(arm)
    humanoid_actions(arm, "hammer", arm_l=16.0, arm_r=8.0)


def build_footguard():
    p = palette()
    arm = make_armature(humanoid_bones(1.0))
    body_base(p, 1.0, torso=p["steel"], pelvis=p["steel"], legs=p["steel"],
              arms=p["steel"], boots=p["dark_leather"])
    # cobalt surcoat + skirt over the plate, silver chevron on the chest
    gbox("Surcoat", (0, 1.06, 0), (0.215, 0.17, 0.148), p["cobalt"], bone="spine")
    gbox("SurcoatSkirt", (0, 0.80, 0), (0.18, 0.08, 0.125), p["cobalt"], bone="root")
    chevron("ChestChevron", (0, 1.16, 0.152), (0.022, 0.065, 0.011), p["silver"],
            "spine", spread=32, gap=0.040)
    boxy_pauldrons(p, 1.0)
    helmet_sallet(p, 1.0)
    # tall rectangular cobalt shield, silver chevron, iron rim
    gbox("Shield", (-0.42, 0.96, 0.16), (0.20, 0.42, 0.024), p["cobalt"], bone="arm_L")
    chevron("ShieldChevron", (-0.42, 1.04, 0.19), (0.034, 0.13, 0.012), p["silver"],
            "arm_L", spread=34, gap=0.075)
    gbox("ShieldRimT", (-0.42, 1.385, 0.16), (0.205, 0.018, 0.027), p["iron"], bone="arm_L")
    gbox("ShieldRimB", (-0.42, 0.535, 0.16), (0.205, 0.018, 0.027), p["iron"], bone="arm_L")
    sword(p, 1.0)
    join_parts_and_parent(arm)
    humanoid_actions(arm, "slash", arm_l=6.0, arm_r=8.0)


def build_longbow_marshal():
    p = palette()
    arm = make_armature(humanoid_bones(1.0))
    body_base(p, 1.0, torso=p["cobalt"], pelvis=p["cobalt"], legs=p["wool"],
              arms=p["cobalt"], boots=p["leather"])
    # ivory gambeson bands across the chest
    for i, y in enumerate([0.98, 1.10, 1.22]):
        gbox(f"GambesonBand{i}", (0, y, 0.142), (0.20, 0.025, 0.008), p["ivory"], bone="spine")
    # light steel pauldrons
    boxy_pauldrons(p, 1.0, half=(0.082, 0.04, 0.095))
    # cobalt arm band, right bicep
    gbox("ArmBand", (0.345, 1.18, 0), (0.072, 0.035, 0.082), p["silver"], bone="arm_R")
    # soft hood, face open at the front
    gbox("Hood", (0, 1.565, -0.03), (0.116, 0.112, 0.105), p["cobalt"], bone="head")
    gbox("HoodTail", (0, 1.50, -0.155), (0.06, 0.07, 0.045), p["cobalt"], bone="head")
    gbox("Mantle", (0, 1.36, -0.02), (0.16, 0.05, 0.13), p["silver"], bone="spine")
    # yew longbow held in the left hand: two tilted limbs + string
    gbox("BowLimbT", (-0.36, 1.26, 0.05), (0.018, 0.26, 0.018), p["wood"],
         rot=(14, 0, 0), bone="arm_L")
    gbox("BowLimbB", (-0.36, 0.78, 0.05), (0.018, 0.26, 0.018), p["wood"],
         rot=(-14, 0, 0), bone="arm_L")
    gbox("BowString", (-0.36, 1.02, -0.035), (0.007, 0.245, 0.007), p["string"], bone="arm_L")
    # hip quiver on the back, grey-goose fletching
    gcyl("Quiver", 0.05, 0.40, (0.15, 1.05, -0.195), p["leather"], axis="y",
         brot=(math.radians(18), 0, math.radians(-10)), vertices=8, bone="spine")
    gbox("Fletching", (0.20, 1.27, -0.245), (0.05, 0.05, 0.05), p["string"], bone="spine")
    join_parts_and_parent(arm)
    humanoid_actions(arm, "bow", arm_l=8.0, arm_r=12.0)


def build_lance_knight():
    p = palette()
    arm = make_armature(cavalry_bones())
    # --- horse ---
    gbox("HorseBody", (0, 0.90, 0), (0.17, 0.20, 0.52), p["horse"], bone="horse_body")
    # cobalt caparison draped over the body + chest drape + ivory trim
    gbox("Caparison", (0, 0.82, 0.02), (0.19, 0.17, 0.46), p["cobalt"], bone="horse_body")
    gbox("CaparisonChest", (0, 0.76, 0.52), (0.155, 0.20, 0.055), p["cobalt"], bone="horse_body")
    for side in (-1, 1):
        gbox(f"CaparisonTrim{side}", (side * 0.195, 0.68, 0.02), (0.012, 0.035, 0.44),
             p["ivory"], bone="horse_body")
    gbox("Tail", (0, 0.80, -0.585), (0.04, 0.18, 0.05), p["dark_leather"], bone="horse_body")
    gbox("Saddle", (0, 1.115, -0.05), (0.13, 0.045, 0.17), p["leather"], bone="horse_body")
    # neck + head with steel chanfron
    gbox("HorseNeck", (0, 1.13, 0.66), (0.09, 0.17, 0.13), p["horse"],
         rot=(28, 0, 0), bone="horse_head")
    gbox("HorseHead", (0, 1.36, 0.92), (0.07, 0.095, 0.16), p["horse"], bone="horse_head")
    gbox("Chanfron", (0, 1.39, 1.02), (0.055, 0.075, 0.062), p["steel"], bone="horse_head")
    for side in (-1, 1):
        gbox(f"Ear{side}", (side * 0.045, 1.49, 0.86), (0.018, 0.04, 0.02),
             p["horse"], bone="horse_head")
    # legs: two pairs, each pair on one bone
    for zoff, bone in [(0.48, "legs_F"), (-0.48, "legs_B")]:
        for side in (-1, 1):
            gbox(f"Leg{bone[-1]}{side}", (side * 0.115, 0.40, zoff), (0.055, 0.36, 0.07),
                 p["horse"], bone=bone)
            gbox(f"Hoof{bone[-1]}{side}", (side * 0.115, 0.04, zoff), (0.06, 0.04, 0.075),
                 p["iron"], bone=bone)
    # --- rider ---
    for side in (-1, 1):
        gbox(f"RiderLeg{side}", (side * 0.205, 0.97, -0.02), (0.058, 0.19, 0.085),
             p["steel"], bone="horse_body")
    gbox("RiderTorso", (0, 1.42, -0.05), (0.17, 0.19, 0.12), p["steel"], bone="rider_spine")
    gbox("RiderSurcoat", (0, 1.36, -0.05), (0.178, 0.12, 0.128), p["cobalt"], bone="rider_spine")
    chevron("RiderChevron", (0, 1.45, 0.078), (0.018, 0.05, 0.010), p["silver"],
            "rider_spine", spread=32, gap=0.034)
    for side, bone in [(-1, "arm_L"), (1, "arm_R")]:
        gbox(f"RiderPauldron{bone[-1]}", (side * 0.265, 1.625, -0.05), (0.082, 0.05, 0.092),
             p["steel"], bone=bone)
        gbox(f"RiderArm{bone[-1]}", (side * 0.285, 1.42, -0.02), (0.055, 0.17, 0.062),
             p["steel"], bone=bone)
    gbox("RiderHelm", (0, 1.83, -0.05), (0.10, 0.105, 0.10), p["steel"], bone="rider_head")
    gbox("RiderHelmSlit", (0, 1.84, 0.048), (0.075, 0.011, 0.011), p["deep_cobalt"], bone="rider_head")
    # small shield, cobalt/ivory horizontal split
    gbox("KShield", (-0.36, 1.40, 0.06), (0.135, 0.21, 0.02), p["cobalt"], bone="arm_L")
    gbox("KShieldSplit", (-0.36, 1.47, 0.082), (0.135, 0.07, 0.012), p["ivory"], bone="arm_L")
    # couched lance with swallow-tail pennant
    lance("Lance", (0.32, 1.34, 0.55), 2.0, 0.0, 0.022, p["wood"], p["steel"], "arm_R")
    gbox("Pennant", (0.32, 1.43, 1.10), (0.008, 0.05, 0.11), p["cobalt"], bone="arm_R")
    gbox("PennantTail", (0.32, 1.385, 1.10), (0.008, 0.018, 0.11), p["ivory"], bone="arm_R")
    join_parts_and_parent(arm)
    cavalry_actions(arm)


def build_sunward_templar():
    p = palette()
    s = 1.05
    arm = make_armature(humanoid_bones(s, shoulder=0.33))
    body_base(p, s, torso=p["steel"], pelvis=p["steel"], legs=p["steel"],
              arms=p["steel"], boots=p["dark_leather"], width=1.08)
    # ivory surcoat with deep-cobalt chevron
    gbox("Surcoat", (0, 1.06 * s, 0), (0.225, 0.17 * s, 0.155), p["ivory"], bone="spine")
    gbox("SurcoatSkirt", (0, 0.80 * s, 0), (0.19, 0.08, 0.13), p["ivory"], bone="root")
    chevron("ChestChevron", (0, 1.13 * s, 0.16), (0.024, 0.07, 0.011), p["deep_cobalt"],
            "spine", spread=32, gap=0.044)
    # gold sunburst on the chest above the chevron (flat, geometric)
    sunburst("ChestSun", (0, 1.30 * s, 0.158), 0.026, 0.030, p["gold"], "spine")
    boxy_pauldrons(p, s, half=(0.105, 0.06, 0.115))
    for side, bone in [(-1, "arm_L"), (1, "arm_R")]:
        gbox(f"PauldronRay{bone[-1]}", (side * 0.33, 1.42 * s, 0), (0.05, 0.022, 0.05),
             p["silver"], bone=bone)
    helmet_sallet(p, s, plume=True)
    # greatshield: tall deep-cobalt kite with silver chevron + gold sunburst at apex
    gbox("GreatShield", (-0.44, 0.95, 0.17), (0.215, 0.46, 0.026), p["deep_cobalt"], bone="arm_L")
    gbox("GreatShieldTip", (-0.44, 0.43, 0.17), (0.105, 0.085, 0.026), p["deep_cobalt"], bone="arm_L")
    chevron("ShieldChevron", (-0.44, 1.00, 0.20), (0.036, 0.15, 0.012), p["silver"],
            "arm_L", spread=34, gap=0.082)
    sunburst("ShieldSun", (-0.44, 1.26, 0.20), 0.028, 0.034, p["gold"], "arm_L")
    gbox("ShieldRimT", (-0.44, 1.415, 0.17), (0.22, 0.018, 0.03), p["iron"], bone="arm_L")
    sword(p, s, blade_half=0.34)
    cape(p, "Cape", p["cobalt"], s, half=(0.20, 0.38, 0.024), y=1.04, z=-0.20,
         hem_mat=p["ivory"])
    join_parts_and_parent(arm)
    humanoid_actions(arm, "slash", leg_swing=22.0, arm_l=5.0, arm_r=7.0)


def build_captain_lieutenant():
    p = palette()
    s = 1.08
    arm = make_armature(humanoid_bones(s))
    body_base(p, s, torso=p["steel"], pelvis=p["steel"], legs=p["steel"],
              arms=p["steel"], boots=p["dark_leather"])
    gbox("Surcoat", (0, 1.05 * s, 0), (0.215, 0.16 * s, 0.148), p["cobalt"], bone="spine")
    chevron("ChestChevron", (0, 1.14 * s, 0.152), (0.020, 0.06, 0.010), p["silver"],
            "spine", spread=32, gap=0.038)
    boxy_pauldrons(p, s)
    # gold chevron clasp at the right shoulder + cobalt cloak
    gbox("CloakClasp", (0.20, 1.36 * s, 0.10), (0.035, 0.030, 0.018), p["gold"], bone="spine")
    cape(p, "Cloak", p["cobalt"], s, half=(0.21, 0.42, 0.025), y=1.00, z=-0.21,
         hem_mat=p["deep_cobalt"])
    # open barbute: face visible, cobalt crest with gold tip
    gbox("Helm", (0, 1.575 * s, -0.022), (0.115, 0.112 * s, 0.098), p["steel"], bone="head")
    gbox("HelmCrest", (0, 1.71 * s, -0.015), (0.02, 0.05 * s, 0.10), p["cobalt"], bone="head")
    gbox("HelmCrestTip", (0, 1.71 * s, 0.092), (0.02, 0.035, 0.018), p["gold"], bone="head")
    # kite shield with chevron + gold roundel
    gbox("Shield", (-0.42, 1.00 * s, 0.14), (0.165, 0.30, 0.022), p["cobalt"], bone="arm_L")
    gbox("ShieldTip", (-0.42, 0.66 * s, 0.14), (0.085, 0.07, 0.022), p["cobalt"], bone="arm_L")
    chevron("ShieldChevron", (-0.42, 1.02 * s, 0.165), (0.028, 0.10, 0.011), p["silver"],
            "arm_L", spread=34, gap=0.058)
    gcyl("ShieldRoundel", 0.035, 0.018, (-0.42, 1.18 * s, 0.165), p["gold"],
         axis="z", vertices=12, bone="arm_L")
    # sword raised-ready: angled arm + blade held high
    gcyl("SwordGrip", 0.022, 0.14, (0.36, 1.02 * s, 0.14), p["dark_leather"],
         axis="y", brot=(math.radians(-35), 0, 0), vertices=8, bone="arm_R")
    gbox("SwordGuard", (0.36, 1.09 * s, 0.185), (0.075, 0.016, 0.026), p["iron"],
         rot=(-35, 0, 0), bone="arm_R")
    gbox("SwordBlade", (0.36, 1.36 * s, 0.355), (0.026, 0.30, 0.013), p["steel"],
         rot=(-32, 0, 0), bone="arm_R")
    join_parts_and_parent(arm)
    humanoid_actions(arm, "slash", arm_l=8.0, arm_r=6.0)


def build_lance_orin():
    p = palette()
    s = 0.97
    arm = make_armature(humanoid_bones(s, shoulder=0.28))
    body_base(p, s, torso=p["ivory"], pelvis=p["ivory"], legs=p["wool"],
              arms=p["ivory"], boots=p["leather"], width=0.9)
    # light steel breastplate over the tunic
    gbox("Breastplate", (0, 1.13 * s, 0.045), (0.175, 0.14 * s, 0.105), p["steel"], bone="spine")
    # cobalt scarf at the neck
    gbox("Scarf", (0, 1.40 * s, 0), (0.075, 0.045, 0.075), p["cobalt"], bone="head")
    gbox("ScarfTail", (0.05, 1.30 * s, -0.115), (0.04, 0.085, 0.018), p["cobalt"], bone="spine")
    # unhelmed, short brown hair
    gbox("Hair", (0, 1.645 * s, -0.015), (0.105, 0.045, 0.10), p["hair_brown"], bone="head")
    # light cape, shorter than a hero cloak
    cape(p, "Cape", p["cobalt"], s, half=(0.165, 0.28, 0.02), y=1.10, z=-0.175)
    # short lance (~2.2 m scaled), held forward-up in the right hand
    lance("Lance", (0.33, 1.05 * s, 0.18), 1.85, 28.0, 0.018, p["wood"], p["steel"], "arm_R")
    # brass signal mirror at the belt
    gcyl("SignalMirror", 0.035, 0.015, (-0.15, 0.86 * s, 0.115), p["gold"],
         axis="z", vertices=10, bone="root")
    join_parts_and_parent(arm)
    humanoid_actions(arm, "thrust", leg_swing=29.0, arm_l=14.0, arm_r=7.0)


def build_marshal_theoda():
    p = palette()
    s = 1.10
    arm = make_armature(humanoid_bones(s, shoulder=0.32))
    body_base(p, s, torso=p["steel"], pelvis=p["steel"], legs=p["steel"],
              arms=p["steel"], boots=p["dark_leather"], width=1.05)
    # thin silver chevron inlay on the chest plate
    chevron("ChestChevron", (0, 1.16 * s, 0.144), (0.016, 0.06, 0.009), p["silver"],
            "spine", spread=32, gap=0.036)
    boxy_pauldrons(p, s, half=(0.10, 0.055, 0.11))
    # marshal's cloak: wide cobalt, grey-lined hem
    cape(p, "MarshalCloak", p["cobalt"], s, half=(0.245, 0.46, 0.028), y=0.98, z=-0.225,
         hem_mat=p["hair_grey"])
    # closed helm with marshal-gold roundel at the front
    helmet_sallet(p, s)
    gcyl("HelmRoundel", 0.030, 0.016, (0, 1.62 * s, 0.118), p["gold"],
         axis="z", vertices=12, bone="head")
    sword(p, s, blade_half=0.32)
    # banner-spear slung diagonally across the back
    gcyl("BannerPole", 0.018, 1.5, (0.10, 1.18 * s, -0.27), p["wood"],
         brot=(0, math.radians(-20), 0), vertices=8, bone="spine")
    gbox("BannerFlag", (-0.205, 1.84 * s, -0.27), (0.085, 0.115, 0.012), p["cobalt"], bone="spine")
    chevron("BannerChevron", (-0.205, 1.85 * s, -0.255), (0.016, 0.05, 0.008), p["silver"],
            "spine", spread=34, gap=0.030)
    gcone("BannerSpearTip", 0.030, 0.0, 0.12, (-0.275, 2.03 * s, -0.27), p["steel"],
          vertices=8, brot=(0, math.radians(-20), 0), bone="spine")
    join_parts_and_parent(arm)
    humanoid_actions(arm, "slash", leg_swing=24.0, arm_l=8.0, arm_r=8.0)


def build_commander_bevan():
    p = palette()
    s = 1.15
    arm = make_armature(humanoid_bones(s, shoulder=0.345))
    body_base(p, s, torso=p["steel"], pelvis=p["steel"], legs=p["steel"],
              arms=p["steel"], boots=p["dark_leather"], width=1.15)
    # heaviest armor: iron reinforcement bands across the chest
    for i, y in enumerate([1.00, 1.14, 1.28]):
        gbox(f"ChestBand{i}", (0, y * s, 0.15), (0.225, 0.022, 0.010), p["iron"], bone="spine")
    chevron("ChestChevron", (0, 1.08 * s, 0.155), (0.020, 0.06, 0.010), p["silver"],
            "spine", spread=32, gap=0.040)
    # double-stacked boxy pauldrons
    boxy_pauldrons(p, s, half=(0.115, 0.06, 0.12))
    for side, bone in [(-1, "arm_L"), (1, "arm_R")]:
        gbox(f"PauldronTop{bone[-1]}", (side * 0.345, 1.41 * s, 0), (0.085, 0.035, 0.10),
             p["iron"], bone=bone)
    # ceremonial command cape with gold council seal on the back
    cape(p, "CommandCape", p["deep_cobalt"], s, half=(0.27, 0.48, 0.03), y=0.96, z=-0.235,
         hem_mat=p["gold"])
    gcyl("CouncilSeal", 0.055, 0.02, (0, 1.18 * s, -0.27), p["gold"],
         axis="z", vertices=12, bone="spine")
    # unhelmed: grey hair + full short grey beard + open silver-grey diadem
    gbox("Hair", (0, 1.645 * s, -0.02), (0.105, 0.045, 0.10), p["hair_grey"], bone="head")
    gbox("Beard", (0, 1.455 * s, 0.085), (0.075, 0.055, 0.030), p["hair_grey"], bone="head")
    gcyl("Diadem", 0.115, 0.028, (0, 1.625 * s, 0), p["silver"], axis="y",
         vertices=12, bone="head")
    gbox("DiademPeak", (0, 1.67 * s, 0.105), (0.022, 0.030, 0.012), p["gold"], bone="head")
    # two-handed greatsword held low-ready across the front, no shield
    gcyl("GSGrip", 0.024, 0.26, (0.16, 0.92 * s, 0.16), p["dark_leather"],
         axis="y", brot=(math.radians(-18), 0, math.radians(14)), vertices=8, bone="arm_R")
    gbox("GSGuard", (0.13, 1.05 * s, 0.20), (0.10, 0.018, 0.030), p["gold"],
         rot=(-18, 0, -14), bone="arm_R")
    gbox("GSBlade", (0.045, 1.42 * s, 0.32), (0.038, 0.40, 0.016), p["steel"],
         rot=(-18, 0, -14), bone="arm_R")
    gbox("GSPommel", (0.20, 0.80 * s, 0.125), (0.032, 0.030, 0.032), p["silver"], bone="arm_R")
    join_parts_and_parent(arm)
    humanoid_actions(arm, "greatsword", leg_swing=21.0, arm_l=5.0, arm_r=5.0)


# -----------------------------------------------------------------------------
# Driver
# -----------------------------------------------------------------------------

BUILDERS = {
    "mason": build_mason,
    "footguard": build_footguard,
    "longbow_marshal": build_longbow_marshal,
    "lance_knight": build_lance_knight,
    "sunward_templar": build_sunward_templar,
    "captain_lieutenant": build_captain_lieutenant,
    "lance_orin": build_lance_orin,
    "marshal_theoda": build_marshal_theoda,
    "commander_bevan": build_commander_bevan,
}


def export_current(name: str):
    os.makedirs(BLEND_DIR, exist_ok=True)
    bpy.context.scene.frame_set(1)
    blend_path = os.path.join(BLEND_DIR, f"{name}.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path, copy=True)
    print(f"[dardanor-units] wrote {blend_path}")


def main():
    only = [a for a in sys.argv[sys.argv.index("--") + 1:]] if "--" in sys.argv else []
    for name, builder in BUILDERS.items():
        if only and name not in only:
            continue
        print(f"[dardanor-units] building {name}…")
        reset_scene()
        builder()
        export_current(name)
    sys.exit(0)


if __name__ == "__main__":
    main()

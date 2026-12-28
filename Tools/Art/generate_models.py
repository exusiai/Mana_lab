import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
BLEND_OUT = os.path.join(HERE, "ManaLab_Models.blend")
FBX_DIR = os.path.abspath(os.path.join(HERE, "..", "..", "Assets", "Resources", "Models"))


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_scene_units():
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'
    scene.unit_settings.scale_length = 1.0


def get_mat(name, color, metallic=0.0, roughness=0.55, emission=None, emission_strength=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if emission and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        if emission_strength and "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    mat.diffuse_color = (*color, 1.0)
    return mat


def make_palette():
    return {
        "crimson": get_mat("M_Crimson", (0.78, 0.12, 0.16), roughness=0.48),
        "vermilion": get_mat("M_Vermilion", (0.85, 0.16, 0.12), roughness=0.45),
        "navy": get_mat("M_Navy", (0.10, 0.14, 0.24), roughness=0.55),
        "sapphire": get_mat("M_Sapphire", (0.11, 0.30, 0.65), roughness=0.45),
        "white": get_mat("M_White", (0.92, 0.93, 0.96), roughness=0.50),
        "gold": get_mat("M_Gold", (0.94, 0.75, 0.20), metallic=0.85, roughness=0.28),
        "steel": get_mat("M_Steel", (0.82, 0.86, 0.92), metallic=0.90, roughness=0.22),
        "obsidian": get_mat("M_Obsidian", (0.14, 0.16, 0.21), metallic=0.25, roughness=0.45),
        "stone": get_mat("M_Stone", (0.30, 0.33, 0.40), roughness=0.78),
        "stone_light": get_mat("M_StoneLight", (0.45, 0.48, 0.55), roughness=0.72),
        "skin": get_mat("M_Skin", (0.95, 0.78, 0.68), roughness=0.60),
        "hair_dark": get_mat("M_HairDark", (0.09, 0.09, 0.13), roughness=0.50),
        "hair_silver": get_mat("M_HairSilver", (0.86, 0.90, 0.96), roughness=0.42),
        "wood": get_mat("M_Wood", (0.28, 0.16, 0.10), roughness=0.72),
        "sakura": get_mat("M_Sakura", (0.98, 0.42, 0.62), roughness=0.58),
        "sakura_deep": get_mat("M_SakuraDeep", (0.88, 0.22, 0.48), roughness=0.55),
        "sakura_pale": get_mat("M_SakuraPale", (1.00, 0.70, 0.82), roughness=0.60),
        "mana": get_mat("M_Mana", (0.05, 0.88, 1.00), roughness=0.15, emission=(0.05, 0.88, 1.00), emission_strength=2.2),
        "violet": get_mat("M_Violet", (0.50, 0.22, 0.95), roughness=0.18, emission=(0.50, 0.22, 0.95), emission_strength=1.5),
        "jade": get_mat("M_Jade", (0.08, 0.78, 0.52), roughness=0.25, emission=(0.08, 0.78, 0.52), emission_strength=1.4),
        "amber": get_mat("M_Amber", (1.00, 0.68, 0.08), roughness=0.20, emission=(1.00, 0.68, 0.08), emission_strength=2.5),
    }


def add_part(parts, bm_fn, mat, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), smooth=False):
    mesh = bpy.data.meshes.new("part")
    bm = bmesh.new()
    bm_fn(bm)
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        for p in mesh.polygons:
            p.use_smooth = True
    mesh.materials.append(mat)
    obj = bpy.data.objects.new("part", mesh)
    obj.location = loc
    obj.rotation_euler = rot
    obj.scale = scale
    bpy.context.collection.objects.link(obj)
    parts.append(obj)
    return obj


def box_fn(sx=1, sy=1, sz=1):
    def _fn(bm):
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    return _fn


def cyl_fn(r1=0.5, r2=0.5, depth=1.0, segs=12):
    def _fn(bm):
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    return _fn


def sphere_fn(r=0.5, segs=12, rings=8):
    def _fn(bm):
        bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=r)
    return _fn


def finalize_model(name, parts, target_height=None, target_width=None):
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.data.name = f"{name}_Mesh"

    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Measure world bounding box
    pts = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    xs = [p.x for p in pts]
    ys = [p.y for p in pts]
    zs = [p.z for p in pts]
    cx = (min(xs) + max(xs)) * 0.5
    cy = (min(ys) + max(ys)) * 0.5
    min_z = min(zs)

    # Shift so foot center is at (0, 0, 0)
    for v in obj.data.vertices:
        v.co.x -= cx
        v.co.y -= cy
        v.co.z -= min_z

    # Optional uniform scale to hit exact target dimension
    if target_height is not None:
        h = max(zs) - min(zs)
        if h > 1e-5:
            s = target_height / h
            for v in obj.data.vertices:
                v.co *= s
    elif target_width is not None:
        w = max(xs) - min(xs)
        if w > 1e-5:
            s = target_width / w
            for v in obj.data.vertices:
                v.co *= s

    obj.data.update()
    return obj


# --- ACTORS (facing -Y in Blender -> +Z in Unity, ~1.8m tall) ---

def build_hero(P):
    parts = []
    # Boots & legs
    for sx in (-0.13, 0.13):
        add_part(parts, cyl_fn(0.08, 0.09, 0.42, 10), P["navy"], loc=(sx, 0, 0.21))
        add_part(parts, box_fn(0.14, 0.22, 0.10), P["obsidian"], loc=(sx, -0.04, 0.05))
        add_part(parts, cyl_fn(0.09, 0.10, 0.36, 10), P["crimson"], loc=(sx, 0, 0.58))
    # Hakama waist & tassets
    add_part(parts, cyl_fn(0.24, 0.19, 0.28, 12), P["navy"], loc=(0, 0, 0.78))
    add_part(parts, cyl_fn(0.20, 0.20, 0.09, 12), P["gold"], loc=(0, 0, 0.90))
    # Torso & chest armor
    add_part(parts, cyl_fn(0.18, 0.23, 0.46, 12), P["crimson"], loc=(0, 0, 1.14))
    add_part(parts, box_fn(0.32, 0.24, 0.30), P["obsidian"], loc=(0, -0.02, 1.19))
    add_part(parts, box_fn(0.14, 0.26, 0.18), P["gold"], loc=(0, -0.02, 1.22))
    # Pauldrons (sode)
    for sx, rz in ((-0.28, 0.25), (0.28, -0.25)):
        add_part(parts, box_fn(0.18, 0.22, 0.16), P["crimson"], loc=(sx, 0, 1.36), rot=(0, rz, 0))
        add_part(parts, box_fn(0.19, 0.23, 0.05), P["gold"], loc=(sx, 0, 1.41), rot=(0, rz, 0))
    # Arms
    add_part(parts, cyl_fn(0.065, 0.055, 0.48, 10), P["navy"], loc=(-0.27, -0.04, 1.08), rot=(0.2, 0.15, 0))
    add_part(parts, cyl_fn(0.065, 0.055, 0.48, 10), P["navy"], loc=(0.27, -0.10, 1.12), rot=(0.75, -0.15, 0))
    # Head, headband & topknot
    add_part(parts, sphere_fn(0.135, 14, 10), P["skin"], loc=(0, 0, 1.56), smooth=True)
    add_part(parts, sphere_fn(0.142, 14, 10), P["hair_dark"], loc=(0, 0.02, 1.60), scale=(1, 1, 0.85))
    add_part(parts, cyl_fn(0.146, 0.146, 0.045, 14), P["crimson"], loc=(0, 0, 1.61))
    add_part(parts, cyl_fn(0.045, 0.03, 0.14, 8), P["hair_dark"], loc=(0, 0.07, 1.73), rot=(-0.4, 0, 0))
    # Headband tails
    add_part(parts, box_fn(0.04, 0.28, 0.02), P["crimson"], loc=(0.05, 0.20, 1.55), rot=(-0.5, 0, -0.2))
    # Katana in right hand (facing forward-up along -Y/+Z)
    add_part(parts, cyl_fn(0.022, 0.022, 0.26, 8), P["crimson"], loc=(0.30, -0.26, 1.02), rot=(1.05, 0, 0))
    add_part(parts, cyl_fn(0.055, 0.055, 0.02, 12), P["gold"], loc=(0.30, -0.37, 1.09), rot=(1.05, 0, 0))
    add_part(parts, box_fn(0.018, 0.045, 0.88), P["steel"], loc=(0.30, -0.76, 1.32), rot=(1.05, 0, 0))
    # Scabbard (saya) on left hip
    add_part(parts, cyl_fn(0.026, 0.020, 0.85, 8), P["obsidian"], loc=(-0.22, 0.08, 0.82), rot=(1.15, 0, 0.15))

    return finalize_model("Hero", parts, target_height=1.80)


def build_mage(P):
    parts = []
    # Flowing layered robe skirt
    add_part(parts, cyl_fn(0.32, 0.18, 0.88, 14), P["sapphire"], loc=(0, 0, 0.44), smooth=True)
    add_part(parts, cyl_fn(0.33, 0.29, 0.14, 14), P["white"], loc=(0, 0, 0.07), smooth=True)
    add_part(parts, cyl_fn(0.20, 0.20, 0.10, 14), P["gold"], loc=(0, 0, 0.88))
    # Upper robe & mantle
    add_part(parts, cyl_fn(0.17, 0.21, 0.46, 12), P["white"], loc=(0, 0, 1.13))
    add_part(parts, cyl_fn(0.25, 0.15, 0.18, 12), P["sapphire"], loc=(0, 0, 1.34))
    # Wide sleeves
    add_part(parts, box_fn(0.16, 0.24, 0.38), P["sapphire"], loc=(-0.24, -0.05, 1.12), rot=(0.25, 0.2, 0))
    add_part(parts, box_fn(0.16, 0.24, 0.38), P["sapphire"], loc=(0.24, -0.10, 1.15), rot=(0.55, -0.2, 0))
    # Head & pointed Elf ears
    add_part(parts, sphere_fn(0.13, 14, 10), P["skin"], loc=(0, 0, 1.54), smooth=True)
    add_part(parts, sphere_fn(0.138, 14, 10), P["hair_silver"], loc=(0, 0.02, 1.58), scale=(1, 1.05, 0.9))
    add_part(parts, cyl_fn(0.13, 0.06, 0.38, 10), P["hair_silver"], loc=(0, 0.10, 1.40), rot=(-0.25, 0, 0))
    # Elf ears
    for sx, rz in ((-0.16, 1.15), (0.16, -1.15)):
        add_part(parts, cyl_fn(0.032, 0.004, 0.18, 6), P["skin"], loc=(sx, -0.01, 1.55), rot=(0, rz, 0))
    # Ornate circlet + mana gem
    add_part(parts, cyl_fn(0.142, 0.142, 0.03, 14), P["gold"], loc=(0, 0, 1.61))
    add_part(parts, sphere_fn(0.03, 8, 6), P["mana"], loc=(0, -0.145, 1.62))
    # Elf Mage Staff in right hand
    sx, sy = 0.34, -0.18
    add_part(parts, cyl_fn(0.024, 0.028, 1.72, 10), P["wood"], loc=(sx, sy, 0.86))
    add_part(parts, cyl_fn(0.08, 0.03, 0.14, 10), P["gold"], loc=(sx, sy, 1.74))
    # Crescent/ring finial & glowing mana orb
    add_part(parts, cyl_fn(0.11, 0.11, 0.03, 12), P["gold"], loc=(sx, sy, 1.88), rot=(1.57, 0, 0))
    add_part(parts, sphere_fn(0.075, 12, 8), P["mana"], loc=(sx, sy, 1.88), smooth=True)

    return finalize_model("Mage", parts, target_height=1.80)


def build_guardian(P):
    parts = []
    # Heavy armored legs
    for sx in (-0.16, 0.16):
        add_part(parts, box_fn(0.17, 0.25, 0.12), P["obsidian"], loc=(sx, -0.03, 0.06))
        add_part(parts, cyl_fn(0.11, 0.12, 0.68, 10), P["obsidian"], loc=(sx, 0, 0.40))
        add_part(parts, box_fn(0.14, 0.14, 0.12), P["gold"], loc=(sx, -0.06, 0.44))
    # Armored skirt & belt
    add_part(parts, cyl_fn(0.30, 0.25, 0.30, 10), P["vermilion"], loc=(0, 0, 0.78))
    add_part(parts, cyl_fn(0.26, 0.26, 0.09, 10), P["gold"], loc=(0, 0, 0.92))
    # Broad chestplate + jade spirit core
    add_part(parts, box_fn(0.46, 0.32, 0.48), P["obsidian"], loc=(0, 0, 1.18))
    add_part(parts, box_fn(0.36, 0.34, 0.32), P["vermilion"], loc=(0, -0.01, 1.20))
    add_part(parts, sphere_fn(0.075, 10, 8), P["jade"], loc=(0, -0.18, 1.22))
    # Massive layered shoulder armor (o-sode)
    for sx, rz in ((-0.36, 0.22), (0.36, -0.22)):
        add_part(parts, box_fn(0.24, 0.30, 0.26), P["vermilion"], loc=(sx, 0, 1.36), rot=(0, rz, 0))
        add_part(parts, box_fn(0.26, 0.32, 0.06), P["gold"], loc=(sx, 0, 1.44), rot=(0, rz, 0))
    # Heavy gauntlets
    for sx in (-0.36, 0.36):
        add_part(parts, cyl_fn(0.09, 0.08, 0.50, 10), P["obsidian"], loc=(sx, -0.06, 1.04), rot=(0.35, 0, 0))
        add_part(parts, box_fn(0.14, 0.14, 0.16), P["gold"], loc=(sx, -0.14, 0.84))
    # Kabuto helmet & crescent horns (kuwagata)
    add_part(parts, sphere_fn(0.14, 12, 10), P["obsidian"], loc=(0, 0, 1.56))
    add_part(parts, cyl_fn(0.21, 0.15, 0.14, 12), P["obsidian"], loc=(0, 0.02, 1.63))
    add_part(parts, box_fn(0.22, 0.05, 0.10), P["gold"], loc=(0, -0.13, 1.54))
    for sx, rz in ((-0.13, -0.45), (0.13, 0.45)):
        add_part(parts, box_fn(0.03, 0.03, 0.24), P["gold"], loc=(sx, -0.13, 1.74), rot=(0.2, rz, 0))

    return finalize_model("Guardian", parts, target_height=1.82)


# --- ENVIRONMENT PROPS ---

def build_tree(P):
    parts = []
    # Flared roots & gnarled trunk (~5m total)
    for ang in (0.0, 1.5, 3.1, 4.7):
        add_part(parts, cyl_fn(0.22, 0.08, 0.9, 8), P["wood"],
                 loc=(math.cos(ang) * 0.42, math.sin(ang) * 0.42, 0.28),
                 rot=(math.sin(ang) * 0.8, -math.cos(ang) * 0.8, 0))
    add_part(parts, cyl_fn(0.42, 0.28, 1.6, 10), P["wood"], loc=(0, 0, 0.8), rot=(0.06, -0.08, 0))
    add_part(parts, cyl_fn(0.28, 0.18, 1.5, 10), P["wood"], loc=(0.18, -0.05, 2.2), rot=(-0.10, 0.22, 0))
    # Main branches
    branches = [
        ((-0.55, -0.25, 3.1), (0.3, 0.75, 0.2), 1.6, 0.14),
        ((0.70, 0.20, 3.3), (-0.25, -0.75, -0.2), 1.7, 0.14),
        ((0.05, 0.60, 3.4), (-0.7, 0.1, 0), 1.4, 0.12),
        ((0.10, -0.40, 3.6), (0.5, 0.15, 0), 1.3, 0.11),
    ]
    for loc, rot, length, r in branches:
        add_part(parts, cyl_fn(r, r * 0.5, length, 8), P["wood"], loc=loc, rot=rot)
    # Stylized sakura blossom clusters
    clusters = [
        (0.0, 0.0, 4.35, 1.35, 1.25, 0.75, P["sakura"]),
        (-1.15, -0.45, 3.80, 0.95, 0.90, 0.60, P["sakura_deep"]),
        (1.25, 0.35, 3.95, 1.00, 0.95, 0.62, P["sakura"]),
        (0.15, 1.05, 4.00, 0.90, 0.85, 0.58, P["sakura_pale"]),
        (0.20, -0.95, 4.10, 0.85, 0.85, 0.55, P["sakura_pale"]),
        (-0.45, 0.45, 4.65, 0.80, 0.80, 0.55, P["sakura_pale"]),
    ]
    for x, y, z, sx, sy, sz, mat in clusters:
        add_part(parts, sphere_fn(1.0, 12, 8), mat, loc=(x, y, z), scale=(sx, sy, sz), smooth=True)

    return finalize_model("Tree", parts, target_height=5.00)


def build_gate(P):
    parts = []
    # Two pillars (~6m wide total span)
    for sx in (-2.05, 2.05):
        add_part(parts, cyl_fn(0.32, 0.28, 0.65, 12), P["obsidian"], loc=(sx, 0, 0.325))
        add_part(parts, cyl_fn(0.24, 0.21, 4.30, 12), P["vermilion"], loc=(sx, 0, 2.50))
        add_part(parts, cyl_fn(0.26, 0.26, 0.12, 12), P["gold"], loc=(sx, 0, 0.70))
    # Lower tie beam (nuki)
    add_part(parts, box_fn(5.20, 0.22, 0.28), P["vermilion"], loc=(0, 0, 3.65))
    # Center strut & gold plaque
    add_part(parts, box_fn(0.26, 0.24, 0.75), P["vermilion"], loc=(0, 0, 4.08))
    add_part(parts, box_fn(0.55, 0.30, 0.55), P["gold"], loc=(0, -0.03, 4.10))
    # Upper lintel (kasagi & shimaki) with upturned ends
    add_part(parts, box_fn(5.60, 0.38, 0.30), P["vermilion"], loc=(0, 0, 4.58))
    add_part(parts, box_fn(6.00, 0.46, 0.22), P["obsidian"], loc=(0, 0, 4.82))
    for sx, ry in ((-2.85, -0.26), (2.85, 0.26)):
        add_part(parts, box_fn(0.75, 0.44, 0.22), P["obsidian"], loc=(sx, 0, 4.92), rot=(0, ry, 0))

    return finalize_model("Gate", parts, target_width=6.00)


def build_altar(P):
    parts = []
    # Stepped dais (~2m wide)
    add_part(parts, box_fn(2.00, 1.60, 0.22), P["stone"], loc=(0, 0, 0.11))
    add_part(parts, box_fn(1.64, 1.28, 0.22), P["stone_light"], loc=(0, 0, 0.33))
    # Shrine table body
    add_part(parts, box_fn(1.30, 0.92, 0.62), P["obsidian"], loc=(0, 0, 0.75))
    add_part(parts, box_fn(1.44, 1.06, 0.12), P["vermilion"], loc=(0, 0, 1.12))
    add_part(parts, box_fn(1.48, 1.10, 0.05), P["gold"], loc=(0, 0, 1.04))
    # Corner ritual posts
    for sx in (-0.58, 0.58):
        for sy in (-0.40, 0.40):
            add_part(parts, cyl_fn(0.045, 0.04, 0.42, 8), P["vermilion"], loc=(sx, sy, 1.38))
            add_part(parts, sphere_fn(0.055, 8, 6), P["gold"], loc=(sx, sy, 1.60))
    # Central mana basin & floating crystal core
    add_part(parts, cyl_fn(0.28, 0.36, 0.16, 12), P["gold"], loc=(0, 0, 1.26))
    add_part(parts, cyl_fn(0.14, 0.01, 0.38, 6), P["mana"], loc=(0, 0, 1.62))
    add_part(parts, cyl_fn(0.01, 0.14, 0.22, 6), P["mana"], loc=(0, 0, 1.32))

    return finalize_model("Altar", parts, target_width=2.00)


def build_crystal(P):
    parts = []
    # Stone collar & gold rune ring
    add_part(parts, cyl_fn(0.48, 0.38, 0.24, 8), P["stone"], loc=(0, 0, 0.12))
    add_part(parts, cyl_fn(0.40, 0.40, 0.06, 12), P["gold"], loc=(0, 0, 0.26))
    # Central tall crystal spire (~1.5m)
    add_part(parts, cyl_fn(0.22, 0.16, 1.05, 6), P["mana"], loc=(0, 0, 0.72))
    add_part(parts, cyl_fn(0.16, 0.0, 0.32, 6), P["mana"], loc=(0, 0, 1.40))
    # Surrounding crystal shards
    shards = [
        (0.24, -0.12, 0.48, (0.35, 0.45, 0), 0.72, 0.11, P["violet"]),
        (-0.22, -0.16, 0.45, (0.40, -0.35, 0), 0.68, 0.10, P["mana"]),
        (0.12, 0.24, 0.42, (-0.42, 0.22, 0), 0.62, 0.10, P["mana"]),
        (-0.20, 0.18, 0.44, (-0.32, -0.40, 0), 0.65, 0.11, P["violet"]),
    ]
    for x, y, z, rot, h, r, mat in shards:
        add_part(parts, cyl_fn(r, 0.0, h, 6), mat, loc=(x, y, z), rot=rot)

    return finalize_model("Crystal", parts, target_height=1.50)


def build_lantern(P):
    parts = []
    # Stepped stone base
    add_part(parts, cyl_fn(0.38, 0.34, 0.18, 6), P["stone"], loc=(0, 0, 0.09))
    add_part(parts, cyl_fn(0.30, 0.24, 0.16, 6), P["stone_light"], loc=(0, 0, 0.26))
    # Column shaft & collar
    add_part(parts, cyl_fn(0.13, 0.11, 0.78, 8), P["stone"], loc=(0, 0, 0.73))
    add_part(parts, cyl_fn(0.28, 0.22, 0.14, 6), P["stone_light"], loc=(0, 0, 1.18))
    # Glowing firebox (hibukuro) with corner struts
    add_part(parts, cyl_fn(0.17, 0.17, 0.34, 6), P["amber"], loc=(0, 0, 1.42))
    for i in range(6):
        a = i * math.pi / 3.0
        add_part(parts, box_fn(0.05, 0.05, 0.36), P["obsidian"], loc=(math.cos(a) * 0.19, math.sin(a) * 0.19, 1.42))
    # Pagoda roof (kasa) & gold hoju finial
    add_part(parts, cyl_fn(0.46, 0.14, 0.24, 6), P["vermilion"], loc=(0, 0, 1.71))
    add_part(parts, cyl_fn(0.48, 0.44, 0.05, 6), P["obsidian"], loc=(0, 0, 1.60))
    add_part(parts, sphere_fn(0.08, 10, 8), P["gold"], loc=(0, 0, 1.89))
    add_part(parts, cyl_fn(0.05, 0.0, 0.12, 8), P["gold"], loc=(0, 0, 1.98))

    return finalize_model("Lantern", parts, target_height=2.00)


def build_pillar(P):
    parts = []
    # Stepped plinth
    add_part(parts, box_fn(0.90, 0.90, 0.24), P["stone"], loc=(0, 0, 0.12))
    add_part(parts, box_fn(0.72, 0.72, 0.22), P["stone_light"], loc=(0, 0, 0.35))
    # Octagonal shaft
    add_part(parts, cyl_fn(0.28, 0.24, 2.45, 8), P["vermilion"], loc=(0, 0, 1.68))
    # Gold ornamental bands
    for z in (0.65, 1.85, 2.85):
        add_part(parts, cyl_fn(0.29, 0.29, 0.08, 8), P["gold"], loc=(0, 0, z))
    # Capital & glowing front mana rune
    add_part(parts, box_fn(0.74, 0.74, 0.24), P["obsidian"], loc=(0, 0, 3.05))
    add_part(parts, box_fn(0.84, 0.84, 0.18), P["stone"], loc=(0, 0, 3.26))
    add_part(parts, cyl_fn(0.10, 0.10, 0.06, 6), P["mana"], loc=(0, -0.28, 2.35), rot=(1.57, 0, 0))

    return finalize_model("Pillar", parts, target_height=3.50)


def export_fbx(obj, filepath):
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.fbx(
        filepath=filepath,
        use_selection=True,
        global_scale=1.0,
        apply_unit_scale=True,
        apply_scale_options='FBX_SCALE_UNITS',
        use_space_transform=True,
        bake_space_transform=True,
        axis_forward='-Z',
        axis_up='Y',
        object_types={'MESH'},
        use_mesh_modifiers=True,
        mesh_smooth_type='FACE',
        use_triangles=True,
        path_mode='AUTO',
        embed_textures=False,
        bake_anim=False,
    )


def main():
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    os.makedirs(FBX_DIR, exist_ok=True)

    clear_scene()
    set_scene_units()
    palette = make_palette()

    builders = [
        build_hero,
        build_mage,
        build_guardian,
        build_tree,
        build_gate,
        build_altar,
        build_crystal,
        build_lantern,
        build_pillar,
    ]

    models = [fn(palette) for fn in builders]

    # Export each model individually at origin (0,0,0) before spacing for .blend preview
    for obj in models:
        out_path = os.path.join(FBX_DIR, f"{obj.name}.fbx")
        export_fbx(obj, out_path)
        print(f"EXPORTED: {out_path}")

    # Arrange cleanly in the .blend file for artist inspection
    x_cursor = 0.0
    for obj in models:
        dims = obj.dimensions
        obj.location.x = x_cursor
        x_cursor += max(dims.x, 1.5) + 1.5

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print(f"SAVED BLEND: {BLEND_OUT}")


if __name__ == "__main__":
    main()

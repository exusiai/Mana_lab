import math
import os
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import detail
BLEND_OUT = os.path.join(HERE, "ManaLab_Models.blend")
FBX_DIR = os.path.abspath(os.path.join(HERE, "..", "..", "Assets", "Resources", "Models"))


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_scene_units():
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'
    scene.unit_settings.scale_length = 1.0


def get_mat(name, color, metallic=0.0, roughness=0.85, specular=0.2, emission=None, emission_strength=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = specular
        if emission and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        if emission_strength and "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    mat.diffuse_color = (*color, 1.0)
    return mat


def make_palette():
    return {
        "cloak_blue": get_mat("M_CloakBlue", (0.18, 0.36, 0.64), roughness=0.88, specular=0.15),
        "tunic_cream": get_mat("M_TunicCream", (0.91, 0.87, 0.76), roughness=0.90, specular=0.12),
        "leather": get_mat("M_Leather", (0.46, 0.20, 0.12), roughness=0.82, specular=0.22),
        "leather_dark": get_mat("M_LeatherDark", (0.24, 0.12, 0.08), roughness=0.84, specular=0.20),
        "teal": get_mat("M_Teal", (0.11, 0.48, 0.48), roughness=0.88, specular=0.15),
        "teal_light": get_mat("M_TealLight", (0.24, 0.65, 0.62), roughness=0.86, specular=0.15),
        "auburn": get_mat("M_Auburn", (0.60, 0.20, 0.10), roughness=0.72, specular=0.25),
        "hair_brown": get_mat("M_HairBrown", (0.24, 0.15, 0.10), roughness=0.74, specular=0.24),
        "skin": get_mat("M_Skin", (0.96, 0.81, 0.71), roughness=0.78, specular=0.18),
        "eye_white": get_mat("M_EyeWhite", (0.97, 0.97, 0.98), roughness=0.65, specular=0.20),
        "eye_dark": get_mat("M_EyeDark", (0.07, 0.08, 0.12), roughness=0.55, specular=0.25),
        "eye_blue": get_mat("M_EyeBlue", (0.18, 0.48, 0.82), roughness=0.50, specular=0.25),
        "eye_emerald": get_mat("M_EyeEmerald", (0.14, 0.68, 0.48), roughness=0.50, specular=0.25),
        "gold": get_mat("M_Gold", (0.90, 0.72, 0.22), metallic=0.75, roughness=0.38, specular=0.45),
        "steel": get_mat("M_Steel", (0.76, 0.80, 0.86), metallic=0.82, roughness=0.32, specular=0.50),
        "iron": get_mat("M_Iron", (0.17, 0.18, 0.20), metallic=0.68, roughness=0.52, specular=0.35),
        "limestone": get_mat("M_Limestone", (0.70, 0.67, 0.59), roughness=0.92, specular=0.10),
        "limestone_dark": get_mat("M_LimestoneDark", (0.48, 0.46, 0.41), roughness=0.94, specular=0.10),
        "moss": get_mat("M_Moss", (0.24, 0.48, 0.20), roughness=0.92, specular=0.08),
        "ivy": get_mat("M_Ivy", (0.14, 0.40, 0.16), roughness=0.86, specular=0.12),
        "plaster": get_mat("M_Plaster", (0.92, 0.88, 0.78), roughness=0.92, specular=0.10),
        "timber": get_mat("M_Timber", (0.22, 0.13, 0.08), roughness=0.88, specular=0.12),
        "shingle_red": get_mat("M_ShingleRed", (0.68, 0.22, 0.16), roughness=0.88, specular=0.12),
        "wood": get_mat("M_Wood", (0.36, 0.25, 0.16), roughness=0.90, specular=0.10),
        "leaf_green": get_mat("M_LeafGreen", (0.20, 0.56, 0.20), roughness=0.88, specular=0.10),
        "leaf_sun": get_mat("M_LeafSun", (0.45, 0.78, 0.22), roughness=0.86, specular=0.12),
        "leaf_deep": get_mat("M_LeafDeep", (0.09, 0.34, 0.15), roughness=0.90, specular=0.08),
        "fir_green": get_mat("M_FirGreen", (0.08, 0.28, 0.15), roughness=0.90, specular=0.08),
        "fir_mid": get_mat("M_FirMid", (0.12, 0.36, 0.18), roughness=0.88, specular=0.10),
        "flower_yellow": get_mat("M_FlowerYellow", (0.98, 0.82, 0.18), roughness=0.80, specular=0.12),
        "flower_blue": get_mat("M_FlowerBlue", (0.30, 0.62, 0.96), roughness=0.80, specular=0.12),
        "flower_pink": get_mat("M_FlowerPink", (0.96, 0.52, 0.68), roughness=0.80, specular=0.12),
        "flower_white": get_mat("M_FlowerWhite", (0.96, 0.95, 0.92), roughness=0.80, specular=0.12),
        "amber": get_mat("M_Amber", (1.00, 0.68, 0.12), roughness=0.35, specular=0.30, emission=(1.00, 0.68, 0.12), emission_strength=2.2),
        "mana": get_mat("M_Mana", (0.12, 0.85, 0.92), roughness=0.25, specular=0.35, emission=(0.12, 0.85, 0.92), emission_strength=1.8),
        "violet": get_mat("M_Violet", (0.52, 0.32, 0.92), roughness=0.28, specular=0.35, emission=(0.52, 0.32, 0.92), emission_strength=1.3),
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
    for sx in (-0.12, 0.12):
        add_part(parts, cyl_fn(0.075, 0.085, 0.42, 10), P["leather_dark"], loc=(sx, 0, 0.21))
        add_part(parts, box_fn(0.13, 0.21, 0.09), P["leather_dark"], loc=(sx, -0.04, 0.045))
        add_part(parts, cyl_fn(0.085, 0.095, 0.38, 10), P["leather"], loc=(sx, 0, 0.58))
    add_part(parts, cyl_fn(0.22, 0.18, 0.30, 12), P["tunic_cream"], loc=(0, 0, 0.80))
    add_part(parts, cyl_fn(0.225, 0.225, 0.025, 12), P["gold"], loc=(0, 0, 0.66))
    add_part(parts, cyl_fn(0.19, 0.19, 0.08, 12), P["leather"], loc=(0, 0, 0.90))
    add_part(parts, box_fn(0.07, 0.05, 0.07), P["gold"], loc=(0, -0.18, 0.90))
    add_part(parts, cyl_fn(0.17, 0.21, 0.44, 12), P["tunic_cream"], loc=(0, 0, 1.14))
    # Blue traveler cloak & hood collar
    add_part(parts, cyl_fn(0.27, 0.19, 0.20, 12), P["cloak_blue"], loc=(0, 0.01, 1.33))
    detail.mantle(parts, P, False)
    add_part(parts, cyl_fn(0.15, 0.17, 0.10, 12), P["cloak_blue"], loc=(0, 0.04, 1.44), rot=(-0.25, 0, 0))
    add_part(parts, cyl_fn(0.06, 0.05, 0.48, 10), P["tunic_cream"], loc=(-0.25, -0.03, 1.10), rot=(0.15, 0.15, 0))
    add_part(parts, cyl_fn(0.06, 0.05, 0.48, 10), P["tunic_cream"], loc=(0.25, -0.05, 1.10), rot=(0.25, -0.15, 0))
    # Travel pack with bedroll
    add_part(parts, box_fn(0.30, 0.20, 0.36), P["leather"], loc=(0, 0.24, 1.16))
    add_part(parts, cyl_fn(0.07, 0.07, 0.34, 10), P["tunic_cream"], loc=(0, 0.25, 1.38), rot=(0, 1.57, 0))
    add_part(parts, box_fn(0.12, 0.12, 0.14), P["leather_dark"], loc=(0.18, 0.20, 1.06))
    # Sword at left hip
    add_part(parts, cyl_fn(0.022, 0.018, 0.78, 8), P["leather_dark"], loc=(-0.22, 0.06, 0.76), rot=(1.15, 0, 0.12))
    add_part(parts, box_fn(0.16, 0.03, 0.03), P["gold"], loc=(-0.24, -0.24, 0.93), rot=(1.15, 0, 0.12))
    add_part(parts, cyl_fn(0.018, 0.018, 0.18, 8), P["leather"], loc=(-0.25, -0.32, 0.97), rot=(1.15, 0, 0.12))
    add_part(parts, sphere_fn(0.13, 14, 10), P["skin"], loc=(0, 0, 1.56), smooth=True)
    # Expressive anime eyes & brows facing -Y
    for sx in (-0.048, 0.048):
        add_part(parts, sphere_fn(0.026, 10, 8), P["eye_white"], loc=(sx, -0.118, 1.565), scale=(1.1, 0.5, 1.25))
        add_part(parts, sphere_fn(0.019, 10, 8), P["eye_blue"], loc=(sx, -0.125, 1.565), scale=(1.0, 0.5, 1.2))
        add_part(parts, sphere_fn(0.010, 8, 6), P["eye_dark"], loc=(sx, -0.129, 1.563), scale=(1.0, 0.5, 1.1))
        add_part(parts, sphere_fn(0.005, 6, 4), P["eye_white"], loc=(sx - 0.008, -0.132, 1.576))
        add_part(parts, box_fn(0.042, 0.012, 0.008), P["hair_brown"], loc=(sx, -0.124, 1.602))
    # Layered anime hair & side locks
    add_part(parts, sphere_fn(0.14, 14, 10), P["hair_brown"], loc=(0, 0.02, 1.60), scale=(1.04, 1.08, 0.92))
    for sx, rz in ((-0.07, 0.25), (0.0, 0.0), (0.07, -0.25)):
        add_part(parts, cyl_fn(0.042, 0.006, 0.13, 6), P["hair_brown"], loc=(sx, -0.11, 1.63), rot=(0.35, rz, 0))
    for sx in (-0.12, 0.12):
        add_part(parts, cyl_fn(0.032, 0.008, 0.18, 6), P["hair_brown"], loc=(sx, -0.05, 1.52), rot=(0.15, 0, 0))

    detail.locks(parts, P, False)
    for x in (-.095, .095):
        add_part(parts, box_fn(.035,.025,.36), P["leather_dark"], loc=(x,.345,1.16))
        add_part(parts, box_fn(.045,.032,.035), P["gold"], loc=(x,.352,1.18))
        add_part(parts, cyl_fn(.074,.074,.027,18), P["leather_dark"], loc=(x,.25,1.38), rot=(0,1.57,0))
    return finalize_model("Hero", parts, target_height=1.80)


def build_mage(P):
    parts = []
    add_part(parts, cyl_fn(0.32, 0.18, 0.88, 14), P["teal"], loc=(0, 0, 0.44), smooth=True)
    add_part(parts, cyl_fn(0.33, 0.29, 0.14, 14), P["tunic_cream"], loc=(0, 0, 0.07), smooth=True)
    add_part(parts, cyl_fn(0.20, 0.20, 0.09, 14), P["gold"], loc=(0, 0, 0.88))
    add_part(parts, cyl_fn(0.17, 0.21, 0.46, 12), P["teal_light"], loc=(0, 0, 1.13))
    add_part(parts, cyl_fn(0.25, 0.15, 0.18, 12), P["teal"], loc=(0, 0, 1.34))
    add_part(parts, box_fn(0.15, 0.22, 0.36), P["teal"], loc=(-0.24, -0.04, 1.12), rot=(0.2, 0.2, 0))
    add_part(parts, box_fn(0.15, 0.22, 0.36), P["teal"], loc=(0.24, -0.10, 1.14), rot=(0.55, -0.2, 0))
    add_part(parts, sphere_fn(0.13, 14, 10), P["skin"], loc=(0, 0, 1.54), smooth=True)
    # Expressive anime eyes & brows facing -Y
    for sx in (-0.046, 0.046):
        add_part(parts, sphere_fn(0.027, 10, 8), P["eye_white"], loc=(sx, -0.118, 1.545), scale=(1.1, 0.5, 1.3))
        add_part(parts, sphere_fn(0.020, 10, 8), P["eye_emerald"], loc=(sx, -0.125, 1.545), scale=(1.0, 0.5, 1.25))
        add_part(parts, sphere_fn(0.010, 8, 6), P["eye_dark"], loc=(sx, -0.129, 1.543), scale=(1.0, 0.5, 1.1))
        add_part(parts, sphere_fn(0.005, 6, 4), P["eye_white"], loc=(sx - 0.008, -0.132, 1.557))
        add_part(parts, box_fn(0.042, 0.012, 0.008), P["auburn"], loc=(sx, -0.124, 1.582))
    # Layered auburn hair, bangs & side locks
    add_part(parts, sphere_fn(0.14, 14, 10), P["auburn"], loc=(0, 0.02, 1.58), scale=(1.04, 1.08, 0.92))
    add_part(parts, cyl_fn(0.13, 0.05, 0.44, 10), P["auburn"], loc=(0, 0.10, 1.38), rot=(-0.25, 0, 0))
    for sx, rz in ((-0.06, 0.2), (0.06, -0.2)):
        add_part(parts, cyl_fn(0.040, 0.006, 0.12, 6), P["auburn"], loc=(sx, -0.11, 1.61), rot=(0.35, rz, 0))
    for sx in (-0.12, 0.12):
        add_part(parts, cyl_fn(0.032, 0.008, 0.22, 6), P["auburn"], loc=(sx, -0.05, 1.48), rot=(0.12, 0, 0))
    add_part(parts, cyl_fn(0.142, 0.142, 0.03, 14), P["gold"], loc=(0, 0, 1.61))
    sx, sy = 0.34, -0.18
    add_part(parts, cyl_fn(0.025, 0.030, 1.72, 10), P["wood"], loc=(sx, sy, 0.86))
    add_part(parts, cyl_fn(0.075, 0.035, 0.16, 8), P["wood"], loc=(sx, sy, 1.74))
    add_part(parts, cyl_fn(0.09, 0.09, 0.03, 10), P["gold"], loc=(sx, sy, 1.85), rot=(1.57, 0, 0))
    add_part(parts, sphere_fn(0.065, 10, 8), P["amber"], loc=(sx, sy, 1.85), smooth=True)

    detail.locks(parts, P, True)
    detail.mantle(parts, P, True)
    return finalize_model("Mage", parts, target_height=1.80)


def build_guardian(P):
    parts = []
    for sx in (-0.18, 0.18):
        add_part(parts, box_fn(0.22, 0.28, 0.18), P["limestone_dark"], loc=(sx, -0.02, 0.09))
        add_part(parts, box_fn(0.20, 0.22, 0.56), P["limestone"], loc=(sx, 0, 0.46))
    add_part(parts, box_fn(0.44, 0.32, 0.22), P["limestone_dark"], loc=(0, 0, 0.82))
    add_part(parts, box_fn(0.62, 0.42, 0.54), P["limestone"], loc=(0, 0, 1.18))
    add_part(parts, box_fn(0.32, 0.18, 0.10), P["moss"], loc=(-0.15, 0.05, 1.46))
    add_part(parts, sphere_fn(0.09, 10, 8), P["amber"], loc=(0, -0.21, 1.20))
    for sx, rz in ((-0.44, 0.15), (0.44, -0.15)):
        add_part(parts, box_fn(0.28, 0.34, 0.28), P["limestone"], loc=(sx, 0, 1.38), rot=(0, rz, 0))
        add_part(parts, box_fn(0.24, 0.28, 0.08), P["moss"], loc=(sx, 0, 1.52), rot=(0, rz, 0))
        add_part(parts, box_fn(0.20, 0.22, 0.56), P["limestone_dark"], loc=(sx * 1.04, -0.04, 0.98))
    add_part(parts, box_fn(0.28, 0.26, 0.30), P["limestone"], loc=(0, -0.02, 1.60))
    for sx in (-0.06, 0.06):
        add_part(parts, sphere_fn(0.03, 8, 6), P["amber"], loc=(sx, -0.15, 1.62))

    return finalize_model("Guardian", parts, target_height=1.82)


# --- ENVIRONMENT PROPS ---

def build_tree(P):
    parts = []
    for ang in (0.0, 1.5, 3.1, 4.7):
        add_part(parts, cyl_fn(0.22, 0.08, 0.9, 8), P["wood"],
                 loc=(math.cos(ang) * 0.40, math.sin(ang) * 0.40, 0.28),
                 rot=(math.sin(ang) * 0.8, -math.cos(ang) * 0.8, 0))
    add_part(parts, cyl_fn(0.42, 0.28, 1.6, 10), P["wood"], loc=(0, 0, 0.8), rot=(0.05, -0.06, 0))
    add_part(parts, cyl_fn(0.28, 0.18, 1.5, 10), P["wood"], loc=(0.14, -0.04, 2.2), rot=(-0.08, 0.18, 0))
    for i in range(9):
        angle = i*math.tau/9
        start = Vector((.14, -.04, 1.85+i*.1))
        end = Vector((1.39*math.cos(angle), 1.15*math.sin(angle), 3.94))
        fork = start.lerp(end,.54) - Vector((0,0,.24))
        for a,b,r in ((start,fork,.15),(fork,end,.095)):
            axis = b-a
            add_part(parts, cyl_fn(r,r*.6,axis.length+.08,12), P["wood"],
                     loc=(a+b)*.5, rot=axis.to_track_quat('Z','Y').to_euler())
    clusters = [
        (0.0, 0.0, 4.35, 1.40, 1.30, 0.82, P["leaf_green"]),
        (-1.15, -0.45, 3.80, 0.98, 0.92, 0.65, P["leaf_deep"]),
        (1.25, 0.35, 3.95, 1.05, 0.95, 0.66, P["leaf_green"]),
        (0.15, 1.05, 4.00, 0.92, 0.88, 0.60, P["leaf_sun"]),
        (0.20, -0.95, 4.10, 0.88, 0.86, 0.58, P["leaf_sun"]),
        (-0.40, 0.40, 4.70, 0.85, 0.85, 0.58, P["leaf_sun"]),
    ]
    for x, y, z, sx, sy, sz, mat in clusters:
        add_part(parts, sphere_fn(1.0, 12, 8), mat, loc=(x, y, z), scale=(sx, sy, sz), smooth=True)

    detail.canopy(parts, P, clusters)
    return finalize_model("Tree", parts, target_height=5.00)


def build_gate(P):
    parts = []
    for sx in (-2.20, 2.20):
        add_part(parts, box_fn(1.10, 1.10, 0.55), P["limestone_dark"], loc=(sx, 0, 0.275))
        add_part(parts, box_fn(0.86, 0.86, 3.10), P["limestone"], loc=(sx, 0, 2.10))
        add_part(parts, box_fn(0.96, 0.96, 0.24), P["limestone_dark"], loc=(sx, 0, 3.72))
        for k in range(1, 7):
            add_part(parts, box_fn(.89,.89,.045), P["limestone_dark"], loc=(sx,0,.55+k*.44))
    detail.voussoirs(parts, P)
    moss_spots = [
        (-2.20, -0.35, 0.65, 0.65, 0.30, 0.28, P["moss"]),
        (2.15, -0.30, 2.80, 0.55, 0.30, 0.50, P["ivy"]),
        (-2.20, -0.44, 1.85, 0.26, 0.14, 0.90, P["ivy"]),
    ]
    for x, y, z, sx, sy, sz, mat in moss_spots:
        add_part(parts, sphere_fn(0.5, 8, 6), mat, loc=(x, y, z), scale=(sx, sy, sz), smooth=True)

    return finalize_model("Gate", parts, target_width=6.00)


def build_altar(P):
    parts = []
    add_part(parts, box_fn(2.00, 1.60, 0.22), P["limestone_dark"], loc=(0, 0, 0.11))
    add_part(parts, box_fn(1.64, 1.28, 0.22), P["limestone"], loc=(0, 0, 0.33))
    add_part(parts, box_fn(1.30, 0.92, 0.62), P["limestone"], loc=(0, 0, 0.75))
    add_part(parts, box_fn(1.44, 1.06, 0.12), P["limestone_dark"], loc=(0, 0, 1.12))
    add_part(parts, box_fn(1.48, 1.10, 0.06), P["gold"], loc=(0, 0, 1.04))
    add_part(parts, sphere_fn(0.22, 8, 6), P["moss"], loc=(-0.78, -0.58, 0.25), scale=(1.2, 0.8, 0.6), smooth=True)
    add_part(parts, sphere_fn(0.18, 8, 6), P["moss"], loc=(0.68, 0.45, 0.45), scale=(1.1, 0.8, 0.6), smooth=True)
    for sx in (-0.56, 0.56):
        for sy in (-0.38, 0.38):
            add_part(parts, cyl_fn(0.045, 0.04, 0.36, 8), P["gold"], loc=(sx, sy, 1.36))
    add_part(parts, cyl_fn(0.26, 0.34, 0.18, 12), P["gold"], loc=(0, 0, 1.27))
    add_part(parts, sphere_fn(0.16, 12, 8), P["amber"], loc=(0, 0, 1.54), smooth=True)

    return finalize_model("Altar", parts, target_width=2.00)


def build_crystal(P):
    parts = []
    add_part(parts, cyl_fn(0.48, 0.38, 0.24, 8), P["limestone_dark"], loc=(0, 0, 0.12))
    add_part(parts, cyl_fn(0.40, 0.40, 0.06, 12), P["gold"], loc=(0, 0, 0.26))
    add_part(parts, cyl_fn(0.22, 0.16, 1.05, 6), P["mana"], loc=(0, 0, 0.72))
    add_part(parts, cyl_fn(0.16, 0.0, 0.32, 6), P["mana"], loc=(0, 0, 1.40))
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
    add_part(parts, cyl_fn(0.32, 0.26, 0.28, 8), P["limestone_dark"], loc=(0, 0, 0.14))
    add_part(parts, cyl_fn(0.06, 0.05, 1.32, 8), P["iron"], loc=(0, 0, 0.94))
    add_part(parts, box_fn(0.06, 0.44, 0.06), P["iron"], loc=(0, -0.16, 1.62))
    add_part(parts, cyl_fn(0.02, 0.02, 0.14, 6), P["iron"], loc=(0, -0.34, 1.54))
    add_part(parts, cyl_fn(0.16, 0.13, 0.28, 6), P["amber"], loc=(0, -0.34, 1.32))
    add_part(parts, cyl_fn(0.22, 0.04, 0.16, 6), P["iron"], loc=(0, -0.34, 1.52))
    add_part(parts, cyl_fn(0.16, 0.18, 0.05, 6), P["iron"], loc=(0, -0.34, 1.16))
    for i in range(4):
        a = i * math.pi * 0.5 + 0.4
        add_part(parts, box_fn(0.025, 0.025, 0.30), P["iron"],
                 loc=(math.cos(a) * 0.16, -0.34 + math.sin(a) * 0.16, 1.32))

    return finalize_model("Lantern", parts, target_height=2.00)


def build_pillar(P):
    parts = []
    add_part(parts, box_fn(0.92, 0.92, 0.28), P["limestone_dark"], loc=(0, 0, 0.14))
    add_part(parts, box_fn(0.76, 0.76, 0.24), P["limestone"], loc=(0, 0, 0.40))
    add_part(parts, cyl_fn(0.30, 0.27, 2.30, 12), P["limestone"], loc=(0, 0, 1.65))
    for z in (0.65, 1.85):
        add_part(parts, cyl_fn(0.33, 0.33, 0.09, 12), P["limestone_dark"], loc=(0, 0, z))
    add_part(parts, box_fn(0.32, 0.36, 0.65), P["limestone"], loc=(-0.10, 0.06, 2.98), rot=(0.15, -0.18, 0.3))
    add_part(parts, box_fn(0.28, 0.26, 0.45), P["limestone_dark"], loc=(0.12, -0.08, 2.90), rot=(-0.2, 0.15, -0.2))
    add_part(parts, sphere_fn(0.24, 8, 6), P["moss"], loc=(-0.24, -0.20, 0.55), scale=(1.0, 0.8, 0.7), smooth=True)
    add_part(parts, sphere_fn(0.20, 8, 6), P["ivy"], loc=(0.20, -0.22, 2.40), scale=(0.8, 0.7, 1.4), smooth=True)

    return finalize_model("Pillar", parts, target_height=3.50)


# --- NEW MODELS ---

def build_cottage(P):
    parts = []
    add_part(parts, box_fn(4.80, 3.80, 0.45), P["limestone_dark"], loc=(0, 0, 0.225))
    add_part(parts, box_fn(4.50, 3.50, 2.20), P["plaster"], loc=(0, 0, 1.55))
    for sx in (-2.24, -0.75, 0.75, 2.24):
        add_part(parts, box_fn(0.14, 3.56, 2.22), P["timber"], loc=(sx, 0, 1.55))
    for sz in (0.50, 1.55, 2.60):
        add_part(parts, box_fn(4.58, 3.56, 0.14), P["timber"], loc=(0, 0, sz))
    add_part(parts, box_fn(0.85, 0.12, 1.55), P["timber"], loc=(0, -1.76, 1.22))
    for sx in (-1.48, 1.48):
        add_part(parts, box_fn(0.68, 0.12, 0.68), P["amber"], loc=(sx, -1.76, 1.72))
        add_part(parts, box_fn(0.76, 0.10, 0.08), P["timber"], loc=(sx, -1.77, 1.36))
    for sy, rx in ((-1.05, 0.68), (1.05, -0.68)):
        add_part(parts, box_fn(5.00, 2.65, 0.22), P["shingle_red"], loc=(0, sy, 3.45), rot=(rx, 0, 0))
    for sx in (-2.20, 2.20):
        add_part(parts, cyl_fn(1.75, 0.05, 0.20, 4), P["plaster"], loc=(sx, 0, 3.30), rot=(0, 1.57, 0.785))
    add_part(parts, box_fn(0.65, 0.65, 2.40), P["limestone"], loc=(1.55, 0.85, 3.85))
    add_part(parts, box_fn(0.78, 0.78, 0.16), P["limestone_dark"], loc=(1.55, 0.85, 5.08))

    return finalize_model("Cottage", parts, target_width=5.00)


def build_fir(P):
    parts = []
    add_part(parts, cyl_fn(0.28, 0.12, 2.40, 10), P["wood"], loc=(0, 0, 1.20))
    tiers = [
        (1.90, 1.55, 1.65, P["fir_green"]),
        (2.85, 1.25, 1.50, P["fir_mid"]),
        (3.75, 0.98, 1.35, P["fir_green"]),
        (4.55, 0.72, 1.20, P["fir_mid"]),
        (5.30, 0.46, 1.15, P["fir_green"]),
    ]
    for z, r, h, mat in tiers:
        add_part(parts, cyl_fn(r, 0.02, h, 10), mat, loc=(0, 0, z))

    return finalize_model("Fir", parts, target_height=6.00)


def build_flowers(P):
    parts = []
    tufts = [
        (0.0, 0.0, 0.10, 0.35, 0.35, 0.18, P["leaf_green"]),
        (-0.32, -0.18, 0.09, 0.28, 0.26, 0.16, P["leaf_deep"]),
        (0.30, 0.16, 0.09, 0.28, 0.28, 0.16, P["leaf_sun"]),
        (0.18, -0.28, 0.08, 0.25, 0.25, 0.15, P["leaf_green"]),
    ]
    for x, y, z, sx, sy, sz, mat in tufts:
        add_part(parts, sphere_fn(0.5, 8, 6), mat, loc=(x, y, z), scale=(sx, sy, sz), smooth=True)
    blooms = [
        (0.00, 0.00, 0.52, P["flower_yellow"], 0.09),
        (-0.22, -0.15, 0.44, P["flower_blue"], 0.08),
        (0.24, -0.12, 0.48, P["flower_pink"], 0.085),
        (-0.12, 0.22, 0.42, P["flower_white"], 0.08),
        (0.18, 0.24, 0.50, P["flower_yellow"], 0.075),
        (-0.36, 0.05, 0.38, P["flower_pink"], 0.075),
        (0.36, -0.02, 0.40, P["flower_blue"], 0.075),
    ]
    for x, y, z, mat, r in blooms:
        add_part(parts, cyl_fn(0.012, 0.010, z, 6), P["leaf_green"], loc=(x, y, z * 0.5))
        add_part(parts, sphere_fn(r, 8, 6), mat, loc=(x, y, z), scale=(1.1, 1.1, 0.65), smooth=True)

    return finalize_model("Flowers", parts, target_height=0.60)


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
    palette["lime"] = get_mat("LeafTips", (.58,.79,.18))
    palette["chestnut"] = get_mat("Chestnut", (.39,.19,.095))
    palette["copper"] = get_mat("Copper", (.73,.27,.09))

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
        build_cottage,
        build_fir,
        build_flowers,
    ]

    models = [fn(palette) for fn in builders]

    # Export each model individually at origin (0,0,0) before spacing for .blend preview
    for obj in models:
        out_path = os.path.join(FBX_DIR, f"{obj.name}.fbx")
        export_fbx(obj, out_path)
        print(f"EXPORTED: {out_path} ({len(obj.data.loop_triangles)} triangles)")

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

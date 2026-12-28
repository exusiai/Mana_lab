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
        "lip": get_mat("M_Lip", (0.88, 0.56, 0.52), roughness=0.62, specular=0.22),
        "eye_white": get_mat("M_EyeWhite", (0.97, 0.97, 0.98), roughness=0.65, specular=0.20),
        "eye_dark": get_mat("M_EyeDark", (0.07, 0.08, 0.12), roughness=0.55, specular=0.25),
        "eye_blue": get_mat("M_EyeBlue", (0.18, 0.48, 0.82), roughness=0.50, specular=0.25),
        "eye_blue_light": get_mat("M_EyeBlueLight", (0.42, 0.76, 0.98), roughness=0.45, specular=0.28),
        "eye_emerald": get_mat("M_EyeEmerald", (0.14, 0.68, 0.48), roughness=0.50, specular=0.25),
        "eye_emerald_light": get_mat("M_EyeEmeraldLight", (0.38, 0.90, 0.70), roughness=0.45, specular=0.28),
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


# --- ACTORS (facing -Y in Blender -> +Z in Unity, 1.80m tall, ~6.7-head slim anime anatomy) ---

def build_hero(P):
    parts = []

    # 1. Slim Shaped Legs & Traveler Boots (hip=1.01m [56%], knee=0.56m [31%])
    for side in (-1.0, 1.0):
        sx = side * 0.076
        tag = "L" if side < 0 else "R"
        # Shaped leather trousers from hip through sculpted knee into boot top
        leg_rings = [
            ((sx, 0.004, 0.41), 0.047, 0.051),
            ((sx, 0.001, 0.558), 0.048, 0.052),   # knee (31%)
            ((sx, 0.003, 0.72), 0.058, 0.062),    # mid-thigh
            ((sx * 0.96, 0.005, 0.88), 0.066, 0.070),
            ((sx * 0.92, 0.006, 1.01), 0.068, 0.072),  # hip (56%)
        ]
        detail.loft_tube(parts, f"HeroLeg_{tag}", leg_rings, P["leather"], segs=18)
        detail.sculpted_boot(parts, f"HeroBoot_{tag}", sx, P["leather_dark"], P["leather"])

    # 2. Slim Shaped Torso & Cream Tunic (waist=1.12m, chest=1.30m, shoulders=1.385m, neck=1.44m [80%])
    tunic_skirt_rings = [
        ((0.0, 0.004, 0.72), 0.175, 0.132, 0.0, 0.0, 0.045, 8),   # flared pleated hem
        ((0.0, 0.004, 0.755), 0.170, 0.128, 0.0, 0.0, 0.040, 8),  # gold trim line
        ((0.0, 0.004, 0.88), 0.146, 0.110, 0.0, 0.0, 0.025, 8),
        ((0.0, 0.004, 1.008), 0.132, 0.098, 0.0, 0.0, 0.012, 8),  # hip (56%)
        ((0.0, 0.002, 1.12), 0.106, 0.080),                       # slim waist
    ]
    detail.loft_tube(
        parts, "HeroTunicSkirt", tunic_skirt_rings, P["tunic_cream"], segs=28,
        materials=[P["tunic_cream"], P["gold"]],
        mat_fn=lambda r: 1 if r == 0 else 0,
    )

    bodice_rings = [
        ((0.0, 0.002, 1.11), 0.105, 0.080),
        ((0.0, 0.000, 1.21), 0.122, 0.090),
        ((0.0, -0.003, 1.31), 0.136, 0.096),   # athletic slim anime chest
        ((0.0, 0.000, 1.385), 0.132, 0.084),   # shoulder line
        ((0.0, 0.004, 1.420), 0.068, 0.062),   # collarbone / neckline
    ]
    detail.loft_tube(parts, "HeroBodice", bodice_rings, P["tunic_cream"], segs=24)

    # Sculpted leather waist belt + gold buckle + right hip pouch
    belt_rings = [
        ((0.0, 0.002, 1.085), 0.115, 0.088),
        ((0.0, 0.002, 1.135), 0.113, 0.086),
    ]
    detail.loft_tube(parts, "HeroBelt", belt_rings, P["leather_dark"], segs=24)
    add_part(parts, box_fn(0.052, 0.022, 0.054), P["gold"], loc=(0.0, -0.088, 1.110))
    add_part(parts, box_fn(0.030, 0.024, 0.032), P["leather_dark"], loc=(0.0, -0.089, 1.110))
    # Small leather hip pouch on right side
    add_part(parts, box_fn(0.055, 0.075, 0.085), P["leather"], loc=(0.135, -0.015, 1.045), rot=(0.0, -0.10, 0.0))
    add_part(parts, box_fn(0.058, 0.078, 0.022), P["leather_dark"], loc=(0.136, -0.015, 1.078), rot=(0.0, -0.10, 0.0))

    # Slender Anime Neck (centered at 1.44m = 80%, top tucked cleanly behind jawline)
    neck_rings = [
        ((0.0, 0.008, 1.395), 0.052, 0.048),
        ((0.0, 0.012, 1.440), 0.033, 0.035),
        ((0.0, 0.016, 1.495), 0.031, 0.033),
        ((0.0, 0.018, 1.535), 0.030, 0.032),
    ]
    detail.loft_tube(parts, "HeroNeck", neck_rings, P["skin"], segs=18)

    # 3. Shaped Shoulders, Sleeved Arms, Leather Bracers & Sculpted Hands (shoulder span +-0.117m = 13%)
    for side in (-1.0, 1.0):
        tag = "L" if side < 0 else "R"
        arm_pts = [
            Vector((side * 0.117, 0.004, 1.375)),   # shoulder joint (13% span)
            Vector((side * 0.156, 0.006, 1.325)),   # deltoid curve (tucked cleanly under cloak collar)
            Vector((side * 0.194, 0.010, 1.170)),   # elbow
            Vector((side * 0.218, -0.024, 1.020)),  # forearm
            Vector((side * 0.224, -0.048, 0.945)),  # wrist
        ]
        detail.loft_path(
            parts, f"HeroSleeve_{tag}", arm_pts[:4],
            [(0.044, 0.044), (0.040, 0.040), (0.035, 0.035), (0.031, 0.031)],
            P["tunic_cream"], segs=16,
        )
        # Leather bracer cuff on lower forearm
        detail.loft_path(
            parts, f"HeroBracer_{tag}", arm_pts[3:],
            [(0.033, 0.033), (0.027, 0.027)],
            P["leather_dark"], segs=16,
        )
        wrist = arm_pts[-1]
        hand_dir = (arm_pts[-1] - arm_pts[-2]).normalized()
        detail.sculpted_hand(parts, f"HeroHand_{tag}", wrist, hand_dir, Vector((-side, -0.25, 0.0)), P["skin"], grip=False)

    # 4. Shaped Blue Traveler Cloak (solidified thickness, open front collar + gold clasp, zero clipping)
    # Shoulder capelet collar draping cleanly OVER the shoulders & sleeves, leaving front neck open
    collar_grid = []
    n_rows, n_cols = 10, 30
    for r in range(n_rows):
        tr = r / (n_rows - 1)
        row = []
        for c in range(n_cols):
            ang = ((c / (n_cols - 1)) - 0.5) * 4.95
            rad_x = 0.078 + 0.148 * (tr ** 0.70)
            rad_y = 0.074 + 0.090 * (tr ** 0.75)
            fold = 0.005 * tr * math.cos(ang * 8.0)
            x = math.sin(ang) * (rad_x + fold)
            y = math.cos(ang) * (rad_y + fold) + 0.010
            z = 1.448 - 0.148 * (tr ** 1.15) - 0.014 * (1.0 - math.cos(ang)) * tr
            row.append(Vector((x, y, z)))
        collar_grid.append(row)
    detail.solid_drape(
        parts, "HeroCloakCollar", collar_grid, 0.012,
        [P["cloak_blue"], P["gold"]],
        mat_fn=lambda r, c, nr, nc: 1 if r == nr - 2 else 0,
    )
    # Gold cloak clasp at front collarbone
    add_part(parts, sphere_fn(0.018, 12, 8), P["gold"], loc=(0.0, -0.072, 1.385), scale=(1.2, 0.6, 1.0), smooth=True)

    # Flowing solid back cloak (draping cleanly from shoulders down to calf, behind torso)
    cloak_grid = []
    c_rows, c_cols = 14, 24
    for r in range(c_rows):
        tr = r / (c_rows - 1)
        row = []
        for c in range(c_cols):
            u = (c / (c_cols - 1)) * 2.0 - 1.0  # -1..1
            ang = u * 1.28
            fold = (0.008 + 0.020 * tr) * math.cos(u * math.pi * 5.0)
            rad_x = 0.165 + 0.105 * tr
            rad_y = 0.105 + 0.078 * tr
            x = math.sin(ang) * (rad_x + fold)
            y = math.cos(ang) * (rad_y + fold) + 0.014 + 0.050 * (tr ** 1.3)
            z = 1.385 - 0.96 * tr + 0.035 * (tr * tr) * abs(u)
            row.append(Vector((x, y, z)))
        cloak_grid.append(row)
    detail.solid_drape(
        parts, "HeroCloakBack", cloak_grid, 0.011,
        [P["cloak_blue"], P["gold"]],
        mat_fn=lambda r, c, nr, nc: 1 if (r == nr - 2 or c == 0 or c == nc - 2) else 0,
    )

    # 5. Contoured Traveler Pack + Rolled Bedroll + Shoulder Straps (resting cleanly behind cloak)
    pack_rings = [
        ((0.0, 0.215, 1.02), 0.112, 0.068),
        ((0.0, 0.222, 1.10), 0.128, 0.078),
        ((0.0, 0.220, 1.24), 0.124, 0.075),
        ((0.0, 0.210, 1.32), 0.108, 0.064),
    ]
    detail.loft_tube(parts, "HeroPack", pack_rings, P["leather"], segs=18)
    # Bedroll strapped on top
    add_part(parts, cyl_fn(0.052, 0.052, 0.28, 16), P["tunic_cream"], loc=(0.0, 0.215, 1.365), rot=(0.0, 1.5708, 0.0), smooth=True)
    for sx in (-0.075, 0.075):
        # Bedroll binding straps
        add_part(parts, cyl_fn(0.056, 0.056, 0.022, 16), P["leather_dark"], loc=(sx, 0.215, 1.365), rot=(0.0, 1.5708, 0.0))
        # Pack front straps & gold buckles
        add_part(parts, box_fn(0.026, 0.018, 0.26), P["leather_dark"], loc=(sx, 0.296, 1.175))
        add_part(parts, box_fn(0.034, 0.024, 0.028), P["gold"], loc=(sx, 0.300, 1.195))
        # Shoulder straps curving cleanly over the cloak shoulders
        strap_pts = detail._smooth_curve([
            Vector((sx * 1.15, 0.165, 1.320)),
            Vector((sx * 1.32, 0.055, 1.440)),
            Vector((sx * 1.25, -0.072, 1.385)),
            Vector((sx * 1.12, -0.098, 1.235)),
            Vector((sx * 1.12, -0.085, 1.115)),
        ], samples=12)
        detail.loft_path(parts, f"HeroStrap_{'L' if sx < 0 else 'R'}", strap_pts,
                         [(0.014, 0.005)] * len(strap_pts), P["leather_dark"], segs=8)
    # Side pack pouch
    add_part(parts, box_fn(0.070, 0.085, 0.115), P["leather_dark"], loc=(0.145, 0.210, 1.115))

    # 6. Sleek Sword in Scabbard at Left Hip (routed cleanly outside left leg, hand, & cloak — zero clipping!)
    scab_pts = [
        Vector((-0.160, -0.105, 1.015)),
        Vector((-0.190, 0.010, 0.800)),
        Vector((-0.235, 0.155, 0.525)),
    ]
    detail.loft_path(parts, "HeroScabbard", scab_pts, [(0.021, 0.011), (0.019, 0.010), (0.012, 0.008)], P["leather_dark"], segs=10)
    # Gold scabbard chape tip
    tip_dir = (scab_pts[2] - scab_pts[1]).normalized()
    detail.loft_path(parts, "HeroScabTip", [scab_pts[2] - tip_dir * 0.045, scab_pts[2]],
                     [(0.014, 0.009), (0.009, 0.007)], P["gold"], segs=10)
    # Crossguard, wrapped leather grip, gold pommel
    s_dir = (scab_pts[0] - scab_pts[1]).normalized()
    guard_pos = scab_pts[0] + s_dir * 0.012
    add_part(parts, box_fn(0.120, 0.020, 0.022), P["gold"], loc=guard_pos, rot=(0.45, 0.0, 0.14))
    grip_end = guard_pos + s_dir * 0.145
    detail.loft_path(parts, "HeroSwordGrip", [guard_pos, grip_end], [(0.013, 0.011), (0.012, 0.010)], P["leather"], segs=10)
    add_part(parts, sphere_fn(0.019, 10, 8), P["gold"], loc=grip_end + s_dir * 0.012, smooth=True)

    # 7. Original Smooth Anime Head, Expressive Blue Eyes & Tousled Brown Hair
    detail.anime_head(parts, P, head_center_z=1.622, eye_mat_key="eye_blue",
                      eye_light_key="eye_blue_light", brow_mat_key="hair_brown", smile=1.0)
    detail.anime_hair(parts, P, long_hair=False)

    return finalize_model("Hero", parts, target_height=1.80)


def build_mage(P):
    parts = []

    # 1. Dainty Shoes & Ankles peeking beneath the flowing robe
    for side in (-1.0, 1.0):
        sx = side * 0.072
        tag = "L" if side < 0 else "R"
        shoe_pts = [
            Vector((sx, 0.035, 0.032)),
            Vector((sx, -0.025, 0.032)),
            Vector((sx, -0.105, 0.022)),
        ]
        detail.loft_path(parts, f"MageShoe_{tag}", shoe_pts,
                         [(0.030, 0.030), (0.034, 0.028), (0.022, 0.016)], P["leather_dark"], segs=12)

    # 2. Flowing Pleated Teal Robe Skirt (waist=1.12m, hip=1.01m [56%], knee=0.56m [31%], cream-gold hem)
    skirt_rings = [
        ((0.0, 0.008, 0.040), 0.305, 0.255, 0.0, 0.0, 0.055, 10),   # cream hem bottom
        ((0.0, 0.008, 0.135), 0.285, 0.238, 0.0, 0.0, 0.050, 10),   # gold trim band
        ((0.0, 0.008, 0.165), 0.278, 0.232, 0.0, 0.0, 0.048, 10),   # teal robe start
        ((0.0, 0.008, 0.360), 0.238, 0.195, 0.0, 0.0, 0.040, 10),
        ((0.0, 0.006, 0.558), 0.200, 0.162, 0.0, 0.0, 0.032, 10),   # knee line (31%)
        ((0.0, 0.005, 0.780), 0.168, 0.132, 0.0, 0.0, 0.022, 10),
        ((0.0, 0.004, 1.008), 0.138, 0.105, 0.0, 0.0, 0.012, 10),   # graceful hip (56%)
        ((0.0, 0.002, 1.120), 0.094, 0.074),                        # slim cinched waist
    ]
    detail.loft_tube(
        parts, "MageRobeSkirt", skirt_rings, P["teal"], segs=36,
        materials=[P["tunic_cream"], P["gold"], P["teal"]],
        mat_fn=lambda r: 0 if r == 0 else (1 if r == 1 else 2),
    )

    # 3. Graceful Fitted Light-Teal Bodice & Golden Waist Sash
    bodice_rings = [
        ((0.0, 0.002, 1.110), 0.094, 0.074),
        ((0.0, -0.002, 1.210), 0.114, 0.086),
        ((0.0, -0.008, 1.295), 0.128, 0.098),   # graceful feminine anime chest contour
        ((0.0, -0.002, 1.380), 0.122, 0.078),   # slim shoulder line
        ((0.0, 0.004, 1.420), 0.062, 0.056),    # neckline
    ]
    detail.loft_tube(parts, "MageBodice", bodice_rings, P["teal_light"], segs=26)

    # Golden waist sash + hanging embroidered sash tails in front
    sash_rings = [
        ((0.0, 0.002, 1.090), 0.105, 0.082),
        ((0.0, 0.002, 1.148), 0.101, 0.079),
    ]
    detail.loft_tube(parts, "MageWaistSash", sash_rings, P["gold"], segs=26)
    add_part(parts, sphere_fn(0.020, 12, 8), P["amber"], loc=(0.0, -0.084, 1.118), scale=(1.1, 0.55, 1.1), smooth=True)
    for side in (-1.0, 1.0):
        tail_pts = [
            Vector((side * 0.024, -0.085, 1.100)),
            Vector((side * 0.044, -0.118, 0.940)),
            Vector((side * 0.065, -0.152, 0.760)),
        ]
        detail.loft_path(parts, f"MageSashTail_{'L' if side < 0 else 'R'}", tail_pts,
                         [(0.018, 0.005), (0.022, 0.005), (0.012, 0.004)], P["gold"], segs=8)

    # Slender Anime Neck (centered at 1.44m = 80%, top tucked cleanly behind jawline)
    neck_rings = [
        ((0.0, 0.008, 1.395), 0.048, 0.044),
        ((0.0, 0.012, 1.440), 0.030, 0.032),
        ((0.0, 0.016, 1.495), 0.029, 0.031),
        ((0.0, 0.018, 1.535), 0.028, 0.030),
    ]
    detail.loft_tube(parts, "MageNeck", neck_rings, P["skin"], segs=18)

    # 4. Sculpted Teal Shoulder Capelet & Solid Cream-Gold Embroidered Back Mantle
    cape_grid = []
    n_rows, n_cols = 8, 28
    for r in range(n_rows):
        tr = r / (n_rows - 1)
        row = []
        for c in range(n_cols):
            ang = ((c / (n_cols - 1)) - 0.5) * 5.20
            rad_x = 0.072 + 0.132 * (tr ** 0.82)
            rad_y = 0.064 + 0.086 * (tr ** 0.85)
            fold = 0.006 * tr * math.cos(ang * 10.0)
            x = math.sin(ang) * (rad_x + fold)
            y = math.cos(ang) * (rad_y + fold) + 0.008
            z = 1.438 - 0.165 * tr - 0.015 * (1.0 - math.cos(ang)) * tr
            row.append(Vector((x, y, z)))
        cape_grid.append(row)
    detail.solid_drape(
        parts, "MageCapelet", cape_grid, 0.010,
        [P["teal"], P["gold"]],
        mat_fn=lambda r, c, nr, nc: 1 if r == nr - 2 else 0,
    )
    # Gold neckline brooch
    add_part(parts, sphere_fn(0.016, 12, 8), P["gold"], loc=(0.0, -0.074, 1.375), scale=(1.1, 0.55, 1.2), smooth=True)

    # Solid cream & gold back mantle (gracefully behind shoulders, clear of long auburn hair)
    mantle_grid = []
    m_rows, m_cols = 12, 22
    for r in range(m_rows):
        tr = r / (m_rows - 1)
        row = []
        for c in range(m_cols):
            u = (c / (m_cols - 1)) * 2.0 - 1.0
            ang = u * 1.28
            fold = (0.007 + 0.018 * tr) * math.cos(u * math.pi * 5.0)
            rad_x = 0.145 + 0.115 * tr
            rad_y = 0.095 + 0.095 * tr
            x = math.sin(ang) * (rad_x + fold)
            y = math.cos(ang) * (rad_y + fold) + 0.015 + 0.055 * (tr ** 1.2)
            z = 1.375 - 0.68 * tr + 0.030 * (tr * tr) * abs(u)
            row.append(Vector((x, y, z)))
        mantle_grid.append(row)
    detail.solid_drape(
        parts, "MageBackMantle", mantle_grid, 0.009,
        [P["tunic_cream"], P["gold"]],
        mat_fn=lambda r, c, nr, nc: 1 if (r == nr - 2 or c == 0 or c == nc - 2) else 0,
    )

    # 5. Shaped Flared Mage Sleeves & Sculpted Hands (shoulder span +-0.117m = 13%)
    # Left arm: relaxed graceful pose
    l_arm = [
        Vector((-0.117, 0.002, 1.380)),
        Vector((-0.155, 0.004, 1.335)),
        Vector((-0.185, 0.008, 1.170)),
        Vector((-0.205, -0.025, 1.010)),
        Vector((-0.212, -0.050, 0.945)),
    ]
    detail.loft_path(
        parts, "MageSleeve_L", l_arm[:4],
        [(0.044, 0.044), (0.040, 0.040), (0.044, 0.044), (0.058, 0.056)],
        P["teal"], segs=18,
    )
    # Gold cuff trim on left sleeve
    detail.loft_path(parts, "MageCuff_L", [l_arm[3] + Vector((0.004, 0.008, 0.020)), l_arm[3]],
                     [(0.060, 0.058), (0.062, 0.060)], P["gold"], segs=18)
    # Slender wrist emerging from flared sleeve + sculpted left hand
    detail.loft_path(parts, "MageWrist_L", [l_arm[3], l_arm[4]], [(0.024, 0.022), (0.021, 0.019)], P["skin"], segs=12)
    detail.sculpted_hand(parts, "MageHand_L", l_arm[4], (l_arm[4] - l_arm[3]).normalized(), Vector((1.0, -0.2, 0.0)), P["skin"], grip=False)

    # Right arm: gracefully raised forward to grip the amber wooden staff
    staff_x, staff_y = 0.255, -0.155
    r_arm = [
        Vector((0.117, 0.002, 1.380)),
        Vector((0.158, -0.005, 1.330)),
        Vector((0.205, -0.032, 1.175)),
        Vector((0.232, -0.095, 1.095)),
        Vector((staff_x - 0.014, staff_y + 0.035, 1.075)),
    ]
    detail.loft_path(
        parts, "MageSleeve_R", r_arm[:4],
        [(0.044, 0.044), (0.040, 0.040), (0.044, 0.044), (0.058, 0.056)],
        P["teal"], segs=18,
    )
    detail.loft_path(parts, "MageCuff_R", [r_arm[3] + Vector((-0.006, 0.016, 0.016)), r_arm[3]],
                     [(0.060, 0.058), (0.062, 0.060)], P["gold"], segs=18)
    detail.loft_path(parts, "MageWrist_R", [r_arm[3], r_arm[4]], [(0.024, 0.022), (0.021, 0.019)], P["skin"], segs=12)
    detail.sculpted_hand(parts, "MageHand_R", r_arm[4], Vector((0.15, -0.95, -0.15)), Vector((-1.0, 0.0, 0.0)), P["skin"], grip=True)

    # 6. Wooden Mage Staff with Golden Ring & Glowing Amber Orb (top at z=1.795m to match 1.80m crown!)
    staff_pts = [
        Vector((staff_x, staff_y, 0.010)),
        Vector((staff_x, staff_y, 0.850)),
        Vector((staff_x, staff_y, 1.600)),
    ]
    detail.loft_path(parts, "MageStaffShaft", staff_pts, [(0.018, 0.018), (0.021, 0.021), (0.024, 0.024)], P["wood"], segs=14)
    # Sculpted wooden cradle prongs around amber orb
    for side in (-1.0, 1.0):
        prong = [
            Vector((staff_x, staff_y, 1.585)),
            Vector((staff_x + side * 0.058, staff_y, 1.675)),
            Vector((staff_x + side * 0.062, staff_y, 1.755)),
            Vector((staff_x + side * 0.032, staff_y, 1.792)),
        ]
        detail.loft_path(parts, f"MageStaffProng_{'L' if side < 0 else 'R'}", prong,
                         [0.018, 0.014, 0.011, 0.006], P["wood"], segs=10)
    # Gold ring halo & glowing amber mana orb
    add_part(parts, cyl_fn(0.072, 0.072, 0.018, 20), P["gold"], loc=(staff_x, staff_y, 1.725), rot=(1.5708, 0.0, 0.0), smooth=True)
    add_part(parts, sphere_fn(0.052, 18, 12), P["amber"], loc=(staff_x, staff_y, 1.725), smooth=True)

    # 7. Original Smooth Anime Head, Expressive Emerald Eyes, Long Auburn Hair & Golden Circlet
    detail.anime_head(parts, P, head_center_z=1.622, eye_mat_key="eye_emerald",
                      eye_light_key="eye_emerald_light", brow_mat_key="auburn", smile=1.15)
    detail.anime_hair(parts, P, long_hair=True)

    # Sculpted golden circlet resting cleanly over the crown/forehead band (clear of bangs & eyes)
    circ_pts = []
    for i in range(33):
        a = i * math.tau / 32
        cx = math.sin(a) * 0.110
        cy = math.cos(a) * 0.120 + 0.008
        cz = 1.702 - 0.016 * max(0.0, -math.cos(a))
        circ_pts.append(Vector((cx, cy, cz)))
    detail.loft_path(parts, "MageCirclet", circ_pts, [(0.006, 0.006)] * len(circ_pts), P["gold"], segs=8, cap_start=False, cap_end=False)
    # Delicate gold tiara accent at center forehead
    add_part(parts, sphere_fn(0.014, 12, 8), P["gold"], loc=(0.0, -0.114, 1.690), scale=(0.85, 0.45, 1.45), smooth=True)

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


def _parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only = None
    fbx_dir = FBX_DIR
    i = 0
    while i < len(argv):
        if argv[i] == "--only" and i + 1 < len(argv):
            only = {s.strip() for s in argv[i + 1].split(",") if s.strip()}
            i += 2
        elif argv[i] == "--fbx-dir" and i + 1 < len(argv):
            fbx_dir = os.path.abspath(argv[i + 1])
            i += 2
        else:
            i += 1
    return only, fbx_dir


def main():
    only_export, fbx_dir = _parse_args()
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    os.makedirs(fbx_dir, exist_ok=True)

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

    # Export each selected model individually at origin (0,0,0) before spacing for .blend preview
    for obj in models:
        if only_export is not None and obj.name not in only_export:
            continue
        out_path = os.path.join(fbx_dir, f"{obj.name}.fbx")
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

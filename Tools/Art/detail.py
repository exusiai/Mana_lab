"""Silhouette and surface detail for close travel-camera views."""
from math import cos, sin, tau, sqrt
from random import Random

import bpy
from mathutils import Vector


def mesh_part(parts, name, verts, faces, materials, indices, smooth=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    for material in materials:
        mesh.materials.append(material)
    for poly, index in zip(mesh.polygons, indices, strict=True):
        poly.material_index = index
        poly.use_smooth = smooth
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    parts.append(obj)


def canopy(parts, palette, clusters):
    rng = Random(142)
    verts, faces, colors = [], [], []
    for x, y, z, sx, sy, sz, _ in clusters:
        for _ in range(290):
            angle = rng.random() * tau
            h = rng.uniform(-1, 1)
            r = sqrt(1-h*h)
            normal = Vector((r*cos(angle), r*sin(angle), h))
            center = Vector((x, y, z)) + Vector((normal.x*sx, normal.y*sy, h*sz))*rng.uniform(.91, 1.06)
            tangent = Vector((-sin(angle), cos(angle), 0))
            up = normal.cross(tangent)
            turn = rng.random()*tau
            axis = tangent*cos(turn) + up*sin(turn)
            side = normal.cross(axis)
            size = rng.uniform(.07, .17)
            i = len(verts)
            verts.extend([center + axis*size, center + side*size*.53,
                          center - axis*size, center - side*size*.53,
                          center + normal*size*.38])
            tone = min(3, max(0, int(1.75 + h + rng.uniform(-1, 1))))
            for j in range(4):
                faces.append((i+j, i+(j+1)%4, i+4))
                colors.append(tone)
    mesh_part(parts, "OakLeafSprays", verts, faces,
              [palette[k] for k in ("leaf_deep", "leaf_green", "leaf_sun", "lime")], colors)


def mantle(parts, p, mage):
    verts, faces, indices = [], [], []
    columns = 64
    for row, t in enumerate((0, .05, .18, .42, .6, .8, .93, .95, .985, 1)):
        for col in range(columns+1):
            a = (col/columns - .5)*3.75
            fold = (.012+.018*t)*cos(a*12)
            radius = .193 + .12*t + fold
            x = sin(a)*radius + .055*t*t
            y = cos(a)*radius + .115*t*t
            z = 1.39 - t*(.68 if mage else .98) + t*t*(.04*cos(a*4)+.065*abs(a))
            verts.append((x, y, z))
            if row and col:
                i = len(verts)-1
                face = (i-columns-2, i-columns-1, i, i-1)
                faces.extend([face, face[::-1]])
                tone = 1 if row in (1, 7, 9) or col in (1, columns) else 0
                indices.extend([tone, tone])
    mesh_part(parts, "EmbroideredMantle", verts, faces,
              [p["tunic_cream" if mage else "cloak_blue"], p["gold"]], indices, True)


def locks(parts, p, mage):
    rng = Random(771)
    verts, faces, colors = [], [], []
    for strand in range(32):
        a = strand*tau/32
        fringe = cos(a) < -.5
        length = rng.uniform(.085,.115) if fringe else rng.uniform(.35,.57) if mage else rng.uniform(.17,.25)
        for row in range(10):
            t = row/9
            angle = a + .27*t
            radius = .046 + .116*sin(1.72*t) + (.09*t*t if mage and not fringe else 0)
            if not fringe:
                radius += .042*sin(t*3.14)
            z = (1.73 if mage else 1.75) - length*t
            for col in range(8):
                b = col*tau/8
                width = .035*(1-t**3) + .0004
                offset = radius + .5*width*sin(b)
                verts.append((offset*sin(angle) + width*cos(b)*cos(angle),
                              offset*cos(angle) - width*cos(b)*sin(angle), z))
            if row:
                for col in range(8):
                    i = len(verts)-8+col
                    j = len(verts)-8+(col+1)%8
                    faces.append((i-8, i, j, j-8))
                    colors.append(1 if strand%5==0 else 0)
    mesh_part(parts, "WindSweptLocks", verts, faces,
              [p["auburn" if mage else "hair_brown"], p["copper" if mage else "chestnut"]], colors, True)


def voussoirs(parts, p):
    verts, faces, indices = [], [], []
    for k in range(19):
        i = len(verts)
        for a in ((k+.012)*tau/38, (k+.988)*tau/38):
            for y in (-.44, .44):
                for r in (1.77, 2.63):
                    verts.append((r*cos(a), y*(1.15 if k==9 else 1), 3.78+r*sin(a)))
        for face in ((0,1,5,4),(2,6,7,3),(0,2,3,1),(4,5,7,6),(0,4,6,2),(1,3,7,5)):
            faces.append(tuple(i+j for j in face))
            indices.append(int(k%3==0))
    mesh_part(parts, "CrownStones", verts, faces, [p["limestone"], p["limestone_dark"]], indices)
    verts, faces, indices = [], [], []
    rng = Random(75)
    for side in (-1, 1):
        for vine in range(12):
            a = rng.uniform(.03,1.25)
            for row in range(rng.randrange(5,24)):
                x = side*(2.55*cos(a)+.09*sin(row*.6)+.09*(-1)**row)
                z = 3.78+2.55*sin(a)-row*.093
                y = .49+rng.random()*.04
                i = len(verts)
                verts.extend([(x-.095,y,z), (x,y-.04,z-.16), (x+.095,y,z), (x,y,z+.05)])
                faces.append((i+3,i+2,i+1,i))
                indices.append(rng.randrange(3))
    mesh_part(parts, "HangingIvy", verts, faces, [p["ivy"],p["leaf_green"],p["leaf_sun"]], indices)


# --- ORIGINAL ANIME CHARACTER SCULPT HELPERS ---

import bmesh
from mathutils import Matrix


def _bmesh_obj(parts, name, bm, materials, smooth=True):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for mat in materials:
        mesh.materials.append(mat)
    if smooth:
        for p in mesh.polygons:
            p.use_smooth = True
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    parts.append(obj)
    return obj


def loft_tube(parts, name, rings, mat, segs=20, cap_start=True, cap_end=True, smooth=True, mat_fn=None, materials=None):
    """Build a closed smooth lofted tube from a list of (center_vec, rx, ry, rot_x, rot_y) or (center_vec, profile_pts).
    Each entry in rings is (Vector(x,y,z), rx, ry) or (Vector(x,y,z), rx, ry, tilt_x, tilt_y, fold_amp, fold_freq).
    """
    bm = bmesh.new()
    ring_verts = []
    for spec in rings:
        center = Vector(spec[0])
        rx, ry = spec[1], spec[2]
        tx = spec[3] if len(spec) > 3 else 0.0
        ty = spec[4] if len(spec) > 4 else 0.0
        famp = spec[5] if len(spec) > 5 else 0.0
        ffreq = spec[6] if len(spec) > 6 else 0.0
        rot = Matrix.Rotation(tx, 3, 'X') @ Matrix.Rotation(ty, 3, 'Y')
        rv = []
        for s in range(segs):
            a = s * tau / segs
            fold = 1.0 + famp * cos(a * ffreq) if famp else 1.0
            local = Vector((cos(a) * rx * fold, sin(a) * ry * fold, 0.0))
            rv.append(bm.verts.new(center + rot @ local))
        ring_verts.append(rv)

    bm.verts.ensure_lookup_table()
    for r in range(len(ring_verts) - 1):
        r0, r1 = ring_verts[r], ring_verts[r + 1]
        m_idx = mat_fn(r) if mat_fn else 0
        for s in range(segs):
            s1 = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[s1], r1[s1], r1[s]))
            f.material_index = m_idx

    if cap_start and len(ring_verts) >= 1:
        c0 = sum((v.co for v in ring_verts[0]), Vector()) / segs
        vc = bm.verts.new(c0)
        m_idx = mat_fn(0) if mat_fn else 0
        for s in range(segs):
            s1 = (s + 1) % segs
            f = bm.faces.new((ring_verts[0][s1], ring_verts[0][s], vc))
            f.material_index = m_idx
    if cap_end and len(ring_verts) >= 1:
        c1 = sum((v.co for v in ring_verts[-1]), Vector()) / segs
        vc = bm.verts.new(c1)
        m_idx = mat_fn(len(ring_verts) - 2) if mat_fn else 0
        for s in range(segs):
            s1 = (s + 1) % segs
            f = bm.faces.new((ring_verts[-1][s], ring_verts[-1][s1], vc))
            f.material_index = m_idx

    mats = materials if materials is not None else [mat]
    return _bmesh_obj(parts, name, bm, mats, smooth=smooth)


def loft_path(parts, name, points, radii, mat, segs=16, cap_start=True, cap_end=True, smooth=True):
    """Loft a smooth circular/elliptical tube along a 3D polyline.
    radii entries can be float r or tuple (rx, ry).
    """
    bm = bmesh.new()
    pts = [Vector(p) for p in points]
    n = len(pts)
    ring_verts = []
    prev_up = Vector((0, -1, 0))
    for i, p in enumerate(pts):
        if i == 0:
            tang = (pts[1] - pts[0]).normalized()
        elif i == n - 1:
            tang = (pts[-1] - pts[-2]).normalized()
        else:
            tang = (pts[i + 1] - pts[i - 1]).normalized()
        # Stable frame
        side = prev_up.cross(tang)
        if side.length < 1e-5:
            side = Vector((1, 0, 0)).cross(tang)
        side.normalize()
        up = tang.cross(side).normalized()
        prev_up = up

        rad = radii[i]
        rx, ry = rad if isinstance(rad, (tuple, list)) else (rad, rad)
        rv = []
        for s in range(segs):
            a = s * tau / segs
            vpos = p + side * (cos(a) * rx) + up * (sin(a) * ry)
            rv.append(bm.verts.new(vpos))
        ring_verts.append(rv)

    for r in range(n - 1):
        r0, r1 = ring_verts[r], ring_verts[r + 1]
        for s in range(segs):
            s1 = (s + 1) % segs
            bm.faces.new((r0[s], r0[s1], r1[s1], r1[s]))

    if cap_start:
        vc = bm.verts.new(pts[0])
        for s in range(segs):
            s1 = (s + 1) % segs
            bm.faces.new((ring_verts[0][s1], ring_verts[0][s], vc))
    if cap_end:
        vc = bm.verts.new(pts[-1])
        for s in range(segs):
            s1 = (s + 1) % segs
            bm.faces.new((ring_verts[-1][s], ring_verts[-1][s1], vc))

    return _bmesh_obj(parts, name, bm, [mat], smooth=smooth)


def solid_drape(parts, name, grid, thickness, materials, mat_fn=None, smooth=True):
    """Build a solid, closed draped sheet (e.g., cloak/mantle) with real thickness and outward normals.
    grid is a 2D list [rows][cols] of Vector positions.
    """
    rows = len(grid)
    cols = len(grid[0])
    # Compute smooth vertex normals
    normals = [[Vector() for _ in range(cols)] for _ in range(rows)]
    for r in range(rows):
        for c in range(cols):
            p = grid[r][c]
            du = (grid[r][min(cols - 1, c + 1)] - grid[r][max(0, c - 1)])
            dv = (grid[min(rows - 1, r + 1)][c] - grid[max(0, r - 1)][c])
            nrm = du.cross(dv)
            if nrm.length < 1e-6:
                nrm = Vector((0, 1, 0))
            else:
                nrm.normalize()
            normals[r][c] = nrm

    bm = bmesh.new()
    outer = [[bm.verts.new(grid[r][c] + normals[r][c] * (thickness * 0.5)) for c in range(cols)] for r in range(rows)]
    inner = [[bm.verts.new(grid[r][c] - normals[r][c] * (thickness * 0.5)) for c in range(cols)] for r in range(rows)]

    for r in range(rows - 1):
        for c in range(cols - 1):
            mi = mat_fn(r, c, rows, cols) if mat_fn else 0
            f1 = bm.faces.new((outer[r][c], outer[r][c + 1], outer[r + 1][c + 1], outer[r + 1][c]))
            f1.material_index = mi
            f2 = bm.faces.new((inner[r][c], inner[r + 1][c], inner[r + 1][c + 1], inner[r][c + 1]))
            f2.material_index = mi

    # Stitch all 4 border edges for a watertight solid mesh
    for c in range(cols - 1):
        mi_top = mat_fn(0, c, rows, cols) if mat_fn else 0
        f = bm.faces.new((outer[0][c], inner[0][c], inner[0][c + 1], outer[0][c + 1]))
        f.material_index = mi_top
        mi_bot = mat_fn(rows - 2, c, rows, cols) if mat_fn else 0
        f = bm.faces.new((outer[-1][c], outer[-1][c + 1], inner[-1][c + 1], inner[-1][c]))
        f.material_index = mi_bot
    for r in range(rows - 1):
        mi_l = mat_fn(r, 0, rows, cols) if mat_fn else 0
        f = bm.faces.new((outer[r][0], outer[r + 1][0], inner[r + 1][0], inner[r][0]))
        f.material_index = mi_l
        mi_r = mat_fn(r, cols - 2, rows, cols) if mat_fn else 0
        f = bm.faces.new((outer[r][-1], inner[r][-1], inner[r + 1][-1], outer[r + 1][-1]))
        f.material_index = mi_r

    return _bmesh_obj(parts, name, bm, materials, smooth=smooth)


def _head_surface_point(u, v, head_center_z=1.622):
    """Parametric smooth anime head surface.
    u in [0, tau): u=0 is +X, u=pi/2 is +Y (back), u=pi is -X, u=3*pi/2 (-pi/2) is -Y (front).
    v in [-1, 1]: -1 is chin bottom, 0 is mid-face (eye line ~1.598), +1 is crown top.
    """
    # Map v in [-1, 1] to polar angle phi in [-pi/2, pi/2]
    phi = v * (tau * 0.25)
    cp = cos(phi)
    sp = sin(phi)
    cx = cos(u)
    sy = sin(u)  # sy < 0 is front (-Y), sy > 0 is back (+Y)
    front = max(0.0, -sy)
    back = max(0.0, sy)

    # Vertical span: chin at 1.488, crown at 1.756 (height 0.268m -> ~6.7 heads)
    z = head_center_z + sp * 0.134

    # Base cranial radii
    rx = 0.094 * cp
    ry = 0.104 * cp

    # Taper lower half into soft anime jawline & tapered chin
    if v < 0.05:
        t = (0.05 - v) / 1.05  # 0 at eye line -> 1 at chin tip
        # Soft U/V anime jaw taper
        jaw_scale_x = 1.0 - 0.56 * (t ** 1.45)
        jaw_scale_y = 1.0 - 0.42 * (t ** 1.55)
        rx *= jaw_scale_x
        ry *= jaw_scale_y
        # Slight soft cheek fullness around v = -0.25
        cheek = max(0.0, 1.0 - ((v + 0.22) / 0.35) ** 2) * (front ** 1.2)
        rx += 0.004 * cheek
        # Shift chin slightly forward (-Y) and keep nape tucked in (+Y)
        y_shift = -0.010 * (t ** 1.3) * (1.0 - 0.35 * t)
    else:
        # Rounded full cranium at back/top
        y_shift = 0.008 * sin((v - 0.05) * 2.5) * back

    x = cx * rx
    y = sy * ry + y_shift

    # Gently flatten front face plane & subtle eye sockets so eyes nestle cleanly
    if sy < 0.0:
        # Soft face plane refinement
        y += 0.007 * (front ** 2.5) * cp
        # Subtle eye socket recess around x = +-0.039, z = 1.598
        for ex in (-0.039, 0.039):
            dx = (x - ex) / 0.028
            dz = (z - 1.598) / 0.022
            d2 = dx * dx + dz * dz
            if d2 < 4.0:
                y += 0.0045 * (2.71828 ** (-d2 * 1.4)) * front

        # Subtle integrated anime nose: dainty tip at z=1.560, delicate bridge up to z=1.592
        dnx = x / 0.0105
        dnz = (z - 1.560) / 0.014
        nose_tip = 2.71828 ** (-(dnx * dnx + dnz * dnz))
        dbx = x / 0.0085
        dbz = (z - 1.578) / 0.020
        nose_bridge = 2.71828 ** (-(dbx * dbx + dbz * dbz))
        y -= (0.0125 * nose_tip + 0.0055 * nose_bridge) * (front ** 3)

        # Subtle mouth/chin contour (gentle philtrum & soft chin dimple)
        dmx = x / 0.020
        dmz = (z - 1.525) / 0.009
        mouth_lip = 2.71828 ** (-(dmx * dmx + dmz * dmz))
        y -= 0.0028 * mouth_lip * (front ** 3)
        dcx = x / 0.016
        dcz = (z - 1.500) / 0.012
        chin_pad = 2.71828 ** (-(dcx * dcx + dcz * dcz))
        y -= 0.0035 * chin_pad * (front ** 2)

    return Vector((x, y, z))


def _smooth_curve(pts, samples=14):
    """Evaluate a smooth Catmull-Rom spline through 3D control points."""
    p = [Vector(v) for v in pts]
    if len(p) < 2:
        return p
    if len(p) == 2:
        return [p[0].lerp(p[1], i / (samples - 1)) for i in range(samples)]
    # Pad endpoints
    ext = [p[0] + (p[0] - p[1])] + p + [p[-1] + (p[-1] - p[-2])]
    n_seg = len(p) - 1
    out = []
    for i in range(samples):
        u = (i / (samples - 1)) * n_seg
        seg = min(int(u), n_seg - 1)
        t = u - seg
        p0, p1, p2, p3 = ext[seg], ext[seg + 1], ext[seg + 2], ext[seg + 3]
        t2 = t * t
        t3 = t2 * t
        pt = 0.5 * (
            (2.0 * p1)
            + (-p0 + p2) * t
            + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
            + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
        )
        out.append(pt)
    return out


def _interp_list(vals, samples):
    """Linearly interpolate a list of floats or tuples to `samples` entries."""
    n = len(vals)
    if n == 1:
        return [vals[0]] * samples
    out = []
    for i in range(samples):
        u = (i / (samples - 1)) * (n - 1)
        idx = min(int(u), n - 2)
        t = u - idx
        a, b = vals[idx], vals[idx + 1]
        if isinstance(a, (tuple, list)):
            out.append(tuple(a[k] * (1.0 - t) + b[k] * t for k in range(len(a))))
        else:
            out.append(a * (1.0 - t) + b * t)
    return out


def _head_front_y(x, z, head_center_z=1.622):
    """Evaluate the exact front (-Y) surface Y coordinate of the anime head at (x, z)."""
    dz = max(-0.99, min(0.99, (z - head_center_z) / 0.134))
    phi = math.asin(dz) if 'math' in globals() else __import__('math').asin(dz)
    v = phi / (tau * 0.25)
    # Approximate u from x on the front half (sy < 0, u in [pi, 2*pi])
    p_center = _head_surface_point(1.5 * tau * 0.5, v, head_center_z)  # u = 3*pi/2
    p_side = _head_surface_point(0.0, v, head_center_z)
    rx = max(0.008, abs(p_side.x))
    cx = max(-0.96, min(0.96, x / rx))
    u = tau - __import__('math').acos(cx)  # front half: sy = -sqrt(1 - cx^2)
    return _head_surface_point(u, v, head_center_z).y


def anime_head(parts, P, head_center_z=1.622, eye_mat_key="eye_blue", eye_light_key="eye_blue_light",
               brow_mat_key="hair_brown", smile=1.0):
    """Build an original smooth anime head with soft tapered chin, subtle nose, sculpted mouth,
    ears, and large expressive anime irises with curved upper/lower lashes and brows.
    Eye line = 1.598m (88.8% of 1.80m), eye spacing = +-0.039m (4.33% of 1.80m).
    """
    # 1. Sculpted Head Mesh (48 lon x 32 lat)
    bm = bmesh.new()
    n_u = 48
    n_v = 32
    rings = []
    v_bot = bm.verts.new(_head_surface_point(0.0, -0.995, head_center_z))
    for iv in range(1, n_v):
        v = -1.0 + 2.0 * (iv / n_v)
        ring = []
        for iu in range(n_u):
            u = iu * tau / n_u
            ring.append(bm.verts.new(_head_surface_point(u, v, head_center_z)))
        rings.append(ring)
    v_top = bm.verts.new(_head_surface_point(0.0, 0.995, head_center_z))

    for iu in range(n_u):
        iu1 = (iu + 1) % n_u
        bm.faces.new((v_bot, rings[0][iu1], rings[0][iu]))
    for r in range(len(rings) - 1):
        for iu in range(n_u):
            iu1 = (iu + 1) % n_u
            bm.faces.new((rings[r][iu], rings[r][iu1], rings[r + 1][iu1], rings[r + 1][iu]))
    for iu in range(n_u):
        iu1 = (iu + 1) % n_u
        bm.faces.new((rings[-1][iu], rings[-1][iu1], v_top))

    _bmesh_obj(parts, "AnimeHead", bm, [P["skin"]], smooth=True)

    # 2. Delicate Sculpted Anime Ears
    for side in (-1.0, 1.0):
        ear_pts = _smooth_curve([
            Vector((side * 0.088, 0.008, 1.565)),
            Vector((side * 0.098, 0.015, 1.582)),
            Vector((side * 0.096, 0.018, 1.602)),
            Vector((side * 0.086, 0.010, 1.610)),
        ], samples=8)
        loft_path(parts, f"Ear_{'L' if side < 0 else 'R'}", ear_pts,
                  _interp_list([(0.004, 0.007), (0.006, 0.011), (0.005, 0.009), (0.003, 0.005)], 8),
                  P["skin"], segs=10)

    # 3. Subtle Sculpted Mouth / Gentle Smile hugging exact head surface
    lip_mat = P.get("lip", P["skin"])
    mouth_pts = []
    mouth_rads = []
    for i in range(11):
        t = (i / 10.0) * 2.0 - 1.0  # -1..1
        mx = t * 0.0155
        mz = 1.525 + 0.0026 * smile * (t * t)
        my = _head_front_y(mx, mz, head_center_z) - 0.0008
        mouth_pts.append(Vector((mx, my, mz)))
        rad = 0.0020 * (1.0 - 0.65 * t * t) + 0.0005
        mouth_rads.append((rad * 0.65, rad * 1.10))
    loft_path(parts, "AnimeMouth", mouth_pts, mouth_rads, lip_mat, segs=8)

    # 4. Large Expressive Anime Eyes + Irises + Catchlights + Lashes + Brows (conforming tightly to head surface!)
    eye_z = 1.598
    eye_x_abs = 0.039

    def _eye_layer(name, sx, cx_off, cz_off, rx, rz, y_push, mat, segs=24, top_clip=1.0):
        """Curved thin sculpted oval disc conforming tightly to _head_front_y(x, z)."""
        bm_e = bmesh.new()
        thick = 0.0011
        front_ring = []
        back_ring = []
        for s in range(segs):
            a = s * tau / segs
            lx = cos(a) * rx
            lz = sin(a) * rz
            if lz > rz * top_clip:
                lz = rz * top_clip
            px = sx + cx_off + lx
            pz = eye_z + cz_off + lz
            py = _head_front_y(px, pz, head_center_z) - y_push
            front_ring.append(bm_e.verts.new(Vector((px, py - thick * 0.5, pz))))
            back_ring.append(bm_e.verts.new(Vector((px, py + thick * 0.5, pz))))
        cx_w = sx + cx_off
        cz_w = eye_z + cz_off
        cy_w = _head_front_y(cx_w, cz_w, head_center_z) - y_push
        vc_f = bm_e.verts.new(Vector((cx_w, cy_w - thick * 0.5, cz_w)))
        vc_b = bm_e.verts.new(Vector((cx_w, cy_w + thick * 0.5, cz_w)))
        for s in range(segs):
            s1 = (s + 1) % segs
            bm_e.faces.new((vc_f, front_ring[s], front_ring[s1]))
            bm_e.faces.new((vc_b, back_ring[s1], back_ring[s]))
            bm_e.faces.new((front_ring[s], back_ring[s], back_ring[s1], front_ring[s1]))
        _bmesh_obj(parts, name, bm_e, [mat], smooth=True)

    eye_mat = P[eye_mat_key]
    eye_light = P.get(eye_light_key, eye_mat)

    for side in (-1.0, 1.0):
        sx = side * eye_x_abs
        tag = "L" if side < 0 else "R"
        # Soft almond sclera (slightly wider than tall, warm anime proportion)
        _eye_layer(f"EyeWhite_{tag}", sx, 0.0, -0.001, 0.0235, 0.0165, 0.0008, P["eye_white"], segs=26)
        # Outer dark limbal ring (top gently tucked under upper lash for warm expressive look!)
        _eye_layer(f"EyeRim_{tag}", sx, -side * 0.0006, -0.0008, 0.0158, 0.0168, 0.0018, P["eye_dark"], segs=26, top_clip=0.86)
        # Rich colored iris
        _eye_layer(f"EyeIris_{tag}", sx, -side * 0.0006, -0.0010, 0.0142, 0.0152, 0.0025, eye_mat, segs=26, top_clip=0.86)
        # Luminous lower iris crescent
        _eye_layer(f"EyeGlow_{tag}", sx, -side * 0.0006, -0.0062, 0.0102, 0.0068, 0.0031, eye_light, segs=20)
        # Deep expressive pupil
        _eye_layer(f"EyePupil_{tag}", sx, -side * 0.0006, -0.0008, 0.0066, 0.0076, 0.0037, P["eye_dark"], segs=18)
        # Primary upper catchlight + secondary sparkle
        _eye_layer(f"EyeHi1_{tag}", sx, -0.0056, 0.0046, 0.0044, 0.0044, 0.0044, P["eye_white"], segs=14)
        _eye_layer(f"EyeHi2_{tag}", sx, 0.0054, -0.0068, 0.0020, 0.0020, 0.0044, P["eye_white"], segs=12)

        # Curved Upper Eyelash hugging the upper iris rim with sleek outer anime wing
        lash_pts = []
        lash_rads = []
        for i in range(15):
            t = i / 14.0  # 0 = inner corner, 1 = outer wing
            lx = (-0.022 + 0.048 * t) * side
            lz = 0.0148 * sin(min(1.0, t * 1.04) * 3.14159 * 0.94) + (0.0028 * max(0.0, (t - 0.80) / 0.20))
            if t < 0.14:
                lz *= (0.35 + 0.65 * (t / 0.14))
            px = sx + lx
            pz = eye_z + lz
            py = _head_front_y(px, pz, head_center_z) - 0.0044
            lash_pts.append(Vector((px, py, pz)))
            thick = 0.0029 * (0.40 + 0.85 * sin(t * 3.14159)) + 0.0006
            lash_rads.append((thick * 0.72, thick * 1.15))
        loft_path(parts, f"UpperLash_{tag}", lash_pts, lash_rads, P["eye_dark"], segs=8)

        # Delicate Lower Lash accent along outer lower rim
        llash_pts = []
        llash_rads = []
        for i in range(9):
            t = i / 8.0
            lx = (-0.012 + 0.032 * t) * side
            lz = -0.0168 * sin((0.18 + 0.68 * t) * 3.14159)
            px = sx + lx
            pz = eye_z + lz
            py = _head_front_y(px, pz, head_center_z) - 0.0026
            llash_pts.append(Vector((px, py, pz)))
            llash_rads.append(0.0009 * (0.45 + 0.65 * sin(t * 3.14159)))
        loft_path(parts, f"LowerLash_{tag}", llash_pts, llash_rads, P["eye_dark"], segs=6)

        # Expressive Tapered Anime Eyebrow hugging forehead curvature
        brow_pts = []
        brow_rads = []
        for i in range(11):
            t = i / 10.0
            lx = (-0.019 + 0.043 * t) * side
            lz = 0.0275 + 0.0055 * sin(t * 3.14159 * 0.88) - 0.0018 * t
            px = sx + lx
            pz = eye_z + lz
            py = _head_front_y(px, pz, head_center_z) - 0.0022
            brow_pts.append(Vector((px, py, pz)))
            bt = 0.0020 * (1.0 - 0.62 * (t ** 1.4)) + 0.0006
            brow_rads.append((bt * 0.65, bt * 1.05))
        loft_path(parts, f"Eyebrow_{tag}", brow_pts, brow_rads, P[brow_mat_key], segs=8)


def _hair_strand(parts, name, ctrl_pts, ctrl_widths, mat, samples=14):
    """Silky smooth tapered closed 3D anime hair lock interpolated along Catmull-Rom curve."""
    pts = _smooth_curve(ctrl_pts, samples=samples)
    widths = _interp_list(ctrl_widths, samples)
    radii = [(w, w * 0.48) for w in widths]
    loft_path(parts, name, pts, radii, mat, segs=10, cap_start=True, cap_end=True, smooth=True)


def anime_hair(parts, P, long_hair=False):
    """Sculpted smooth anime hair with bangs strictly clear of eyes/brows and silky layered locks."""
    main_mat = P["auburn" if long_hair else "hair_brown"]
    hi_mat = P["copper" if long_hair else "chestnut"]

    # 1. Smooth Full Cranial Hair Cap (rounded crown dome, clear of forehead/eyes)
    bm = bmesh.new()
    n_u = 42
    n_v = 22
    rings = []
    for iv in range(n_v):
        frac = iv / (n_v - 1)
        ring = []
        for iu in range(n_u):
            u = iu * tau / n_u
            sy = sin(u)
            front = max(0.0, -sy)
            v_min = -0.42 + 0.78 * (front ** 1.2)
            v = v_min + (0.975 - v_min) * frac
            pt = _head_surface_point(u, v)
            dir_v = (pt - Vector((0, 0.006, 1.615)))
            if dir_v.length > 1e-5:
                dir_v.normalize()
            vol = 0.016 + 0.015 * (1.0 - front * 0.45) * sin(frac * 3.14159 * 0.85 + 0.25)
            ring.append(bm.verts.new(pt + dir_v * vol))
        rings.append(ring)
    vc_top = bm.verts.new(Vector((0.0, 0.010, 1.792)))
    for r in range(n_v - 1):
        for iu in range(n_u):
            iu1 = (iu + 1) % n_u
            bm.faces.new((rings[r][iu], rings[r][iu1], rings[r + 1][iu1], rings[r + 1][iu]))
    for iu in range(n_u):
        iu1 = (iu + 1) % n_u
        bm.faces.new((rings[-1][iu], rings[-1][iu1], vc_top))
    vc_bot = bm.verts.new(Vector((0.0, 0.025, 1.625)))
    for iu in range(n_u):
        iu1 = (iu + 1) % n_u
        bm.faces.new((rings[0][iu1], rings[0][iu], vc_bot))
    _bmesh_obj(parts, "HairCap", bm, [main_mat], smooth=True)

    # 2. Smooth Parted / Swept Forehead Bangs — strictly CLEAR of eyes & brows
    bang_specs = [
        # (start_x, mid_x, tip_x, tip_z, width, highlight)
        (-0.016, -0.044, -0.072, 1.636, 0.024, False),
        (0.016, 0.044, 0.072, 1.638, 0.024, True),
        (-0.036, -0.068, -0.092, 1.606, 0.023, False),
        (0.036, 0.068, 0.092, 1.608, 0.023, False),
        (-0.004, -0.018, -0.032, 1.648, 0.017, True),
        (0.006, 0.020, 0.034, 1.650, 0.016, False),
    ]
    for idx, (sx, mx, tx, tz, w, is_hi) in enumerate(bang_specs):
        pts = [
            Vector((sx * 0.45, -0.005, 1.784)),
            Vector((sx, -0.068, 1.752)),
            Vector((mx, -0.114, 1.696)),
            Vector((tx, -0.106 + abs(tx) * 0.28, tz)),
        ]
        _hair_strand(parts, f"Bang_{idx}", pts, [w * 0.65, w * 1.05, w * 0.85, 0.0022],
                     hi_mat if is_hi else main_mat, samples=14)

    # 3. Silky Framing Side Locks (curving gracefully past temples & cheeks)
    for side in (-1.0, 1.0):
        tag = "L" if side < 0 else "R"
        end_z = 1.36 if long_hair else 1.46
        pts1 = [
            Vector((side * 0.048, -0.006, 1.772)),
            Vector((side * 0.102, -0.038, 1.682)),
            Vector((side * 0.114, -0.044, 1.565)),
            Vector((side * 0.096, -0.034, end_z)),
        ]
        _hair_strand(parts, f"SideLockA_{tag}", pts1, [0.020, 0.026, 0.019, 0.0025], main_mat, samples=14)

        pts2 = [
            Vector((side * 0.068, 0.020, 1.756)),
            Vector((side * 0.116, 0.012, 1.648)),
            Vector((side * 0.122, -0.004, 1.525)),
            Vector((side * 0.104, -0.014, end_z - 0.05 if long_hair else 1.44)),
        ]
        _hair_strand(parts, f"SideLockB_{tag}", pts2, [0.022, 0.027, 0.020, 0.0025], hi_mat, samples=14)

    # 4. Silky Layered Back Hair Strands (natural tapered V/U silhouette, no jagged comb teeth!)
    n_back = 15 if long_hair else 13
    for i in range(n_back):
        frac = (i / (n_back - 1)) * 2.0 - 1.0  # -1..1
        ang = frac * 1.28
        sx = sin(ang)
        cy = cos(ang)
        is_hi = (i % 3 == 1)
        if long_hair:
            # Graceful long V/U silhouette cascading smoothly down the back
            length = 0.62 - 0.12 * (frac * frac) + 0.02 * cos(i * 2.3)
            pts = [
                Vector((sx * 0.055, cy * 0.060, 1.772)),
                Vector((sx * 0.114, cy * 0.118, 1.655)),
                Vector((sx * 0.130, cy * 0.146, 1.475)),
                Vector((sx * 0.142, cy * 0.178, 1.290)),
                Vector((sx * 0.128, cy * 0.194, 1.772 - length)),
            ]
            widths = [0.025, 0.034, 0.032, 0.024, 0.0035]
        else:
            # Soft layered traveler's nape hair (stops cleanly above backpack/collar)
            length = 0.31 - 0.05 * (frac * frac) + 0.015 * cos(i * 2.1)
            pts = [
                Vector((sx * 0.055, cy * 0.060, 1.772)),
                Vector((sx * 0.114, cy * 0.118, 1.665)),
                Vector((sx * 0.112, cy * 0.120, 1.555)),
                Vector((sx * 0.094, cy * 0.104, 1.772 - length)),
            ]
            widths = [0.025, 0.032, 0.025, 0.0035]
        _hair_strand(parts, f"BackLock_{i}", pts, widths, hi_mat if is_hi else main_mat, samples=16)


def sculpted_hand(parts, name, wrist_pos, dir_vec, palm_in_vec, mat, grip=False):
    """Build a graceful anime hand (contoured palm + thumb + 4 curved tapered fingers)."""
    w = Vector(wrist_pos)
    fwd = Vector(dir_vec).normalized()
    pin = Vector(palm_in_vec).normalized()
    side = fwd.cross(pin).normalized()
    pin = side.cross(fwd).normalized()

    # Contoured palm loft
    palm_pts = [
        w,
        w + fwd * 0.028,
        w + fwd * 0.062,
    ]
    loft_path(parts, f"{name}_Palm", palm_pts,
              [(0.020, 0.014), (0.026, 0.013), (0.024, 0.011)], mat, segs=12)

    # 4 tapered fingers
    curl = 0.85 if grip else 0.28
    for idx, (s_off, flen) in enumerate(((-0.017, 0.056), (-0.006, 0.064), (0.006, 0.060), (0.017, 0.048))):
        base = w + fwd * 0.058 + side * s_off
        p1 = base + fwd * (flen * 0.48) + pin * (flen * 0.18 * curl)
        p2 = p1 + fwd * (flen * 0.36 * (1.0 - 0.35 * curl)) + pin * (flen * 0.42 * curl)
        p3 = p2 + fwd * (flen * 0.18 * (1.0 - 0.5 * curl)) + pin * (flen * 0.34 * curl)
        loft_path(parts, f"{name}_F{idx}", [base, p1, p2, p3],
                  [0.0058, 0.0052, 0.0044, 0.0030], mat, segs=8)

    # Thumb
    t_base = w + fwd * 0.024 - side * 0.022 + pin * 0.006
    t_mid = t_base + fwd * 0.024 - side * 0.012 + pin * (0.016 if grip else 0.008)
    t_tip = t_mid + fwd * 0.020 + pin * (0.018 if grip else 0.006)
    loft_path(parts, f"{name}_Thumb", [t_base, t_mid, t_tip],
              [0.0072, 0.0060, 0.0040], mat, segs=8)


def sculpted_boot(parts, name, x_center, mat_boot, mat_trim=None):
    """Build a shaped anime traveler boot (sole, rounded toe box facing -Y, ankle, calf cuff)."""
    # Boot leg shaft from ankle to just below knee (0.11 -> 0.44)
    rings = [
        ((x_center, 0.000, 0.085), 0.036, 0.044),
        ((x_center, 0.002, 0.140), 0.035, 0.041),
        ((x_center, 0.005, 0.240), 0.043, 0.049),
        ((x_center, 0.006, 0.350), 0.050, 0.055),
        ((x_center, 0.004, 0.435), 0.052, 0.056),
    ]
    loft_tube(parts, f"{name}_Shaft", rings, mat_boot, segs=18)
    # Folded boot cuff at top
    cuff_rings = [
        ((x_center, 0.004, 0.395), 0.056, 0.060),
        ((x_center, 0.004, 0.445), 0.059, 0.063),
    ]
    loft_tube(parts, f"{name}_Cuff", cuff_rings, mat_trim or mat_boot, segs=18)
    # Foot / vamp / rounded toe box facing -Y with flat grounded sole
    foot_rings = [
        ((x_center, -0.028, 0.000), 0.044, 0.088),
        ((x_center, -0.028, 0.018), 0.046, 0.090),
        ((x_center, -0.024, 0.042), 0.044, 0.082),
        ((x_center, -0.012, 0.068), 0.040, 0.062),
        ((x_center, 0.000, 0.092), 0.036, 0.044),
    ]
    loft_tube(parts, f"{name}_Foot", foot_rings, mat_boot, segs=18)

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

"""Coque de L’Alpin vue depuis le siège, en unités du cockpit (16,70 pour 2,37 m)."""
import bmesh


def build(part):
    # X transversal, Y vertical, Z vers l'arrière du véhicule. Les volumes
    # fermés laissent vides toutes les baies, sans face de verre occultante.
    def ring(x0, x1, y, z0, z1):
        return [(x0,y,z0), (x1,y,z0), (x1,y,z1), (x0,y,z1)]

    def solid(color, *rings):
        last = None
        for points in rings:
            ids = [part.vertex((835+100*x, 470-100*y), 100*z, color) for x,y,z in points]
            if last:
                for i in range(len(ids)):
                    part.faces.append([last[i-1], last[i], ids[i], ids[i-1]])
            else:
                part.faces.append(ids[::-1])
            last = ids
        part.faces.append(last)

    def beam(color, x0, x1, y0, y1, z0, z1, taper=0, rake=0):
        solid(color, ring(x0,x1,y0,z0,z1), ring(x0+taper,x1+taper,y1,z0+rake,z1+rake))

    cream, red, seal, gold = "ffe4b2", "bf2334", "302438", "faa538"
    # Pavillon galbé, débord de pluie et traverse supérieure du pare-brise.
    solid(cream, *[ring(-w,w,y,front,rear) for w,y,front,rear in [
        (8.01,4.73,-2.61,33.43), (8.04,5.40,-2.62,33.42),
        (7.59,6.17,-2.48,33.19), (6.70,6.91,-2.10,32.78),
        (5.21,7.23,-1.62,32.32)]])
    beam(cream, -7.98,7.98,4.25,4.88,-2.45,-1.70)
    beam(seal, -7.91,7.91,4.16,4.33,-2.47,-2.08)
    beam(red, -8.13,8.13,4.81,4.96,-2.80,33.54)
    # Tablier sous la baie, ceinture de caisse, panneau arrière et plancher.
    beam(red, -8.34,8.34,-9.5,-1.98,-3.56,-2.93)
    beam(gold, -8.34,8.34,-2.0,-1.68,-3.58,-2.91)
    beam(cream, -8.34,8.34,-1.68,-1.38,-3.45,-2.89)
    beam(seal, -8.19,8.19,-1.41,-1.26,-3.30,-2.87)
    beam(red, -8.34,8.34,-9.5,-1.54,33.02,33.53)
    beam(cream, -8,8,4.08,4.85,32.91,33.46)
    beam("48313d", -8.31,8.31,-9.55,-9.11,-3.33,33.40)
    for side in (-1, 1):
        def rail(color, lo, hi, y0, y1, z0, z1, **kw):
            beam(color, side*lo,side*hi,y0,y1,z0,z1, **kw)

        rail(red, 7.87,8.35,-9.5,-1.97,-3.35,33.46)
        rail(gold, 7.83,8.37,-2.01,-1.68,-3.34,33.46)
        rail(cream, 7.86,8.34,-1.70,-1.22,-3.27,33.49)
        rail(seal, 7.83,8.34,-1.25,-1.06,-3.08,33.18)
        rail(cream, 7.61,8.01,4.05,4.85,-2.35,33.46)
        rail(seal, 7.62,8.02,3.91,4.08,-2.34,33.18)

        # Montants A inclinés, petit déflecteur de porte, puis quatre baies
        # de 0,93 m par côté. Les cadres arrière ferment les deux angles.
        rail(cream, 7.72,8.34,-1.45,4.36,-3.43,-2.28,taper=-side*.34,rake=.97)
        rail(seal, 7.59,7.75,-1.31,4.31,-3.38,-2.95,taper=-side*.34,rake=.96)
        rail(seal, 7.87,8.26,-1.17,4.09,.34,.64,taper=-side*.31,rake=.26)
        for z in [7.28, 15.04, 22.80, 30.56]:
            end = 33.48 if z > 30 else z + 1.18
            rail(cream, 7.86,8.32,-1.26,4.19,z,end,taper=-side*.31)
            rail(seal, 7.85,8.30,-1.09,3.94,z-.11,z+.06,taper=-side*.31)
        rail(cream, 6.87,7.99,-1.58,4.22,32.96,33.46)
        # Bras coudés et boîtiers des deux rétroviseurs extérieurs.
        rail(seal, 7.73,8.05,3.35,3.72,-2.85,-2.29)
        rail(gold, 7.89,9.23,3.47,3.60,-2.85,-2.69)
        rail(gold, 9.07,9.23,2.52,3.48,-2.85,-2.69)
        rail(red, 8.67,9.69,.15,2.56,-3.08,-2.49)
        rail(seal, 8.73,9.63,.24,2.48,-2.51,-2.45)

    obj = part.finish()
    mesh = bmesh.new()
    mesh.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(mesh, faces=list(mesh.faces))
    mesh.to_mesh(obj.data)
    mesh.free()
    return obj

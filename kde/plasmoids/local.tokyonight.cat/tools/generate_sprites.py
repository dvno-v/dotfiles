#!/usr/bin/env python3
"""Draws Night Cat's sprites from a small skeletal rig.

Writes run.png (a horizontal sheet of one gallop stride) and sit.png (the pose
shown while paused) into the directory given as the first argument.

The stride follows a real feline gallop, with t running 0..1:
  0.00  hind feet strike far under the belly, spine bunched and arched
  0.25  hind feet push off, spine stretching
  0.40  extended flight: forelegs reaching, hind legs trailing, spine long
  0.50  forefeet strike, rump high
  0.75  forefeet push off, spine bunching again
  0.90  gathered flight: all four legs tucked under the body

Requires Pillow. Cell size and frame count must match Cat.qml.
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

W, H = 46, 28   # cell size in logical px
SCALE = 4       # master sprite px per logical px
SS = 4          # supersampling on top of SCALE
FRAMES = 12
K = SCALE * SS

GROUND = 27.0
PAW_R = 1.2

BODY = (212, 190, 152, 255)    # #d4be98
FAR = (138, 122, 104, 255)     # far-side limbs, recede on a dark panel
STRIPE = (160, 136, 102, 255)  # tabby markings
EYE = (40, 40, 40, 255)        # #282828
NOSE = (234, 105, 98, 255)     # #ea6962
EAR_IN = (186, 140, 124, 255)


# --- maths -----------------------------------------------------------------

def lerp(a, b, u):
    return a + (b - a) * u


def smooth(u):
    u = max(0.0, min(1.0, u))
    return u * u * (3 - 2 * u)


def key(keys, t):
    """Periodic Catmull-Rom interpolation through [(t, value), ...]."""
    t %= 1.0
    n = len(keys)
    i = n - 1
    for j in range(n):
        if keys[j][0] <= t:
            i = j
    at = lambda k: (keys[k % n][0] + (k // n), keys[k % n][1])
    t0, v0 = at(i - 1)
    t1, v1 = at(i)
    t2, v2 = at(i + 1)
    t3, v3 = at(i + 2)
    m1 = (v2 - v0) / (t2 - t0)
    m2 = (v3 - v1) / (t3 - t1)
    h = t2 - t1
    u = (t - t1) / h
    u2, u3 = u * u, u * u * u
    return ((2 * u3 - 3 * u2 + 1) * v1 + (u3 - 2 * u2 + u) * h * m1
            + (-2 * u3 + 3 * u2) * v2 + (u3 - u2) * h * m2)


def rot(dx, dy, a):
    """Rotate a y-down offset; positive a lifts the +x side."""
    c, s = math.cos(a), math.sin(a)
    return (dx * c + dy * s, -dx * s + dy * c)


def add(p, d):
    return (p[0] + d[0], p[1] + d[1])


def ik(origin, target, l1, l2, bend):
    """Two-bone IK. Returns (joint, reached_target); bend picks the joint side."""
    dx, dy = target[0] - origin[0], target[1] - origin[1]
    d = math.hypot(dx, dy) or 1e-6
    reach = l1 + l2 - 0.01
    if d > reach:
        target = (origin[0] + dx / d * reach, origin[1] + dy / d * reach)
        dx, dy, d = target[0] - origin[0], target[1] - origin[1], reach
    cos_a = max(-1.0, min(1.0, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)))
    a = math.atan2(dy, dx) + bend * math.acos(cos_a)
    return (origin[0] + l1 * math.cos(a), origin[1] + l1 * math.sin(a)), target


def chaikin(points, radii, rounds=2):
    """Round off a polyline's corners so joints read as soft, not as hinges."""
    for _ in range(rounds):
        p2, r2 = [points[0]], [radii[0]]
        for a, b, ra, rb in zip(points, points[1:], radii, radii[1:]):
            p2 += [(lerp(a[0], b[0], .25), lerp(a[1], b[1], .25)),
                   (lerp(a[0], b[0], .75), lerp(a[1], b[1], .75))]
            r2 += [lerp(ra, rb, .25), lerp(ra, rb, .75)]
        points, radii = p2 + [points[-1]], r2 + [radii[-1]]
    return points, radii


# --- drawing ---------------------------------------------------------------

class Painter:
    def __init__(self):
        self.img = Image.new("RGBA", (W * K, H * K), (0, 0, 0, 0))

    def layer(self, color):
        return Layer(self, color)

    def result(self):
        return self.img.reduce(SS)


class Layer:
    """Shapes unioned into one flat-coloured mask, pasted on exit."""

    def __init__(self, painter, color):
        self.painter, self.color = painter, color

    def __enter__(self):
        self.mask = Image.new("L", self.painter.img.size, 0)
        self.d = ImageDraw.Draw(self.mask)
        return self

    def __exit__(self, *exc):
        self.painter.img.paste(self.color, (0, 0), self.mask)

    def dot(self, p, r):
        x, y = p[0] * K, p[1] * K
        r *= K
        self.d.ellipse((x - r, y - r, x + r, y + r), fill=255)

    def poly(self, points):
        self.d.polygon([(x * K, y * K) for x, y in points], fill=255)

    def limb(self, points, radii, soften=2):
        """A tapered tube: circles swept along a softened polyline."""
        points, radii = chaikin(points, radii, soften)
        for a, b, ra, rb in zip(points, points[1:], radii, radii[1:]):
            steps = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) / 0.1))
            for i in range(steps + 1):
                u = i / steps
                self.dot((lerp(a[0], b[0], u), lerp(a[1], b[1], u)), lerp(ra, rb, u))


def paw(layer, p, angle=0.0):
    layer.dot(p, PAW_R)
    layer.dot(add(p, rot(0.8, 0.1, angle)), 1.05)


def head(painter, c, a, scale=1.0, ear_sweep=0.0):
    """Side-on cat head; a is its pitch, ear_sweep tips the ears backward."""
    T = lambda dx, dy: add(c, rot(dx * scale, dy * scale, a))
    with painter.layer(FAR) as l:
        l.poly([T(0.4, -2.2), T(3.6, -1.7), T(2.7 - ear_sweep, -5.5)])
        l.dot(T(2.7 - ear_sweep, -5.3), 0.28 * scale)
    with painter.layer(BODY) as l:
        l.dot(c, 3.3 * scale)
        l.dot(T(0.9, 0.8), 2.75 * scale)    # cheek
        l.dot(T(2.9, 1.05), 1.55 * scale)   # muzzle
        l.poly([T(-3.1, -1.2), T(1.3, -2.6), T(-1.5 - ear_sweep, -5.8)])
        l.dot(T(-1.5 - ear_sweep, -5.6), 0.3 * scale)
    with painter.layer(EAR_IN) as l:
        l.poly([T(-2.0, -2.2), T(0.2, -2.8), T(-1.4 - ear_sweep, -4.7)])
    with painter.layer(EYE) as l:
        l.dot(T(1.75, -0.35), 0.62 * scale)
    with painter.layer(NOSE) as l:
        l.dot(T(4.25, 0.55), 0.5 * scale)


# --- gallop rig ------------------------------------------------------------

HEAD_SCALE = 1.22
HIP_R, CHEST_R = 4.6, 4.2
CX, CY = 24.0, 15.3

EXTENSION = [(0.00, 0.04), (0.14, 0.42), (0.27, 0.82), (0.40, 1.00),
             (0.55, 0.68), (0.72, 0.28), (0.88, 0.02)]
PITCH = [(0.00, 8.0), (0.20, 7.0), (0.40, -1.0), (0.55, -8.0),
         (0.72, -6.0), (0.90, 3.5)]
BOB = [(0.00, 0.9), (0.18, 0.5), (0.36, -1.0), (0.52, 0.6),
       (0.68, 0.4), (0.86, -1.1)]

# Foot strike times. The far foot lands a beat apart from the near one, which
# is what makes a gallop read as a gallop rather than a rabbit's bound.
NEAR_HIND, FAR_HIND = 0.00, 0.11
FAR_FORE, NEAR_FORE = 0.44, 0.55

HIND_STANCE = 0.26
FORE_STANCE = 0.27
HIND_REACH = (23.5, 9.0)    # foot x at touchdown / lift-off
FORE_REACH = (41.5, 26.5)


def hind_foot(phase, ground):
    if phase < HIND_STANCE:
        return (lerp(HIND_REACH[0], HIND_REACH[1], phase / HIND_STANCE),
                ground - PAW_R)
    s = (phase - HIND_STANCE) / (1 - HIND_STANCE)
    x = lerp(HIND_REACH[1], HIND_REACH[0], smooth(s ** 1.45))
    lift = 5.6 * math.sin(math.pi * s ** 0.72)
    return (x, ground - PAW_R - lift)


def fore_foot(phase, ground):
    if phase < FORE_STANCE:
        return (lerp(FORE_REACH[0], FORE_REACH[1], phase / FORE_STANCE),
                ground - PAW_R)
    s = (phase - FORE_STANCE) / (1 - FORE_STANCE)
    x = lerp(FORE_REACH[1], FORE_REACH[0], smooth(s ** 0.72))
    lift = 6.4 * math.sin(math.pi * s ** 0.62) ** 1.3
    return (x, ground - PAW_R - lift)


# Hock position relative to the hind paw, by leg phase: planted behind the paw
# at touchdown, ahead of it at push-off, paw trailing through the swing.
HOCK_DX = [(0.00, -2.1), (0.27, 1.5), (0.52, 2.5), (0.82, 0.4)]
# Wrist relative to the forepaw: paw folds back early in the swing, then opens.
WRIST_DX = [(0.00, -0.3), (0.25, 0.6), (0.48, 1.5), (0.80, -1.0)]


def hind_leg(hip, phase, ground):
    p = hind_foot(phase, ground)
    meta = 3.0
    dx = key(HOCK_DX, phase)
    hock = (p[0] + dx, p[1] - math.sqrt(max(0.1, meta * meta - dx * dx)))
    knee, hock2 = ik(hip, hock, 5.0, 4.8, bend=-1)   # knee points forward
    p = (p[0] + hock2[0] - hock[0], p[1] + hock2[1] - hock[1])
    return [hip, knee, hock2, p], p, math.atan2(hock2[0] - p[0], hock2[1] - p[1] + 4)


def fore_leg(shoulder, phase, ground):
    p = fore_foot(phase, ground)
    wrist_len = 1.9
    dx = key(WRIST_DX, phase)
    wrist = (p[0] + dx, p[1] - math.sqrt(max(0.1, wrist_len * wrist_len - dx * dx)))
    elbow, wrist2 = ik(shoulder, wrist, 4.6, 4.6, bend=1)  # elbow points back
    p = (p[0] + wrist2[0] - wrist[0], p[1] + wrist2[1] - wrist[1])
    return [shoulder, elbow, wrist2, p], p


HIND_RADII = [3.1, 1.8, 1.2, 1.05]
FORE_RADII = [2.2, 1.55, 1.15, 1.05]


def draw_leg(layer, joints, radii, foot, angle=0.0):
    layer.limb(joints, radii)
    paw(layer, foot, angle)


def bezier(a, c, b, u):
    return (lerp(lerp(a[0], c[0], u), lerp(c[0], b[0], u), u),
            lerp(lerp(a[1], c[1], u), lerp(c[1], b[1], u), u))


def tail_points(base, t, pitch):
    """A chain whose wave travels toward the tip, so the tip lags the body."""
    n = 10
    points, a = [base], None
    for i in range(1, n + 1):
        f = i / n
        a = (math.radians(lerp(182, 128, f) + pitch * 0.5)
             + math.radians(13 + 15 * f)
             * math.sin(2 * math.pi * (t - 0.30 - 0.62 * f)))
        last = points[-1]
        points.append((last[0] + 1.3 * math.cos(a), last[1] - 1.3 * math.sin(a)))
    radii = [lerp(1.7, 1.1, i / n) for i in range(n + 1)]
    return points, radii


def draw_run(t):
    e = key(EXTENSION, t)
    pitch_deg = key(PITCH, t)
    pitch = math.radians(pitch_deg)
    centre = (CX, CY + key(BOB, t))
    half = lerp(6.3, 8.9, e)
    hips = add(centre, rot(-half, 0, pitch))
    chest = add(centre, rot(half, 0, pitch))
    arch = lerp(3.0, -0.3, e)
    ctrl = add(centre, rot(0, -arch * 2, pitch))

    p = Painter()

    # Far side first, so it sits behind everything.
    far_ground = GROUND - 0.9
    hip = add(hips, rot(0.2, 1.3, pitch))
    shoulder = add(chest, rot(0.9, 1.7, pitch))
    with p.layer(FAR) as l:
        j, foot, _ = hind_leg(hip, (t - FAR_HIND) % 1, far_ground)
        draw_leg(l, j, HIND_RADII, foot)
        j, foot = fore_leg(shoulder, (t - FAR_FORE) % 1, far_ground)
        draw_leg(l, j, FORE_RADII, foot)

    tail_base = add(hips, rot(-2.7, -1.1, pitch))
    tail, tail_r = tail_points(tail_base, t, pitch_deg)
    with p.layer(BODY) as l:
        l.limb(tail, tail_r)

    # Torso: a tube along the flexing spine, narrowing at the waist as it stretches.
    waist = lerp(4.0, 3.45, e)
    with p.layer(BODY) as l:
        spine = [bezier(hips, ctrl, chest, u / 10) for u in range(11)]
        radii = [(lerp(HIP_R, waist, smooth(u / 5)) if u <= 5
                  else lerp(waist, CHEST_R, smooth((u - 5) / 5))) for u in range(11)]
        l.limb(spine, radii, soften=0)
        # Neck
        neck_to = add(chest, rot(4.4, -2.8, pitch * 0.4))
        l.limb([chest, neck_to], [3.6, 2.8], soften=0)

    with p.layer(STRIPE) as l:
        for u in (0.32, 0.56):
            top = bezier(hips, ctrl, chest, u)
            r = lerp(HIP_R, waist, smooth(u * 2)) if u < 0.5 else lerp(waist, CHEST_R, smooth(u * 2 - 1))
            a = add(top, rot(0, -r + 0.45, pitch))
            b = add(top, rot(-0.5, -r + 3.3, pitch))
            l.limb([a, b], [0.72, 0.34], soften=0)

    # Near legs over the body.
    hip = add(hips, rot(-0.4, 1.7, pitch))
    shoulder = add(chest, rot(0.3, 2.0, pitch))
    with p.layer(BODY) as l:
        j, foot, _ = hind_leg(hip, (t - NEAR_HIND) % 1, GROUND)
        draw_leg(l, j, HIND_RADII, foot)
        j, foot = fore_leg(shoulder, (t - NEAR_FORE) % 1, GROUND)
        draw_leg(l, j, FORE_RADII, foot)

    # The head holds nearly level while the body rocks beneath it, as a real
    # cat's does, and the ears lie back as it stretches out.
    head_c = add(chest, rot(6.3, -3.6, pitch * 0.35))
    head(p, head_c, -pitch * 0.45, scale=HEAD_SCALE, ear_sweep=lerp(0.2, 1.1, e))
    return p.result()


def draw_sit():
    """Upright side-on sit with the tail curled round on the ground."""
    p = Painter()
    dx = 6.0    # keeps the head near where it is while running
    far_ground = GROUND - 0.7
    with p.layer(FAR) as l:
        l.limb([(29.0 + dx, 16.5), (30.0 + dx, 21), (30.2 + dx, far_ground - PAW_R)],
               [1.6, 1.3, 1.1])
        paw(l, (30.2 + dx, far_ground - PAW_R))
    with p.layer(BODY) as l:
        # Tail lies along the ground behind, tip curling up.
        l.limb([(17 + dx, 25.0), (12 + dx, 25.25), (7.8 + dx, 25.0), (5.0 + dx, 23.0), (5.2 + dx, 19.8)],
               [1.9, 1.7, 1.5, 1.3, 1.1])
        # Haunch into chest, with the belly filled in down to the paws.
        l.limb([(20.8 + dx, 21.0), (24.2 + dx, 16.8), (27.2 + dx, 13.0)], [5.9, 4.8, 3.9], soften=1)
        l.limb([(21.5 + dx, 23.0), (26.5 + dx, 22.5)], [3.8, 3.0], soften=0)
        # Hind paw on the ground.
        l.limb([(21.5 + dx, 25.5), (27.0 + dx, 25.8)], [1.4, 1.2], soften=0)
        # Near foreleg.
        l.limb([(27.6 + dx, 15.6), (28.2 + dx, 21), (28.4 + dx, GROUND - PAW_R)], [2.5, 1.6, 1.25])
        paw(l, (28.4 + dx, GROUND - PAW_R))
    with p.layer(STRIPE) as l:
        for (x, y) in ((20.6 + dx, 16.2), (18.2 + dx, 19.0)):
            l.limb([(x, y), (x + 2.7, y + 1.5)], [0.68, 0.34], soften=0)
    head(p, (29.4 + dx, 8.2), math.radians(2), scale=HEAD_SCALE)
    return p.result()


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    sheet = Image.new("RGBA", (W * SCALE * FRAMES, H * SCALE), (0, 0, 0, 0))
    for i in range(FRAMES):
        sheet.paste(draw_run(i / FRAMES), (i * W * SCALE, 0))
    sheet.save(out / "run.png", optimize=True)
    draw_sit().save(out / "sit.png", optimize=True)


if __name__ == "__main__":
    main()

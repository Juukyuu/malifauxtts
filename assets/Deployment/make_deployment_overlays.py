"""Draw the four M4E deployment overlays as PNGs, worked out from geometry.

Run:  python make_deployment_overlays.py
Writes Corner.png, Wedge.png, Standard.png, Flank.png next to this script.

Image layout (top-down view of the 36" x 36" board, centre = board centre):
    image right = overlay local +x,  image up = overlay local +z
    1080 px = 36", so 30 px per inch.
Red is the side where z - x > 0 (same rule as MenuManager's tinting),
Blue is the other side.

Every pixel gets:
    zone colour at ZONE_ALPHA   if it is inside a deployment zone
    zone colour at BAND_ALPHA   if it is within BAND_INCHES of a zone
    transparent                 otherwise
Edges are anti-aliased: a pixel half inside a shape is half coloured.
"""
from pathlib import Path

import numpy as np
from PIL import Image

# ---------------- settings ----------------
SIZE_PX = 1080
BOARD = 36.0                      # inches
PX_PER_IN = SIZE_PX / BOARD
HALF = BOARD / 2                  # 18

BAND_INCHES = 6.0
ZONE_ALPHA = 0.80                 # 0 = invisible, 1 = solid
BAND_ALPHA = 0.20                 # lighter than the zone
BAND_COLOUR = (255, 255, 255)     # white for both sides, so it stands apart from the zone

RED = (218, 26, 24)               # #DA1A18, TTS Red player colour
BLUE = (30, 135, 255)             # #1E87FF, TTS Blue player colour

DRAW_CENTRE_LINE = True
LINE_COLOUR = (20, 20, 20)
LINE_ALPHA = 0.6
LINE_WIDTH_IN = 0.1

OUT_DIR = Path(__file__).resolve().parent

# ---------------- pixel grid ----------------
# x, z (inches) at the centre of every pixel.
cols = (np.arange(SIZE_PX) + 0.5) / PX_PER_IN - HALF
rows = HALF - (np.arange(SIZE_PX) + 0.5) / PX_PER_IN
X, Z = np.meshgrid(cols, rows)


# ---------------- signed distance functions ----------------
# Each returns, for every pixel, the distance in inches to the shape's edge:
# negative inside, positive outside. "Within 6 inches" is then just d <= 6.

def sd_box(x0, x1, z0, z1):
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    hx, hz = (x1 - x0) / 2, (z1 - z0) / 2
    qx, qz = np.abs(X - cx) - hx, np.abs(Z - cz) - hz
    outside = np.hypot(np.maximum(qx, 0), np.maximum(qz, 0))
    inside = np.minimum(np.maximum(qx, qz), 0)
    return outside + inside


def sd_circle(cx, cz, r):
    return np.hypot(X - cx, Z - cz) - r


def sd_polygon(points):
    """Exact distance to a polygon (any shape), sign from even-odd crossings."""
    pts = np.asarray(points, dtype=float)
    d2 = np.full(X.shape, np.inf)
    inside = np.zeros(X.shape, dtype=bool)
    for i in range(len(pts)):
        ax, az = pts[i - 1]
        bx, bz = pts[i]
        ex, ez = bx - ax, bz - az
        wx, wz = X - ax, Z - az
        t = np.clip((wx * ex + wz * ez) / (ex * ex + ez * ez), 0, 1)
        d2 = np.minimum(d2, (wx - ex * t) ** 2 + (wz - ez * t) ** 2)
        crosses = ((az > Z) != (bz > Z)) & (X < (bx - ax) * (Z - az) / (bz - az + 1e-12) + ax)
        inside ^= crosses
    return np.where(inside, -1, 1) * np.sqrt(d2)


def union(*ds):
    return np.minimum.reduce(ds)


def coverage(d):
    """How much of each pixel lies inside d <= 0 (0..1), for smooth edges."""
    return np.clip(0.5 - d * PX_PER_IN, 0, 1)


def mirror(points):
    """The opposite player's zone: rotate 180 degrees about the centre."""
    return [(-x, -z) for x, z in points]


# ---------------- the four deployments ----------------
# Shapes measured from the overlay in the dev save (inches, red side).

def corner():
    red = sd_circle(-HALF, HALF, 12)
    blue = sd_circle(HALF, -HALF, 12)
    return red, blue, "diagonal"


def wedge():
    tri = [(-HALF, HALF), (HALF, HALF), (0, HALF - 12)]
    return sd_polygon(tri), sd_polygon(mirror(tri)), "horizontal"


def standard():
    return sd_box(-HALF, HALF, HALF - 8, HALF), sd_box(-HALF, HALF, -HALF, -HALF + 8), "horizontal"


def flank():
    # L shape: the red quarter of the board within 9" of either of its edges.
    red = union(sd_box(-HALF, 0, HALF - 9, HALF), sd_box(-HALF, -HALF + 9, 0, HALF))
    blue = union(sd_box(0, HALF, -HALF, -HALF + 9), sd_box(HALF - 9, HALF, -HALF, 0))
    return red, blue, "diagonal"


# ---------------- drawing ----------------

def draw(name, shapes):
    red_d, blue_d, line = shapes
    rgb = np.zeros((SIZE_PX, SIZE_PX, 3))
    alpha = np.zeros((SIZE_PX, SIZE_PX))

    for d, colour in ((red_d, RED), (blue_d, BLUE)):
        zone = coverage(d)
        band = coverage(d - BAND_INCHES)          # zone grown by 6"
        zone_a = zone * ZONE_ALPHA                # how much zone colour
        band_a = (band - zone) * BAND_ALPHA       # how much band colour
        a = zone_a + band_a
        # Colour = mix of zone and band colours, weighted by how much of each
        # (matters only on the zone's edge, where a pixel is part of both).
        mix = (zone_a[..., None] * np.array(colour) + band_a[..., None] * np.array(BAND_COLOUR))
        mask = a > 0
        rgb[mask] = mix[mask] / a[mask][..., None]
        alpha = np.maximum(alpha, a)

    if DRAW_CENTRE_LINE:
        if line == "diagonal":                    # the line z = x
            dist = np.abs(Z - X) / np.sqrt(2)
        else:                                     # the line z = 0
            dist = np.abs(Z)
        la = coverage(dist - LINE_WIDTH_IN / 2) * LINE_ALPHA
        # paint the line over whatever is underneath ("over" blending)
        out_a = la + alpha * (1 - la)
        safe = np.where(out_a > 0, out_a, 1)
        rgb = (np.array(LINE_COLOUR) * la[..., None] + rgb * (alpha * (1 - la))[..., None]) / safe[..., None]
        alpha = out_a

    img = np.dstack([rgb, alpha * 255]).round().clip(0, 255).astype(np.uint8)
    path = OUT_DIR / f"{name}.png"
    Image.fromarray(img, "RGBA").save(path, optimize=True)
    print(f"wrote {path} ({path.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    for name, fn in (("Corner", corner), ("Wedge", wedge), ("Standard", standard), ("Flank", flank)):
        draw(name, fn())

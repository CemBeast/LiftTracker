"""Trace the two body references into matched morph-target point lists.

For each image: extract the body silhouette, walk its outline, take the half
from the crown down to the crotch, and resample it to a fixed number of points
per anatomical segment. Because both figures get the same segment counts, the
two point lists correspond index-for-index and can be interpolated.
"""
import numpy as np
from PIL import Image
from scipy import ndimage

S = ("/private/tmp/claude-501/-Users-cem-Documents-Personal-Stuff-Personal-Coding-"
     "WorkoutTracker/b8fa698d-21dc-40d8-b199-ec9f45565799/scratchpad")
CANVAS_H = 400.0

# Points per segment: crown->fingertip, fingertip->armpit, armpit->toe, toe->crotch
SEG_N = [20, 11, 20, 7]


def disk(r):
    y, x = np.ogrid[-r:r + 1, -r:r + 1]
    return (x * x + y * y) <= r * r


def body_mask(path, upscale=1):
    im = Image.open(path)
    if upscale > 1:
        im = im.resize((im.width * upscale, im.height * upscale), Image.LANCZOS)

    if im.mode in ("P", "RGBA") and "A" in im.convert("RGBA").getbands():
        a = np.array(im.convert("RGBA"))
        m = a[..., 3] > 128
        if m.mean() > 0.9:                      # no real alpha; fall back to colour
            m = None
    else:
        m = None

    if m is None:
        c = np.array(im.convert("RGB")).astype(int)
        m = ~((c[..., 0] > 235) & (c[..., 1] > 235) & (c[..., 2] > 235))

    # Opening clears the watermark strokes and label text — anything thinner
    # than the element — without pulling the body's own edges in, since an
    # opening restores what it erodes.
    r = max(3, int(round(min(m.shape) * 0.004)))
    m = ndimage.binary_opening(m, disk(r))
    lab, n = ndimage.label(m)
    if n > 1:
        sizes = ndimage.sum(m, lab, range(1, n + 1))
        m = lab == (np.argmax(sizes) + 1)
    return ndimage.binary_fill_holes(m)


def moore_trace(mask):
    H, W = mask.shape
    ys, xs = np.nonzero(mask)
    y0 = ys.min(); x0 = xs[ys == y0].min()
    start = (y0, x0)
    d = [(-1, 0), (-1, 1), (0, 1), (1, 1), (1, 0), (1, -1), (0, -1), (-1, -1)]

    def inb(y, x):
        return 0 <= y < H and 0 <= x < W and mask[y, x]

    contour = [start]
    b, c = (y0, x0 - 1), start
    for _ in range(8_000_000):
        bi = d.index((b[0] - c[0], b[1] - c[1]))
        nxt = None
        for k in range(1, 9):
            i = (bi + k) % 8
            ny, nx = c[0] + d[i][0], c[1] + d[i][1]
            if inb(ny, nx):
                nxt = (i, (ny, nx)); break
        if nxt is None:
            break
        i, c2 = nxt
        b = (c[0] + d[(i - 1) % 8][0], c[1] + d[(i - 1) % 8][1])
        c = c2
        if c == start:
            break
        contour.append(c)
    return np.array(contour, float)[:, ::-1]      # -> (x, y)


def resample(pts, n):
    seg = np.linalg.norm(np.diff(pts, axis=0), axis=1)
    t = np.concatenate([[0], np.cumsum(seg)])
    if t[-1] == 0:
        return np.repeat(pts[:1], n, axis=0)
    want = np.linspace(0, t[-1], n)
    return np.stack([np.interp(want, t, pts[:, 0]),
                     np.interp(want, t, pts[:, 1])], axis=1)


def smooth_closed(c, frac=0.011):
    """Circular moving average over the outline.

    Removes pixel stair-stepping, and more importantly rounds the untrained
    chart's separated fingers into a single mitten — otherwise arc-length
    resampling spends most of the hand's points on finger detail that the
    jacked reference (a closed fist) has no counterpart for.
    """
    w = max(3, int(len(c) * frac) | 1)
    k = np.ones(w) / w
    pad = np.concatenate([c[-w:], c, c[:w]])
    sm = np.stack([np.convolve(pad[:, 0], k, "same"),
                   np.convolve(pad[:, 1], k, "same")], axis=1)
    return sm[w:-w]


def find_gap(mask, y0, y1, want_central, side=0.0, min_frac=0.006):
    """Topmost row in the band carrying a gap between body runs, and its centre.

    `want_central` picks the gap straddling the centreline (the crotch);
    otherwise the gap on the given side of it (an armpit).
    """
    H, W = mask.shape
    ys, xs = np.nonzero(mask)
    cx = xs.mean()
    for y in range(int(H * y0), int(H * y1)):
        row = mask[y]
        edges = np.diff(np.concatenate([[0], row.astype(np.int8), [0]]))
        starts, ends = np.where(edges == 1)[0], np.where(edges == -1)[0]
        for i in range(len(starts) - 1):
            g0, g1 = ends[i], starts[i + 1]
            if g1 - g0 < W * min_frac:
                continue
            central = g0 < cx < g1
            if want_central and central:
                return (g0 + g1) / 2.0, float(y)
            if not want_central and not central:
                if (g0 > cx) == (side > 0):
                    return (g0 + g1) / 2.0, float(y)
    return None


def find_crotch(mask):
    """Highest row at which a gap straddling the body's centreline appears —
    i.e. where the legs separate.

    Read off the mask rather than the outline: the jacked reference has one leg
    clipped at the ankle, so any method that assumes two feet on the ground
    finds a point on the foot instead.
    """
    H, W = mask.shape
    ys, xs = np.nonzero(mask)
    cx = xs.mean()
    for y in range(int(H * 0.40), int(H * 0.88)):
        row = mask[y]
        edges = np.diff(np.concatenate([[0], row.astype(np.int8), [0]]))
        starts, ends = np.where(edges == 1)[0], np.where(edges == -1)[0]
        for i in range(len(starts) - 1):
            gap0, gap1 = ends[i], starts[i + 1]
            if gap0 < cx < gap1 and gap1 - gap0 > W * 0.004:
                return (gap0 + gap1) / 2.0, float(y)
    return cx, H * 0.55


def half_profile(path, upscale=1):
    mask = body_mask(path, upscale)
    c = smooth_closed(moore_trace(mask))

    crown = int(np.argmin(c[:, 1]))
    c = np.roll(c, -crown, axis=0)

    crotch_xy = np.array(find_crotch(mask))
    crotch = int(np.argmin(np.linalg.norm(c - crotch_xy, axis=1)))

    # Both directions from the crown reach the crotch, one down each side. One
    # leg is clipped in the jacked reference, so keep whichever half actually
    # reaches the ground rather than assuming a side.
    forward = c[:crotch + 1]
    backward = np.concatenate([c[:1], c[:crotch:-1]])
    half, sign = max((forward, 1.0), (backward, -1.0),
                     key=lambda t: t[0][:, 1].max())
    reach = half[:, 1].max()

    # The armpit comes off the mask too. Finding it as a dip in the outline's y
    # fails on the untrained chart, whose splayed fingers add so much contour
    # length that the hand swamps the search window.
    # A wide minimum: the untrained chart has a few pixels of separation up
    # near the neck that a small threshold mistakes for the armpit, while the
    # real arm/torso gap does not open until roughly 38% of height.
    ap = find_gap(mask, 0.24, 0.62, want_central=False, side=sign, min_frac=0.018)
    armpit = int(np.argmin(np.linalg.norm(half - np.array(ap), axis=1))) if ap \
        else int(len(half) * 0.45)

    # Normalise: crown at y=0, that foot at y=CANVAS_H, crotch on the centreline.
    top = half[:, 1].min()
    scale = CANVAS_H / (half[:, 1].max() - top)
    half = np.stack([(half[:, 0] - half[-1, 0]) * scale * sign,
                     (half[:, 1] - top) * scale], axis=1)

    n = len(half)
    finger = int(np.argmax(half[:armpit, 1]))
    toe = armpit + int(np.argmax(half[armpit:, 1]))

    cuts = [0, finger, armpit, toe, n - 1]
    out = []
    for i, k in enumerate(SEG_N):
        piece = resample(half[cuts[i]:cuts[i + 1] + 1], k + 1)
        out.append(piece[:-1] if i < len(SEG_N) - 1 else piece)
    return np.concatenate(out), half, dict(finger=finger, armpit=armpit,
                                           toe=toe, n=n, reach=reach)


if __name__ == "__main__":
    for name, path, up in [("jacked", "BodyReferences/Jacked.png", 1),
                           ("untrained", "BodyReferences/Untrained.jpeg", 4)]:
        pts, half, info = half_profile(path, up)
        np.save(f"{S}/{name}.npy", pts)
        np.save(f"{S}/{name}_half.npy", half)
        print(f"{name}: {len(pts)} pts from contour of {info['n']}")
        print("   fingertip y %.0f   armpit (%.0f, %.0f)   crotch y %.0f"
              % (half[info['finger'], 1], half[info['armpit'], 0],
                 half[info['armpit'], 1], half[-1, 1]))
        for label, y in [("shoulder", 104), ("armpit", 150), ("waist", 174),
                         ("hip", 202), ("thigh", 234), ("knee", 294)]:
            band = half[(half[:, 1] > y - 3) & (half[:, 1] < y + 3)]
            if len(band):
                print("     %-9s y=%3d   outer %.1f" % (label, y, band[:, 0].max()))

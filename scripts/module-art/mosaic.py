"""Mosaic engine: turns painted regions into hand-cut tesserae and writes compact SVG."""

import math
import random
import zlib

import numpy as np
import shapely
from shapely.geometry import Polygon, Point, LineString, MultiPoint, box
from shapely.ops import unary_union
from shapely import affinity as A

W, H = 1280, 720


# ---------- drawing vocabulary ----------
def spline(pts, closed=False, n=14):
    """Centripetal-ish Catmull-Rom through pts."""
    P = [np.array(p, float) for p in pts]
    if closed:
        P = [P[-1]] + P + [P[0], P[1]]
    else:
        P = [2 * P[0] - P[1]] + P + [2 * P[-1] - P[-2]]
    out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1 : i + 3]
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(
                0.5
                * (
                    (2 * p1)
                    + (-p0 + p2) * t
                    + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                    + (-p0 + 3 * p1 - 3 * p2 + p3) * t**3
                )
            )
    if not closed:
        out.append(P[-2])
    return np.array(out)


def blob(*pts, n=14):
    return Polygon(spline(pts, True, n)).buffer(0)


def poly(*pts):
    return Polygon(pts).buffer(0)


def limb(*pr, n=14):
    """Tapered stroke. Each point is (x, y, radius)."""
    s = spline(pr, False, n)
    parts = []
    for a, b in zip(s[:-1], s[1:]):
        parts.append(
            unary_union(
                [Point(a[:2]).buffer(max(a[2], 0.5), 12), Point(b[:2]).buffer(max(b[2], 0.5), 12)]
            ).convex_hull
        )
    return unary_union(parts)


def ell(cx, cy, rx, ry=None, rot=0):
    ry = rx if ry is None else ry
    return A.rotate(A.scale(Point(0, 0).buffer(1, 32), rx, ry), rot, origin=(0, 0)).__class__(
        A.translate(
            A.rotate(A.scale(Point(0, 0).buffer(1, 32), rx, ry), rot, origin=(0, 0)), cx, cy
        ).exterior
    )


def mirror(g, x=W / 2):
    return A.scale(g, -1, 1, origin=(x, 0))


def place(g, x=0, y=0, rot=0, s=1):
    return A.translate(A.scale(A.rotate(g, rot, origin=(0, 0)), s, s, origin=(0, 0)), x, y)


def cursor(cx, cy, h=30, rot=0):  # the signature: one lit 1:2 terminal cell
    return A.rotate(box(cx - h / 4, cy - h / 2, cx + h / 4, cy + h / 2), rot)


# ---------- colour ----------
def hex2lab(h):
    c = np.array([int(h[i : i + 2], 16) / 255 for i in (1, 3, 5)])
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    l = np.cbrt(
        np.array(
            [
                [0.4122214708, 0.5363325363, 0.0514459929],
                [0.2119034982, 0.6806995451, 0.1073969566],
                [0.0883024619, 0.2817188376, 0.6299787005],
            ]
        )
        @ c
    )
    return (
        np.array(
            [
                [0.2104542553, 0.793617785, -0.0040720468],
                [1.9779984951, -2.428592205, 0.4505937099],
                [0.0259040371, 0.7827717662, -0.808675766],
            ]
        )
        @ l
    )


def lab2hex(L):
    l = (
        np.array(
            [
                [1, 0.3963377774, 0.2158037573],
                [1, -0.1055613458, -0.0638541728],
                [1, -0.0894841775, -1.291485548],
            ]
        )
        @ L
    ) ** 3
    c = (
        np.array(
            [
                [4.0767416621, -3.3077115913, 0.2309699292],
                [-1.2684380046, 2.6097574011, -0.3413193965],
                [-0.0041960863, -0.7034186147, 1.707614701],
            ]
        )
        @ l
    )
    c = np.clip(c, 0, 1)
    c = np.where(c <= 0.0031308, 12.92 * c, 1.055 * c ** (1 / 2.4) - 0.055)
    return "#%02x%02x%02x" % tuple(int(round(v * 255)) for v in c)


STONE = dict(
    pink="#f2679f",
    nickel="#c2c8d0",
    violet="#6a3dab",
    orchid="#8155c4",
    grape="#532c8c",
    tan="#c9691f",
    apricot="#ff8748",
    flame="#f9702f",
    cobalt="#2b5fc0",
    fern="#2f7a4f",
    pine="#1d5a43",
    ink="#1d1b26",
    night="#132347",
    lapis="#1f479e",
    sky="#8fbdea",
    mist="#cfe0ee",
    bone="#f6ead2",
    sand="#e3c490",
    gold="#f5b52e",
    amber="#db8420",
    orange="#f2602b",
    rust="#b33a1b",
    wine="#74202a",
    rose="#f09a8d",
    plum="#5a2650",
    teal="#127f80",
    aqua="#5cc4b8",
    moss="#3f6b34",
    leaf="#9cba48",
    lime="#cfd96a",
    slate="#51617a",
    steel="#8296ac",
    earth="#6b4226",
)
LAB = {k: hex2lab(v) for k, v in STONE.items()}


# ---------- tile setting ----------
def comps(g):
    if g.is_empty:
        return []
    return [
        p
        for p in (g.geoms if hasattr(g, "geoms") else [g])
        if p.geom_type == "Polygon" and p.area > 1
    ]


def shrink_to_core(c, d):
    lo, hi = 0, d
    for _ in range(9):
        m = (lo + hi) / 2
        if c.buffer(-m).is_empty:
            hi = m
        else:
            lo = m
    return c.buffer(-lo * 0.94)


def finish(p, grout, s, out):
    for t in comps(p.buffer(-grout / 2, join_style=2)):
        if t.area < 0.07 * s * s:
            continue
        r = min(1.5, s * 0.08)
        for u in comps(t.buffer(-r, join_style=2).buffer(r, 2)):
            out.append(u.simplify(0.3))


def slice_band(line, s, stretch, rng, jitter=0.07):
    """Mark where one row of stones is cut."""
    for r in [line.exterior, *line.interiors]:
        n = (
            max(3, round(r.length / (s * stretch)))
            if r.length > 2.2 * s
            else max(1, round(r.length / (s * stretch)))
        )
        off = rng.random()
        for i in range(n):
            SEEDS.append(r.interpolate(((i + off + rng.gauss(0, jitter)) / n) % 1, True).coords[0])


def lay(region, s, rng, grout, stretch=1.12):
    """Rows of squared stones that follow the outline inward (andamento)."""
    out = []
    cur = comps(region)
    while cur:
        nxt = []
        for c in cur:
            inner = c.buffer(-s, join_style=1)
            left = [q for q in comps(inner)]
            keep = [q for q in left if q.area > 0.25 * s * s]
            band = c.difference(unary_union(keep)) if keep else c
            mid = c.buffer(-s * 0.5)
            mid = mid if not mid.is_empty and mid.area > 1 else shrink_to_core(c, s * 0.5)
            SEEDS.clear()
            for q in comps(mid) or [c.representative_point().buffer(0.6)]:
                slice_band(q, s, stretch, rng)
            pts = thin(SEEDS, s * 0.62)
            if len(pts) < 2:
                finish(band, grout, s, out)
            else:
                for v in shapely.voronoi_polygons(
                    MultiPoint(pts), extend_to=c.envelope.buffer(200)
                ).geoms:
                    for p in comps(v.intersection(band)):
                        finish(p, grout, s, out)
            nxt += keep
        cur = nxt
    return out


SEEDS = []


def thin(pts, dmin):
    keep = []
    cell = {}
    for p in pts:
        k = (int(p[0] // dmin), int(p[1] // dmin))
        if all(
            (p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 >= dmin * dmin
            for i in (-1, 0, 1)
            for j in (-1, 0, 1)
            for q in cell.get((k[0] + i, k[1] + j), ())
        ):
            keep.append(p)
            cell.setdefault(k, []).append(p)
    return keep


class Piece:
    """Paint regions back to front, then set the tiles."""

    def __init__(self, name, ground, w=W, h=H):
        self.name, self.ground, self.layers, self.w, self.h = name, ground, [], w, h

    def add(
        self, g, color, s=None, shade=None, vary=0.028, flat=False, back=False, eye=False, icon=True
    ):
        """color: stone name, or f(x, y)->stone. shade: f(x, y)->lightness offset. back: scenery, no halo."""
        self.layers.append(
            dict(
                g=g.buffer(0),
                c=color,
                s=s,
                shade=shade,
                vary=vary,
                flat=flat,
                back=back,
                eye=eye,
                icon=icon and not back,
            )
        )
        return self


def tiles(piece, tries=6, **kw):
    """Set the piece a few times and keep the setting with the smallest bare patch."""
    best = None
    fig = (
        unary_union([L["g"] for L in piece.layers if not L["back"]])
        .intersection(box(0, 0, piece.w, piece.h))
        .buffer(-1)
    )
    for salt in range(tries):
        tl = set_tiles(piece, salt, **kw)
        bare = fig.difference(
            unary_union([t.buffer(kw.get("grout", 3.2) / 2 + 1.1, 2) for t, _ in tl])
        )
        gap = max([c.buffer(-1).area for c in comps(bare)] or [0])
        if best is None or gap < best[0]:
            best = (gap, tl)
        if gap < 6:
            break
    return best[1]


def set_tiles(
    piece, salt=0, s=21, grout=3.2, ground_cells=(21, 42), halo=2, ground=True, clip=None
):
    rng = random.Random(zlib.crc32(piece.name.encode()) + salt)
    canvas = clip or box(0, 0, piece.w, piece.h)
    out = []
    # visible part of every layer
    above = Polygon()
    vis = []
    for L in reversed(piece.layers):
        v = L["g"].intersection(canvas).difference(above)
        vis.append((L, v))
        above = above.union(L["g"])
    for L, v in reversed(vis):
        v = unary_union([c for c in comps(v.buffer(-0.8).buffer(0.8))]) if not v.is_empty else v
        if v.is_empty:
            continue
        ss = L["s"] or s
        for comp in comps(v):
            ts = [comp.buffer(-grout / 2, join_style=2)] if L["flat"] else lay(comp, ss, rng, grout)
            for t in ts:
                if t.is_empty:
                    continue
                x, y = t.centroid.coords[0]
                c = L["c"](x, y) if callable(L["c"]) else L["c"]
                lab = LAB[c].copy()
                lab[0] += rng.gauss(0, L["vary"]) + (L["shade"](x, y) if L["shade"] else 0)
                lab[1:] *= 1 + rng.gauss(0, 0.07)
                out.append((t, lab))
    if ground:
        fig = unary_union([L["g"] for L in piece.layers if not L["back"]])
        allg = unary_union([L["g"] for L in piece.layers])
        G = piece.ground
        rest = canvas.difference(allg)
        for k in range(halo):  # opus vermiculatum: rows that echo the figure
            band = (
                fig.buffer((k + 1) * s)
                .difference(fig.buffer(k * s) if k else fig)
                .intersection(rest)
            )
            SEEDS.clear()
            for c in comps(fig.buffer((k + 0.5) * s)):
                slice_band(c, s, 1.12, rng)
            pts = thin(SEEDS, s * 0.62)
            cells = shapely.voronoi_polygons(MultiPoint(pts), extend_to=canvas.buffer(400)).geoms
            got = []
            shapely.prepare(band)
            for v in cells:
                if v.intersects(band):
                    for q in comps(v.intersection(band)):
                        finish(q, grout, s, got)
            for t in got:
                x, y = t.centroid.coords[0]
                lab = LAB[G["halo"]].copy()
                lab[0] += rng.gauss(0, 0.02) + G["shade"](x, y)
                out.append((t, lab))
        far = rest.difference(fig.buffer(halo * s))
        shapely.prepare(far)  # opus tessellatum: the terminal cell grid
        cw, ch = ground_cells
        nx, ny = round(piece.w / cw), round(piece.h / ch)
        cw, ch = piece.w / nx, piece.h / ny
        for j in range(ny):
            for i in range(nx):
                c = box(i * cw, j * ch, (i + 1) * cw, (j + 1) * ch)
                g = c if far.contains(c) else c.intersection(far)
                for p in comps(g):
                    t = p.buffer(-grout / 2, join_style=2)
                    for u in comps(t):
                        if u.area < 0.1 * s * s:
                            continue
                        u = u.buffer(-1.4, join_style=2).buffer(1.4, 2).simplify(0.3)
                        if u.is_empty:
                            continue
                        x, y = u.centroid.coords[0]
                        r = rng.random()
                        k = G["cell"] if r > G.get("mix", 0.12) else G["fleck"]
                        lab = LAB[k].copy()
                        lab[0] += rng.gauss(0, 0.022) + G["shade"](x, y)
                        out.append((u, lab))
    return out


def svg(piece, tl, grout_color, title):
    """Group tiles by quantised colour to keep the file small."""
    by = {}
    for t, lab in tl:
        q = np.array(
            [
                round(lab[0] / 0.018) * 0.018,
                round(lab[1] / 0.012) * 0.012,
                round(lab[2] / 0.012) * 0.012,
            ]
        )
        d = ""
        for p in comps(t):
            for ring in [p.exterior, *p.interiors]:
                pts = np.round(np.array(ring.coords[:-1]), 1)
                prev = pts[0]
                d += "M%g %g" % tuple(prev)
                for a in pts[1:]:
                    dx, dy = np.round(a - prev, 1) + 0.0
                    d += "l%g%s%g" % (dx, "" if dy < 0 else " ", dy)
                    prev = np.round(prev + np.array([dx, dy]), 1)
                d += "z"
        by.setdefault(lab2hex(q), []).append(d)
    bg = (
        f'<rect width="{piece.w}" height="{piece.h}" fill="{grout_color}"/>\n'
        if grout_color
        else ""
    )
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{piece.w}" height="{piece.h}" viewBox="0 0 {piece.w} {piece.h}" role="img">\n<title>{title}</title>\n{bg}'
        + "\n".join(
            f'<path fill="{c}" fill-rule="evenodd" d="{"".join(ds)}"/>'
            for c, ds in sorted(by.items())
        )
        + "\n</svg>\n"
    )

"""Smallholdings and lay-bys on the walk from Yadgar. Run via curbside.py --plots-only."""
from collections import Counter
import json
import math

import numpy as np
from PIL import Image, ImageDraw, ImageChops
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra


def layout(root, lm, graph, mask, pixel, ground):
    points = np.asarray(graph["nodes"])
    nodes = points[:, [0, 2]]
    # Use the same 3D edge lengths as World.road_path and continue beyond spawn.
    a, b, widths = np.asarray(graph["edges"]).T
    a, b = a.astype(int), b.astype(int)
    lengths = np.linalg.norm(points[b] - points[a], axis=1)
    network = coo_matrix((lengths, (a, b)), shape=(len(nodes),)*2).tocsr()
    island = lm["yadgar_chowk"]
    nearest = lambda p: np.argmin(np.linalg.norm(nodes-p, axis=1))
    distance, prev = dijkstra(network, directed=False, indices=nearest(island), return_predecessors=True)
    end = nearest(lm["city_park"])
    route = set()
    while prev[end] >= 0:
        if distance[prev[end]] < 226:
            route.add(tuple(sorted((int(prev[end]), int(end)))))
        end = prev[end]
    assert route
    rng = np.random.default_rng(733)
    sites = []
    for i, j, width in zip(a, b, widths):
        on_walk = tuple(sorted((int(i), int(j)))) in route
        edge = nodes[j] - nodes[i]
        length = np.linalg.norm(edge)
        if length < 1 or (not on_walk and min(distance[i], distance[j]) > 74):
            continue
        tangent = edge / length
        for k in range(max(1, math.ceil(length / 4))):
            q = nodes[i] + edge * ((k+.5) / math.ceil(length / 4))
            if np.linalg.norm(q-island) < 8:
                continue
            for side in (-1, 1):
                sites.append((q, side * tangent, width * .5, on_walk))

    # Width parallel to street, then depth. Include the tilted bike and the
    # overhang of the canopy, wall caps and the outer trees of a fruit garden.
    sizes = {"court": (10.2, 4.8), "orchard": (9.2, 5.4), "garden": (5.6, 3.8),
             "timber": (3.8, 2.2), "bike_still": (2.6, 1.65), "van": (5.4, 2.4),
             "fruit_canopy": (3.2, 2.4), "handcart": (3.2, 2.2)}
    plots, props, planted = [], [], []
    draw = ImageDraw.Draw(mask)

    def try_site(kind, site, extra):
        q, axis, curb, walk = site
        wide, deep = sizes[kind]
        back = np.array([-axis[1], axis[0]])
        p = q + back * (curb + deep/2 + extra)
        if np.linalg.norm(p-island) < 15 or not walk and np.linalg.norm(p-island) > 76:
            return False
        # Avoid identical neighbouring kits and leave sight lines between lots.
        for other, where in planted:
            if np.linalg.norm(where-p) < (15 if other == kind else 4.8):
                return False
        corners = [p + x*axis*(wide/2+.55) + z*back*(deep/2+.55)
                   for x,z in [(-1,-1),(1,-1),(1,1),(-1,1)]]
        pix = [pixel(c) for c in corners]
        lo, hi = np.min(pix, axis=0), np.max(pix, axis=0)+1
        cover = Image.new("L", tuple(hi-lo))
        ImageDraw.Draw(cover).polygon([tuple(v-lo) for v in pix], 255)
        if ImageChops.multiply(mask.crop((*lo,*hi)),cover).getbbox():
            return False
        relief = np.ptp([ground(c) for c in corners] + [ground(p)])
        if relief > {"court": .52, "orchard": .83, "garden": .38, "van": .38,
                     "timber": .29, "fruit_canopy": .28}.get(kind, .23):
            return False
        draw.polygon(pix, 255)
        planted.append((kind,p))
        yard = kind in ("court","garden","timber","orchard")
        look = -back if yard or kind == "fruit_canopy" else axis
        yaw = math.atan2(*look) + (.16 if kind == "bike_still" else 0)
        row = [kind, round(float(p[0]),2), round(ground(p),2), round(float(p[1]),2), round(yaw,4)]
        (plots if yard else props).append(row)
        return True

    # First reserve large secluded lots. Smaller stands and vehicles can
    # still fit in the gap between the garden walls and the pavement.
    for kinds, offsets in [
        (["court","orchard","garden","orchard","court"], (4.8, 7.8, 10.5, 13.5)),
        (["van","fruit_canopy","bike_still","timber","handcart"], (1.0, 2.1, 3.6, 5.3)),
    ]:
        rng.shuffle(sites)
        sites.sort(key=lambda s: not s[3])
        for k, site in enumerate(sites):
            kind = kinds[k % len(kinds)]
            if not any(try_site(kind, site, extra) for extra in offsets) and site[3]:
                # On the starting street, try the next size down as well.
                smaller = "garden" if kind in ("orchard","court") else "fruit_canopy"
                if kind != "garden":
                    any(try_site(smaller, site, extra) for extra in offsets)
    print("Walk", len(route), "edges", Counter(k for k, _ in planted))
    path = root / "game/props/street/plots.json"
    path.write_text(json.dumps(dict(plots=plots, props=props), separators=(",",":"))+"\n")

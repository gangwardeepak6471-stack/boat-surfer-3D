#!/usr/bin/env python3
"""Deterministic pure-Python seamless PBR PNG texture generator for Amazon Boat Surfer.
Generates crisp, tileable albedo, normal, foam, radial spray, leaf-card cutout,
bark, moss/grass, wet rock, riverbank sand, glossy hull, and wood plank textures.
"""
import math
import struct
import zlib
from pathlib import Path

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "textures"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def write_png(path: Path, width: int, height: int, rgba_rows: list[bytearray]) -> None:
    raw = bytearray()
    for row in rgba_rows:
        raw.append(0)  # filter type 0
        raw.extend(row)

    def chunk(ctype: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + ctype + data + struct.pack(">I", zlib.crc32(ctype + data) & 0xFFFFFFFF)

    png = bytearray(b"\x89PNG\r\n\x1a\n")
    png.extend(chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)))
    png.extend(chunk(b"IDAT", zlib.compress(bytes(raw), 6)))
    png.extend(chunk(b"IEND", b""))
    path.write_bytes(bytes(png))
    print(f"  wrote {path.name} ({width}x{height}, {len(png)} bytes)")


def clamp8(v: float) -> int:
    if v < 0.0:
        return 0
    if v > 255.0:
        return 255
    return int(v)


def _hash2(ix: int, iy: int, period_x: int, period_y: int, seed: int) -> float:
    x = ix % period_x
    y = iy % period_y
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / float(0xFFFFFF)


def tileable_noise(u: float, v: float, freq_x: int, freq_y: int, seed: int) -> float:
    fx = u * freq_x
    fy = v * freq_y
    ix = int(math.floor(fx))
    iy = int(math.floor(fy))
    tx = fx - ix
    ty = fy - iy
    sx = tx * tx * (3.0 - 2.0 * tx)
    sy = ty * ty * (3.0 - 2.0 * ty)
    a = _hash2(ix, iy, freq_x, freq_y, seed)
    b = _hash2(ix + 1, iy, freq_x, freq_y, seed)
    c = _hash2(ix, iy + 1, freq_x, freq_y, seed)
    d = _hash2(ix + 1, iy + 1, freq_x, freq_y, seed)
    return (a + (b - a) * sx) * (1.0 - sy) + (c + (d - c) * sx) * sy


def tileable_fbm(u: float, v: float, base_fx: int, base_fy: int, octaves: int, seed: int) -> float:
    total = 0.0
    amp = 0.5
    norm = 0.0
    fx = base_fx
    fy = base_fy
    for o in range(octaves):
        total += tileable_noise(u, v, fx, fy, seed + o * 31) * amp
        norm += amp
        amp *= 0.5
        fx *= 2
        fy *= 2
    return total / norm


def height_to_normal_png(path: Path, hmap: list[list[float]], strength: float) -> None:
    size = len(hmap)
    rows: list[bytearray] = []
    for y in range(size):
        row = bytearray(size * 4)
        ym = (y - 1) % size
        yp = (y + 1) % size
        for x in range(size):
            xm = (x - 1) % size
            xp = (x + 1) % size
            dx = (hmap[y][xp] - hmap[y][xm]) * strength
            dy = (hmap[yp][x] - hmap[ym][x]) * strength
            nx, ny, nz = -dx, -dy, 1.0
            inv_len = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            i = x * 4
            row[i] = clamp8((nx * inv_len * 0.5 + 0.5) * 255.0)
            row[i + 1] = clamp8((ny * inv_len * 0.5 + 0.5) * 255.0)
            row[i + 2] = clamp8((nz * inv_len * 0.5 + 0.5) * 255.0)
            row[i + 3] = 255
        rows.append(row)
    write_png(path, size, size, rows)


def gen_water_normals() -> None:
    s = 256
    # Map A: rolling river wavelets
    ha = []
    for y in range(s):
        v = y / float(s)
        r = []
        for x in range(s):
            u = x / float(s)
            w = (
                math.sin((u * 2.0 + v * 4.0) * math.tau) * 0.24
                + math.cos((u * 5.0 - v * 3.0) * math.tau) * 0.16
                + tileable_fbm(u, v, 6, 6, 4, 101) * 0.72
            )
            r.append(w)
        ha.append(r)
    height_to_normal_png(OUT_DIR / "water_normal_a.png", ha, 9.5)

    # Map B: fine cross ripples for bright shimmering highlights
    hb = []
    for y in range(s):
        v = y / float(s)
        r = []
        for x in range(s):
            u = x / float(s)
            w = (
                math.sin((u * 6.0 - v * 5.0) * math.tau) * 0.20
                + math.sin((u * 3.0 + v * 7.0) * math.tau) * 0.18
                + tileable_fbm(u, v, 10, 10, 3, 211) * 0.68
            )
            r.append(w)
        hb.append(r)
    height_to_normal_png(OUT_DIR / "water_normal_b.png", hb, 11.0)


def gen_foam_and_spray() -> None:
    # Seamless lacy foam texture
    s = 256
    rows = []
    for y in range(s):
        v = y / float(s)
        row = bytearray(s * 4)
        for x in range(s):
            u = x / float(s)
            n1 = tileable_fbm(u, v, 5, 5, 4, 307)
            n2 = tileable_fbm(u, v, 12, 12, 3, 353)
            web = abs(n1 - 0.5) * 2.0
            lace = max(0.0, 1.0 - web * 2.9)
            bub = max(0.0, (n2 - 0.52) * 2.4)
            alpha = min(1.0, lace * 0.8 + bub * 0.7)
            i = x * 4
            row[i] = clamp8(230 + 25 * alpha)
            row[i + 1] = clamp8(248 + 7 * alpha)
            row[i + 2] = 255
            row[i + 3] = clamp8(alpha * 255.0)
        rows.append(row)
    write_png(OUT_DIR / "water_foam.png", s, s, rows)

    # Soft radial misty splash droplet billboard (replaces solid white spheres!)
    sp = 128
    srows = []
    for y in range(sp):
        ny = (y / float(sp - 1)) * 2.0 - 1.0
        row = bytearray(sp * 4)
        for x in range(sp):
            nx = (x / float(sp - 1)) * 2.0 - 1.0
            dist = math.sqrt(nx * nx + ny * ny)
            ang = math.atan2(ny, nx)
            # Soft wisp breakup around edges so droplets look organic & misty
            wisp = (
                math.sin(ang * 5.0) * 0.08
                + math.cos(ang * 9.0 + 1.2) * 0.05
                + tileable_noise((nx + 1.0) * 0.5, (ny + 1.0) * 0.5, 6, 6, 419) * 0.22
                - 0.11
            )
            r_eff = dist + wisp
            a = max(0.0, min(1.0, 1.0 - (r_eff / 0.90)))
            a = a * a * (3.0 - 2.0 * a)
            core = max(0.0, 1.0 - dist * 1.4)
            i = x * 4
            row[i] = clamp8(215 + core * 40)
            row[i + 1] = clamp8(242 + core * 13)
            row[i + 2] = 255
            row[i + 3] = clamp8(a * 235.0)
        srows.append(row)
    write_png(OUT_DIR / "water_spray.png", sp, sp, srows)


def gen_jungle_leaf_card() -> None:
    # Lush layered tropical palm/broadleaf cluster with crisp alpha cutout
    s = 256
    rows = []
    fronds = [
        (0.50, 0.92, -0.02, 0.80, 0.17, 1.0),
        (0.50, 0.88, -0.52, 0.72, 0.15, 0.9),
        (0.50, 0.88, 0.52, 0.72, 0.15, 0.92),
        (0.50, 0.84, -0.96, 0.58, 0.13, 0.82),
        (0.50, 0.84, 0.96, 0.58, 0.13, 0.84),
        (0.32, 0.62, -0.35, 0.42, 0.13, 0.96),
        (0.68, 0.62, 0.35, 0.42, 0.13, 0.98),
    ]
    for y in range(s):
        v = y / float(s - 1)
        row = bytearray(s * 4)
        for x in range(s):
            u = x / float(s - 1)
            hit = False
            best_shade = 0.0
            best_tip = 0.0
            best_vein = 0.0
            for ox, oy, ang, flen, fw, bright in fronds:
                dx = u - ox
                dy = v - oy
                # Rotate into frond space where -Y is along frond tip
                ca = math.cos(-ang)
                sa = math.sin(-ang)
                lx = dx * ca - dy * sa
                ly = -(dx * sa + dy * ca)
                if -0.02 <= ly <= flen:
                    t = max(0.0, min(1.0, ly / flen))
                    serr = 0.028 * math.sin(t * 36.0)
                    half_w = math.sin(t * math.pi) ** 0.72 * fw + serr * (1.0 - t * 0.6)
                    if abs(lx) <= max(0.006, half_w):
                        hit = True
                        vein = max(0.0, 1.0 - abs(lx) / max(0.012, half_w * 0.25))
                        shade = bright * (0.72 + 0.36 * t) * (1.0 - (abs(lx) / max(0.01, half_w)) * 0.28)
                        if shade >= best_shade:
                            best_shade = shade
                            best_tip = t
                            best_vein = vein
            i = x * 4
            if hit:
                n = tileable_noise(u, v, 14, 14, 521)
                # Rich vibrant Amazon emerald -> sunlit lime tip
                r = (26 + best_tip * 66 + best_vein * 24 + n * 16) * best_shade
                g = (96 + best_tip * 98 + best_vein * 22 + n * 20) * best_shade
                b = (22 + best_tip * 28 + n * 10) * best_shade
                row[i] = clamp8(r)
                row[i + 1] = clamp8(g)
                row[i + 2] = clamp8(b)
                row[i + 3] = 255
            else:
                row[i] = 28
                row[i + 1] = 104
                row[i + 2] = 30
                row[i + 3] = 0
        rows.append(row)
    write_png(OUT_DIR / "jungle_leaf_card.png", s, s, rows)


def gen_bark() -> None:
    s = 256
    hmap = []
    rows = []
    for y in range(s):
        v = y / float(s)
        row = bytearray(s * 4)
        hr = []
        for x in range(s):
            u = x / float(s)
            ridge = tileable_fbm(u, v * 0.45, 16, 4, 4, 601)
            crack = abs(math.sin((u * 14.0 + ridge * 2.2) * math.tau))
            moss = max(0.0, tileable_fbm(u, v, 5, 5, 3, 643) - 0.62) * 2.8
            h = ridge * 0.6 + crack * 0.4
            hr.append(h)
            r = 68 + h * 48 - moss * 25
            g = 46 + h * 34 + moss * 42
            b = 30 + h * 20 - moss * 6
            i = x * 4
            row[i] = clamp8(r)
            row[i + 1] = clamp8(g)
            row[i + 2] = clamp8(b)
            row[i + 3] = 255
        rows.append(row)
        hmap.append(hr)
    write_png(OUT_DIR / "tree_bark_albedo.png", s, s, rows)
    height_to_normal_png(OUT_DIR / "tree_bark_normal.png", hmap, 10.0)


def gen_terrain_textures() -> None:
    s = 256
    # Lush green forest floor & moss
    rows_g = []
    for y in range(s):
        v = y / float(s)
        row = bytearray(s * 4)
        for x in range(s):
            u = x / float(s)
            n1 = tileable_fbm(u, v, 6, 6, 4, 709)
            n2 = tileable_fbm(u, v, 18, 18, 3, 733)
            clump = max(0.0, min(1.0, n1 * 0.7 + n2 * 0.3))
            r = 26 + clump * 46 + (n2 - 0.5) * 18
            g = 88 + clump * 88 + (n2 - 0.5) * 24
            b = 24 + clump * 28
            i = x * 4
            row[i] = clamp8(r)
            row[i + 1] = clamp8(g)
            row[i + 2] = clamp8(b)
            row[i + 3] = 255
        rows_g.append(row)
    write_png(OUT_DIR / "terrain_grass_moss.png", s, s, rows_g)

    # Wet mossy rock cliff texture
    rows_r = []
    for y in range(s):
        v = y / float(s)
        row = bytearray(s * 4)
        for x in range(s):
            u = x / float(s)
            n = tileable_fbm(u, v, 8, 8, 4, 809)
            strata = math.sin((v * 5.0 + n * 1.4) * math.tau) * 0.5 + 0.5
            moss = max(0.0, tileable_fbm(u, v, 6, 6, 3, 823) - 0.54) * 2.1
            base = 64 + n * 58 + strata * 18
            r = base * (1.0 - moss * 0.6) + 34 * moss * 0.6
            g = (base + 6) * (1.0 - moss * 0.45) + 104 * moss * 0.45
            b = (base + 4) * (1.0 - moss * 0.62) + 32 * moss * 0.62
            i = x * 4
            row[i] = clamp8(r)
            row[i + 1] = clamp8(g)
            row[i + 2] = clamp8(b)
            row[i + 3] = 255
        rows_r.append(row)
    write_png(OUT_DIR / "terrain_wet_rock.png", s, s, rows_r)

    # Warm riverbank sand/pebble edge
    rows_m = []
    for y in range(s):
        v = y / float(s)
        row = bytearray(s * 4)
        for x in range(s):
            u = x / float(s)
            n = tileable_fbm(u, v, 9, 9, 4, 907)
            peb = tileable_noise(u, v, 24, 24, 929)
            r = 128 + n * 52 + (peb - 0.5) * 24
            g = 112 + n * 42 + (peb - 0.5) * 20
            b = 72 + n * 28 + (peb - 0.5) * 14
            i = x * 4
            row[i] = clamp8(r)
            row[i + 1] = clamp8(g)
            row[i + 2] = clamp8(b)
            row[i + 3] = 255
        rows_m.append(row)
    write_png(OUT_DIR / "terrain_river_mud.png", s, s, rows_m)


def gen_boat_and_wood() -> None:
    s = 256
    # Glossy fiberglass/carbon racing hull stripe texture
    rows_b = []
    for y in range(s):
        v = y / float(s)
        row = bytearray(s * 4)
        for x in range(s):
            u = x / float(s)
            # Subtle carbon weave sheen
            weave = ((x // 3 + y // 3) % 2) * 8
            # Bold white/cyan center racing stripe + twin pin-stripes
            center = abs(u - 0.5)
            if center < 0.08:
                r, g, b = 248, 250, 255
            elif 0.105 < center < 0.135:
                r, g, b = 36, 224, 238
            elif 0.15 < center < 0.175:
                r, g, b = 18, 24, 30
            else:
                # Neutral light base tinted by per-boat material albedo_color!
                r = 226 + weave
                g = 230 + weave
                b = 234 + weave
            # Subtle glossy panel seam
            if abs(v - 0.35) < 0.008 or abs(v - 0.72) < 0.008:
                r, g, b = r - 36, g - 36, b - 36
            i = x * 4
            row[i] = clamp8(r)
            row[i + 1] = clamp8(g)
            row[i + 2] = clamp8(b)
            row[i + 3] = 255
        rows_b.append(row)
    write_png(OUT_DIR / "boat_hull_tex.png", s, s, rows_b)

    # Weathered wood planks + cyan/gold boost chevron arrow stripe for ramps
    rows_w = []
    for y in range(s):
        v = y / float(s)
        row = bytearray(s * 4)
        for x in range(s):
            u = x / float(s)
            plank_seam = 1.0 if (y % 32) < 2 else 0.0
            grain = tileable_fbm(u * 0.4, v * 2.5, 4, 12, 3, 971)
            r = 118 + grain * 48 - plank_seam * 54
            g = 76 + grain * 32 - plank_seam * 38
            b = 42 + grain * 18 - plank_seam * 22
            # Bright boost chevrons down the middle
            chev_y = (v * 3.0 + abs(u - 0.5) * 1.4) % 1.0
            if 0.16 < u < 0.84 and 0.34 < chev_y < 0.58:
                r, g, b = 36, 232, 248
            elif 0.16 < u < 0.84 and 0.58 <= chev_y < 0.66:
                r, g, b = 255, 210, 62
            i = x * 4
            row[i] = clamp8(r)
            row[i + 1] = clamp8(g)
            row[i + 2] = clamp8(b)
            row[i + 3] = 255
        rows_w.append(row)
    write_png(OUT_DIR / "wood_plank_tex.png", s, s, rows_w)


def main() -> None:
    print("Generating seamless PBR textures in", OUT_DIR)
    gen_water_normals()
    gen_foam_and_spray()
    gen_jungle_leaf_card()
    gen_bark()
    gen_terrain_textures()
    gen_boat_and_wood()
    print("All 12 textures generated cleanly.")


if __name__ == "__main__":
    main()

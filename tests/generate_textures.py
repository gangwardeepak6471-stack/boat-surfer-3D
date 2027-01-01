#!/usr/bin/env python3
"""Deterministic pure-Python seamless PBR PNG texture generator for Amazon Boat Surfer.
Generates realistic dark rainforest moss/rock/earth, natural olive-green foliage cards,
water normal maps, soft foam/spray sprites, orange-teal racing hull, weathered chevron
ramp planks, AND a 1024x512 equirectangular cloudy tropical sky panorama.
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
        raw.append(0)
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
    ha = []
    for y in range(s):
        v = y / float(s)
        r = []
        for x in range(s):
            u = x / float(s)
            w = (
                math.sin((u * 3.0 + v * 5.0) * math.tau) * 0.16
                + math.cos((u * 6.0 - v * 4.0) * math.tau) * 0.12
                + tileable_fbm(u, v, 8, 8, 4, 101) * 0.78
            )
            r.append(w)
        ha.append(r)
    height_to_normal_png(OUT_DIR / "water_normal_a.png", ha, 10.5)

    hb = []
    for y in range(s):
        v = y / float(s)
        r = []
        for x in range(s):
            u = x / float(s)
            w = (
                math.sin((u * 8.0 - v * 7.0) * math.tau) * 0.14
                + math.sin((u * 5.0 + v * 9.0) * math.tau) * 0.14
                + tileable_fbm(u, v, 14, 14, 3, 211) * 0.74
            )
            r.append(w)
        hb.append(r)
    height_to_normal_png(OUT_DIR / "water_normal_b.png", hb, 12.0)


def gen_foam_and_spray() -> None:
    s = 256
    rows = []
    for y in range(s):
        v = y / float(s)
        row = bytearray(s * 4)
        for x in range(s):
            u = x / float(s)
            n1 = tileable_fbm(u, v, 7, 7, 4, 307)
            n2 = tileable_fbm(u, v, 16, 16, 3, 353)
            web = abs(n1 - 0.5) * 2.0
            lace = max(0.0, 1.0 - web * 2.8)
            bub = max(0.0, (n2 - 0.50) * 2.6)
            alpha = min(1.0, lace * 0.78 + bub * 0.75)
            i = x * 4
            row[i] = clamp8(236 + 19 * alpha)
            row[i + 1] = clamp8(246 + 9 * alpha)
            row[i + 2] = 252
            row[i + 3] = clamp8(alpha * 255.0)
        rows.append(row)
    write_png(OUT_DIR / "water_foam.png", s, s, rows)

    sp = 128
    srows = []
    for y in range(sp):
        ny = (y / float(sp - 1)) * 2.0 - 1.0
        row = bytearray(sp * 4)
        for x in range(sp):
            nx = (x / float(sp - 1)) * 2.0 - 1.0
            dist = math.sqrt(nx * nx + ny * ny)
            ang = math.atan2(ny, nx)
            wisp = (
                math.sin(ang * 5.0) * 0.08
                + math.cos(ang * 9.0 + 1.2) * 0.05
                + tileable_noise((nx + 1.0) * 0.5, (ny + 1.0) * 0.5, 6, 6, 419) * 0.24
                - 0.12
            )
            a = max(0.0, min(1.0, 1.0 - ((dist + wisp) / 0.90)))
            a = a * a * (3.0 - 2.0 * a)
            i = x * 4
            row[i] = 240
            row[i + 1] = 248
            row[i + 2] = 250
            row[i + 3] = clamp8(a * 225.0)
        srows.append(row)
    write_png(OUT_DIR / "water_spray.png", sp, sp, srows)


def gen_cloudy_sky_panorama() -> None:
    """512x256 equirectangular sky panorama: rich tropical blue zenith, layered fluffy white
    cumulus clouds, warm sunlit horizon glow, and dark jungle reflection band below horizon."""
    w, h = 512, 256
    rows = []
    sun_u, sun_v = 0.52, 0.34
    for y in range(h):
        v = y / float(h - 1)  # 0 = zenith, 0.5 = horizon, 1.0 = nadir
        row = bytearray(w * 4)
        for x in range(w):
            u = x / float(w)
            if v <= 0.52:
                elev = max(0.0, min(1.0, 1.0 - (v / 0.52)))
                # Rich tropical sky blue gradient -> bright sunlit pale azure horizon
                sky_r = 28.0 * elev + 168.0 * (1.0 - elev) ** 1.7 + 44.0 * (1.0 - elev)
                sky_g = 92.0 * elev + 206.0 * (1.0 - elev) ** 1.4 + 34.0 * (1.0 - elev)
                sky_b = 186.0 * elev + 228.0 * (1.0 - elev) ** 1.2 + 12.0 * (1.0 - elev)

                # Soft sunlit halo near sun
                du = min(abs(u - sun_u), 1.0 - abs(u - sun_u)) * 2.0
                dv = v - sun_v
                sdist = math.sqrt(du * du + dv * dv)
                sun_glow = math.exp(-sdist * 5.2) * 0.55 + math.exp(-sdist * 24.0) * 0.85
                sky_r += sun_glow * 96.0
                sky_g += sun_glow * 82.0
                sky_b += sun_glow * 46.0

                # Fluffy white cumulus cloud layer (denser mid-elev)
                c_band = math.sin(min(1.0, max(0.0, (0.50 - v) / 0.44)) * math.pi) ** 0.55
                cn1 = tileable_fbm(u, v * 1.8, 6, 4, 4, 1117)
                cn2 = tileable_fbm(u, v * 2.6, 12, 6, 3, 1201)
                cloud_raw = (cn1 * 0.72 + cn2 * 0.28) * c_band
                cloud_alpha = max(0.0, min(1.0, (cloud_raw - 0.34) * 3.1))
                # Bright sunlit cloud tops vs cooler blue-grey undersides
                top_lit = max(0.0, min(1.0, (cn1 - 0.36) * 2.8 + elev * 0.3))
                cl_r = 166.0 + top_lit * 86.0
                cl_g = 178.0 + top_lit * 74.0
                cl_b = 196.0 + top_lit * 56.0
                r = sky_r * (1.0 - cloud_alpha) + cl_r * cloud_alpha
                g = sky_g * (1.0 - cloud_alpha) + cl_g * cloud_alpha
                b = sky_b * (1.0 - cloud_alpha) + cl_b * cloud_alpha

                # Misty horizon treeline silhouette right at v ~ 0.49..0.52
                if v > 0.46:
                    tree_line = 0.488 - tileable_fbm(u, 0.5, 24, 1, 3, 1303) * 0.024
                    if v > tree_line:
                        mt = min(1.0, (v - tree_line) / 0.025)
                        r = r * (1.0 - mt * 0.72) + 34.0 * mt * 0.72
                        g = g * (1.0 - mt * 0.72) + 56.0 * mt * 0.72
                        b = b * (1.0 - mt * 0.72) + 36.0 * mt * 0.72
            else:
                # Below horizon: dark shaded Amazon canopy / olive-green bounce for water reflections
                d = (v - 0.52) / 0.48
                n = tileable_fbm(u, v, 10, 6, 3, 1409)
                r = (28.0 + n * 16.0) * (1.0 - d * 0.5)
                g = (52.0 + n * 28.0) * (1.0 - d * 0.4)
                b = (26.0 + n * 14.0) * (1.0 - d * 0.5)

            i = x * 4
            row[i] = clamp8(r)
            row[i + 1] = clamp8(g)
            row[i + 2] = clamp8(b)
            row[i + 3] = 255
        rows.append(row)
    write_png(OUT_DIR / "amazon_sky_clouds.png", w, h, rows)


def gen_jungle_leaf_card() -> None:
    """Realistic dense dark-emerald / olive-green / shaded tropical foliage card (NO neon plastic green!)."""
    s = 256
    rows = []
    fronds = [
        (0.50, 0.94, 0.00, 0.84, 0.19, 1.00),
        (0.50, 0.90, -0.48, 0.76, 0.18, 0.92),
        (0.50, 0.90, 0.48, 0.76, 0.18, 0.94),
        (0.50, 0.86, -0.92, 0.64, 0.16, 0.80),
        (0.50, 0.86, 0.92, 0.64, 0.16, 0.82),
        (0.30, 0.66, -0.30, 0.48, 0.16, 0.96),
        (0.70, 0.66, 0.30, 0.48, 0.16, 0.98),
        (0.50, 0.56, -1.25, 0.44, 0.14, 0.76),
        (0.50, 0.56, 1.25, 0.44, 0.14, 0.76),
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
                ca = math.cos(-ang)
                sa = math.sin(-ang)
                lx = dx * ca - dy * sa
                ly = -(dx * sa + dy * ca)
                if -0.02 <= ly <= flen:
                    t = max(0.0, min(1.0, ly / flen))
                    serr = 0.032 * math.sin(t * 42.0)
                    half_w = math.sin(t * math.pi) ** 0.66 * fw + serr * (1.0 - t * 0.55)
                    if abs(lx) <= max(0.008, half_w):
                        hit = True
                        vein = max(0.0, 1.0 - abs(lx) / max(0.012, half_w * 0.22))
                        shade = bright * (0.62 + 0.42 * t) * (1.0 - (abs(lx) / max(0.01, half_w)) * 0.26)
                        if shade >= best_shade:
                            best_shade = shade
                            best_tip = t
                            best_vein = vein
            i = x * 4
            if hit:
                n = tileable_noise(u, v, 16, 16, 521)
                # Natural deep forest olive-green with subtle warm sunlit leaf tips
                r = (24 + best_tip * 44 + best_vein * 14 + n * 12) * best_shade
                g = (52 + best_tip * 58 + best_vein * 16 + n * 16) * best_shade
                b = (18 + best_tip * 18 + n * 7) * best_shade
                row[i] = clamp8(r)
                row[i + 1] = clamp8(g)
                row[i + 2] = clamp8(b)
                row[i + 3] = 255
            else:
                row[i] = 22
                row[i + 1] = 48
                row[i + 2] = 18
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
            moss = max(0.0, tileable_fbm(u, v, 5, 5, 3, 643) - 0.54) * 2.8
            h = ridge * 0.6 + crack * 0.4
            hr.append(h)
            r = 58 + h * 42 - moss * 22
            g = 44 + h * 30 + moss * 36
            b = 28 + h * 18 - moss * 8
            i = x * 4
            row[i] = clamp8(r)
            row[i + 1] = clamp8(g)
            row[i + 2] = clamp8(b)
            row[i + 3] = 255
        rows.append(row)
        hmap.append(hr)
    write_png(OUT_DIR / "tree_bark_albedo.png", s, s, rows)
    height_to_normal_png(OUT_DIR / "tree_bark_normal.png", hmap, 10.5)


def gen_terrain_textures() -> None:
    s = 256
    # Deep shaded rainforest moss & dark forest floor (ZERO bright neon green!)
    rows_g = []
    for y in range(s):
        v = y / float(s)
        row = bytearray(s * 4)
        for x in range(s):
            u = x / float(s)
            n1 = tileable_fbm(u, v, 7, 7, 4, 709)
            n2 = tileable_fbm(u, v, 20, 20, 3, 733)
            clump = max(0.0, min(1.0, n1 * 0.72 + n2 * 0.28))
            r = 20 + clump * 34 + (n2 - 0.5) * 14
            g = 44 + clump * 48 + (n2 - 0.5) * 18
            b = 16 + clump * 16
            i = x * 4
            row[i] = clamp8(r)
            row[i + 1] = clamp8(g)
            row[i + 2] = clamp8(b)
            row[i + 3] = 255
        rows_g.append(row)
    write_png(OUT_DIR / "terrain_grass_moss.png", s, s, rows_g)

    # Dark wet mossy riverbank rock
    rows_r = []
    for y in range(s):
        v = y / float(s)
        row = bytearray(s * 4)
        for x in range(s):
            u = x / float(s)
            n = tileable_fbm(u, v, 8, 8, 4, 809)
            strata = math.sin((v * 5.0 + n * 1.4) * math.tau) * 0.5 + 0.5
            moss = max(0.0, tileable_fbm(u, v, 6, 6, 3, 823) - 0.48) * 2.1
            base = 46 + n * 48 + strata * 16
            r = base * (1.0 - moss * 0.55) + 26 * moss * 0.55
            g = (base + 4) * (1.0 - moss * 0.45) + 56 * moss * 0.45
            b = (base + 2) * (1.0 - moss * 0.58) + 22 * moss * 0.58
            i = x * 4
            row[i] = clamp8(r)
            row[i + 1] = clamp8(g)
            row[i + 2] = clamp8(b)
            row[i + 3] = 255
        rows_r.append(row)
    write_png(OUT_DIR / "terrain_wet_rock.png", s, s, rows_r)

    # Dark wet riverbank earth, silt & roots
    rows_m = []
    for y in range(s):
        v = y / float(s)
        row = bytearray(s * 4)
        for x in range(s):
            u = x / float(s)
            n = tileable_fbm(u, v, 9, 9, 4, 907)
            peb = tileable_noise(u, v, 24, 24, 929)
            r = 56 + n * 44 + (peb - 0.5) * 20
            g = 44 + n * 34 + (peb - 0.5) * 16
            b = 26 + n * 22 + (peb - 0.5) * 12
            i = x * 4
            row[i] = clamp8(r)
            row[i + 1] = clamp8(g)
            row[i + 2] = clamp8(b)
            row[i + 3] = 255
        rows_m.append(row)
    write_png(OUT_DIR / "terrain_river_mud.png", s, s, rows_m)


def gen_boat_and_wood() -> None:
    s = 256
    # Sleek orange/teal/carbon-accent fiberglass speedboat texture
    rows_b = []
    for y in range(s):
        v = y / float(s)
        row = bytearray(s * 4)
        for x in range(s):
            u = x / float(s)
            weave = ((x // 3 + y // 3) % 2) * 6
            center = abs(u - 0.5)
            if center < 0.065:
                r, g, b = 34, 188, 198  # bold teal spine stripe
            elif 0.075 < center < 0.115:
                r, g, b = 26, 30, 34    # dark carbon pinstripe
            else:
                # Neutral glossy light base modulated by boat primary_color!
                r = 238 + weave
                g = 236 + weave
                b = 232 + weave
            if abs(v - 0.36) < 0.008 or abs(v - 0.72) < 0.008:
                r, g, b = r - 38, g - 38, b - 38
            i = x * 4
            row[i] = clamp8(r)
            row[i + 1] = clamp8(g)
            row[i + 2] = clamp8(b)
            row[i + 3] = 255
        rows_b.append(row)
    write_png(OUT_DIR / "boat_hull_tex.png", s, s, rows_b)

    # Weathered Amazon timber ramp planks with clean cream-wood chevrons
    rows_w = []
    for y in range(s):
        v = y / float(s)
        row = bytearray(s * 4)
        for x in range(s):
            u = x / float(s)
            plank_seam = 1.0 if (y % 32) < 3 else 0.0
            grain = tileable_fbm(u * 0.4, v * 2.5, 5, 12, 3, 971)
            r = 104 + grain * 42 - plank_seam * 52
            g = 76 + grain * 30 - plank_seam * 38
            b = 48 + grain * 18 - plank_seam * 24
            chev_y = (v * 3.0 + abs(u - 0.5) * 1.35) % 1.0
            if 0.20 < u < 0.80 and 0.36 < chev_y < 0.58:
                r, g, b = 216, 200, 162
            i = x * 4
            row[i] = clamp8(r)
            row[i + 1] = clamp8(g)
            row[i + 2] = clamp8(b)
            row[i + 3] = 255
        rows_w.append(row)
    write_png(OUT_DIR / "wood_plank_tex.png", s, s, rows_w)


def main() -> None:
    print("Generating realistic Amazon PBR textures & cloudy sky panorama in", OUT_DIR)
    gen_water_normals()
    gen_foam_and_spray()
    gen_cloudy_sky_panorama()
    gen_jungle_leaf_card()
    gen_bark()
    gen_terrain_textures()
    gen_boat_and_wood()
    print("All 13 textures generated cleanly.")


if __name__ == "__main__":
    main()

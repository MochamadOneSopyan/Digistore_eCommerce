"""Membuat seluruh gambar mini-game ke assets/game/.

Butuh g++, numpy, dan Pillow:
    python tool/game_art/build_assets.py [nama_bagian ...]
"""
import math
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).parent
OUT = HERE.parents[1] / 'assets' / 'game'
TMP = Path(tempfile.mkdtemp())
EXE = TMP / 'render.exe'
FRAMES = 16


def compile_renderer():
    subprocess.run(['g++', '-O3', '-march=native', '-ffast-math', '-std=c++17', '-static',
                    '-o', str(EXE), str(HERE / 'render.cpp')], check=True)


def render(kind, w, h, units, cy, cx=0, type=0, weapon=1, leader=0, phase=0, yaw=0, pitch=30, outline=2):
    raw = TMP / 'o.raw'
    subprocess.run([str(EXE), str(raw), kind, *map(str, [type, weapon, leader, phase, yaw, pitch, w, h, units, cy, cx])], check=True)
    im = Image.frombytes('RGBA', (w, h), raw.read_bytes())
    if not outline:
        return im
    # Garis tepi gelap supaya siluet terbaca di jalan yang ramai.
    a = im.getchannel('A')
    grown = a.filter(ImageFilter.MaxFilter(outline * 2 - 1)).filter(ImageFilter.GaussianBlur(.7))
    base = Image.new('RGBA', im.size, (14, 16, 26, 0))
    base.putalpha(grown.point(lambda v: int(v * .85)))
    return Image.alpha_composite(base, im)


def sheet(cells, cols, name, quality=90):
    w, h = cells[0].size
    out = Image.new('RGBA', (w * cols, h * -(-len(cells) // cols)))
    for i, c in enumerate(cells):
        out.paste(c, (i % cols * w, i // cols * h))
    save(out, name, quality)


def save(im, name, quality=90):
    im.save(OUT / name, 'WEBP', quality=quality, method=6)
    print(name, im.size, (OUT / name).stat().st_size // 1024, 'KB', flush=True)


def phases():
    return [2 * math.pi * i / FRAMES for i in range(FRAMES)]


def soldiers(name, leader, w, h):
    sheet([render('soldier', w, h, 2.2, .86, .10, weapon=k, leader=leader, phase=f, yaw=13, pitch=34)
           for k in (1, 2, 3, 4) for f in phases()], FRAMES, f'{name}.webp')


def leader():
    soldiers('leader', 1, 240, 288)


def squad():
    soldiers('soldier', 0, 160, 192)


def zombies():
    for name, t, size, units, cy, cols in [('zombie_a', 1, 192, 1.9, .70, 8), ('zombie_b', 2, 192, 1.9, .70, 8),
                                           ('zombie_tank', 3, 256, 2.6, .86, 8), ('zombie_boss', 4, 448, 3.1, .98, 4)]:
        sheet([render('zombie', size, size, units, cy, type=t, phase=f, yaw=180, pitch=28, outline=3 if t == 4 else 2)
               for f in phases()], cols, f'{name}.webp')


def portraits():
    for k, (u, cx) in {1: (.66, .24), 2: (.72, .30), 3: (.66, .33), 4: (.68, .18)}.items():
        save(render('weapon', 512, 256, u, .02, cx, weapon=k, phase=.3, yaw=90, pitch=12), f'weapon_{k}.webp')
    save(render('soldier', 480, 600, 2.15, .98, weapon=1, leader=1, phase=.5, yaw=150, pitch=8), 'hero.webp')


def props():
    save(render('barrel', 224, 256, 1.6, .50, pitch=26, yaw=0), 'barrel.webp')
    save(render('car', 384, 320, 2.9, .45, pitch=30, yaw=28), 'car_a.webp')
    save(render('car', 384, 320, 2.9, .45, type=1, pitch=30, yaw=-150), 'car_b.webp')
    save(render('lamp', 160, 400, 3.7, 1.55, .28, pitch=16), 'lamp.webp')
    save(render('barrier', 256, 160, 1.5, .38, pitch=26, yaw=62), 'barrier.webp')
    save(render('tree', 288, 384, 3.2, 1.25, pitch=16), 'tree.webp')


# ---------- tekstur & latar (numpy) ----------
rng = np.random.default_rng(7)


def tile_noise(w, h, cx, cy, octaves=5):
    """Noise yang menyambung di keempat sisi, nilai 0..1."""
    out, amp, tot = np.zeros((h, w)), 1.0, 0.0
    for _ in range(octaves):
        g = rng.random((cy, cx))
        x, y = np.arange(w) * cx / w, np.arange(h) * cy / h
        xi, yi = x.astype(int), y.astype(int)
        fx, fy = x - xi, y - yi
        fx, fy = fx * fx * (3 - 2 * fx), (fy * fy * (3 - 2 * fy))[:, None]
        a = g[yi[:, None] % cy, xi % cx] * (1 - fx) + g[yi[:, None] % cy, (xi + 1) % cx] * fx
        b = g[(yi[:, None] + 1) % cy, xi % cx] * (1 - fx) + g[(yi[:, None] + 1) % cy, (xi + 1) % cx] * fx
        out += amp * (a * (1 - fy) + b * fy)
        tot += amp
        amp *= .55
        cx, cy = cx * 2, cy * 2
    return out / tot


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def hexrgb(v):
    return np.array([(v >> 16) & 255, (v >> 8) & 255, v & 255], float)


def lerp(a, b, t):
    return a + (b - a) * t[..., None]


def to_image(arr):
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))


def road():
    w, h = 768, 1024
    x = np.broadcast_to(np.linspace(0, 1, w), (h, w))
    y = np.broadcast_to(np.linspace(0, 1, h, endpoint=False)[:, None], (h, w))
    big, fine = tile_noise(w, h, 4, 6), tile_noise(w, h, 96, 128, 3)
    c = lerp(hexrgb(0x3A4150), hexrgb(0x59616F), smooth(.3, .7, big)) * (.72 + .56 * fine[..., None])
    crack = np.abs(tile_noise(w, h, 5, 7) - .5)
    c = lerp(c, hexrgb(0x15181F), (1 - smooth(.002, .010, crack)) * smooth(.45, .6, tile_noise(w, h, 3, 4)))
    c *= (1 - .30 * np.exp(-((np.abs(x - .5) - .25) / .05) ** 2) * (.5 + .5 * big))[..., None]
    c = lerp(c, hexrgb(0x1C1512), smooth(.62, .74, tile_noise(w, h, 5, 5)) * .55)
    worn = smooth(.30, .52, tile_noise(w, h, 24, 32, 4))
    dash = (np.abs(x - .5) < .011) & ((y * 2 % 1) < .52)
    c = lerp(c, hexrgb(0xF1EEE2), dash * worn * .92)
    c = lerp(c, hexrgb(0xF5B52A), (np.abs(np.abs(x - .5) - .415) < .009) * worn * .95)
    curb = np.abs(x - .5) > .462
    seg = np.where((y * 8 % 1) < .5, 1.0, 0.0)
    cc = lerp(np.broadcast_to(hexrgb(0xC23A2C), c.shape), hexrgb(0xDAD6CC), seg) * (.55 + .7 * fine[..., None])
    cc *= np.where((y * 8 % .5) < .03, .4, 1)[..., None]
    c = np.where(curb[..., None], cc * np.where(np.abs(x - .5) > .492, .45, 1)[..., None], c)
    save(to_image(c), 'road.webp', 84)


def ground():
    n = 768
    a, b, f = tile_noise(n, n, 4, 4), tile_noise(n, n, 9, 9), tile_noise(n, n, 96, 96, 3)
    c = lerp(hexrgb(0x2E2A2C), hexrgb(0x4C443C), smooth(.3, .7, a))
    c = lerp(c, hexrgb(0x33482F), smooth(.50, .66, b) * .85)
    c *= (.55 + .9 * f)[..., None]
    peb = tile_noise(n, n, 60, 60, 2)
    c = lerp(c, hexrgb(0x8B8378), smooth(.72, .80, peb) * .8)
    save(to_image(c * .92), 'ground.webp', 82)


def skyline():
    w, h = 1440, 800
    y = np.linspace(0, 1, h)[:, None] * np.ones((1, w))
    x = np.ones((h, 1)) * np.linspace(0, 1, w)
    stops = [(0, 0x0B1030), (.35, 0x2A2358), (.62, 0x7A3568), (.82, 0xE0633E), (1, 0xFFC266)]
    c = np.zeros((h, w, 3))
    for i in range(3):
        c[..., i] = np.interp(y, [s[0] for s in stops], [hexrgb(s[1])[i] for s in stops])
    stars = (rng.random((h, w)) > .9993) * np.clip(1 - y * 2.2, 0, 1)
    c += np.asarray(Image.fromarray((stars * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.9)), float)[..., None] * 3
    sx, sy = .5, .86
    r = np.hypot((x - sx) * w / h, y - sy)
    c += np.exp(-(r / .42) ** 2)[..., None] * np.array([120, 62, 18]) + np.exp(-(r / .17) ** 2)[..., None] * np.array([120, 95, 50])
    warp = tile_noise(w, h, 3, 9, 6)
    cl = smooth(.46, .70, warp + .10 * np.sin(y * 16 + warp * 9)) * np.clip(1.15 - y * .7, 0, 1)
    c = lerp(c, lerp(np.broadcast_to(hexrgb(0x241C46), c.shape), hexrgb(0xFF9A5C), smooth(.2, .95, y)), cl * .75)
    lit = smooth(.44, .50, warp) * (1 - smooth(.50, .56, warp)) * smooth(.25, .8, y)
    c += lit[..., None] * np.array([70, 34, 12])
    c += (np.exp(-(r / .062) ** 6))[..., None] * np.array([255, 235, 170])
    im = to_image(c).convert('RGB')

    glow = Image.new('RGB', (w, h))
    for depth, (col, hmin, hmax, wmin, wmax, win) in enumerate([
            (0x6E3A5C, .22, .52, 38, 80, 0), (0x3B2448, .16, .46, 50, 105, .10), (0x150F24, .06, .38, 70, 150, .16)]):
        d, g = ImageDraw.Draw(im), ImageDraw.Draw(glow)
        px = -20
        while px < w:
            bw = int(rng.integers(wmin, wmax))
            mid = abs((px + bw / 2) / w - .5) * 2           # bagian tengah lebih rendah agar matahari terlihat
            bh = int(h * (hmin + (hmax - hmin) * rng.random()) * (.35 + .75 * min(1, mid * 1.5)))
            top, base = h - bh, tuple(int(v) for v in hexrgb(col))
            broken = depth and rng.random() < .4
            if broken:
                pts = [(px, h), (px, top + rng.integers(10, 50))]
                for k in range(1, 7):
                    pts.append((px + bw * k // 7, top + int(rng.integers(0, 60))))
                pts += [(px + bw, top + 30), (px + bw, h)]
                d.polygon(pts, fill=base)
            else:
                d.rectangle([px, top, px + bw, h], fill=base)
                if rng.random() < .6:
                    d.rectangle([px + bw * .2, top - 14, px + bw * .6, top], fill=base)
                if rng.random() < .5:
                    d.line([px + bw * .5, top - 60, px + bw * .5, top], fill=base, width=3)
                    if depth:
                        g.ellipse([px + bw * .5 - 3, top - 63, px + bw * .5 + 3, top - 57], fill=(255, 40, 30))
            edge = tuple(min(255, int(v * 1.5 + 26)) for v in base)
            side = px if px + bw / 2 > w / 2 else px + bw - 4
            d.rectangle([side, min(h, top + (60 if broken else 0)), side + 3, h], fill=edge)
            if win:
                for wy in range(top + (70 if broken else 16), h - 8, 17):
                    for wx in range(px + 9, px + bw - 12, 14):
                        q = rng.random()
                        if q < win:
                            wc = (255, 206, 120) if q < win * .75 else (130, 215, 255)
                            d.rectangle([wx, wy, wx + 6, wy + 9], fill=wc)
                            g.rectangle([wx, wy, wx + 6, wy + 9], fill=wc)
                        elif q < .75:
                            d.rectangle([wx, wy, wx + 6, wy + 9], fill=tuple(int(v * .62) for v in base))
            px += bw + int(rng.integers(-4, 14))
        haze = smooth(.62, 1, y) * [.42, .30, .10][depth]
        im = to_image(lerp(np.asarray(im, float), hexrgb(0xFF9A5A), haze))
    c = np.asarray(im, float)
    for sx_, s_, tilt in [(.17, .085, .10), (.80, .10, -.07), (.63, .05, .05)]:
        t = np.clip((1 - y) / .95, 0, 1)
        n = tile_noise(w, h, 9, 7, 5)
        dist = np.abs(x - sx_ - tilt * t - .05 * np.sin(t * 7 + sx_ * 20) * t) / (s_ * (.22 + t * 1.1))
        c = lerp(c, lerp(np.broadcast_to(hexrgb(0x1A1220), c.shape), hexrgb(0x5B3448), t), np.clip(1.25 - dist - (n - .3) * 1.1, 0, 1) * (1 - t ** 1.5) * .8)
        fire = np.exp(-(np.hypot((x - sx_) * w / h, (y - .985) * 1.1) / .11) ** 2)
        c += fire[..., None] * np.array([200, 88, 20])
    bloom = np.asarray(glow.filter(ImageFilter.GaussianBlur(7)), float) * 1.3 + np.asarray(glow.filter(ImageFilter.GaussianBlur(22)), float) * .8
    save(to_image(c + bloom), 'skyline.webp', 88)


def effects():
    n, frames = 192, []
    yy, xx = np.mgrid[0:n, 0:n] / (n / 2) - 1
    r, ang = np.hypot(xx, yy), np.arctan2(yy, xx)
    a, b = tile_noise(512, 512, 7, 7, 5), tile_noise(512, 512, 14, 14, 4)
    for i in range(16):
        t = i / 15
        rad = .22 + .66 * (1 - (1 - t) ** 3)
        u = ((ang / (2 * np.pi) + .5) * 511).astype(int) % 512
        v = ((r * 1.1 - t * .55) * 300).astype(int) % 512
        px, py = ((xx * .5 + .5) * 300 + 40 * t).astype(int) % 512, ((yy * .5 + .5) * 300 + 90 * t).astype(int) % 512
        q = (a[v, u] * .35 + b[py, px] * .65)
        dens = np.clip((rad - r) / .30 + (q - .5) * 2.6 + .25, 0, 1) * smooth(1.0, .82, r)
        heat = np.clip(dens * 1.35 * (1 - t) ** .8 + (q - .5) * 1.1 * (1 - t), 0, 1)
        stops = [0, .22, .45, .70, 1]
        cols = np.array([[38, 32, 36], [120, 36, 14], [240, 96, 16], [255, 196, 60], [255, 252, 226]], float)
        rgb = np.stack([np.interp(heat, stops, cols[:, k]) for k in range(3)], -1)
        alpha = dens * (1 - smooth(.55, 1, np.full_like(r, t))) * 255
        frames.append(Image.fromarray(np.dstack([rgb, alpha]).clip(0, 255).astype(np.uint8), 'RGBA'))
    sheet(frames, 4, 'explosion.webp', 86)

    g = np.clip(1 - r, 0, 1)
    save(Image.fromarray(np.dstack([np.full((n, n, 3), 255), (g ** 2.2 * 255)]).astype(np.uint8), 'RGBA').resize((128, 128)), 'glow.webp', 95)

    star = np.zeros((n, n))
    for k, L in zip(range(7), [1, .55, .8, .5, .7, .55, .9]):
        th = -math.pi / 2 + k * 2 * math.pi / 7
        al, pe = xx * math.cos(th) + yy * math.sin(th), -xx * math.sin(th) + yy * math.cos(th)
        star = np.maximum(star, np.clip(1 - al / L, 0, 1) * np.exp(-(pe / (.13 * np.clip(1 - al / L, .05, 1))) ** 2) * (al > 0))
    star = np.clip(star * 1.5 + np.exp(-(r / .22) ** 2) * 1.6, 0, 1.6)
    rgb = np.stack([np.full_like(r, 255), np.interp(star, [0, .6, 1.2], [150, 214, 255]), np.interp(star, [0, .6, 1.3], [30, 96, 245])], -1)
    save(Image.fromarray(np.dstack([rgb, np.clip(star, 0, 1) * 255]).astype(np.uint8), 'RGBA'), 'muzzle.webp', 92)

    m = Image.new('L', (n * 2, n * 2))
    d = ImageDraw.Draw(m)
    for k in range(34):
        th, dist = rng.random() * 6.283, rng.random() ** .7 * .82
        s = (.34 * (1 - dist) + .05) * n
        cx, cy = n + math.cos(th) * dist * n, n + math.sin(th) * dist * n
        d.ellipse([cx - s, cy - s, cx + s, cy + s], fill=255)
    m = m.filter(ImageFilter.GaussianBlur(7)).point(lambda v: 255 if v > 120 else int(v * .9)).resize((n, n), Image.LANCZOS)
    im = Image.new('RGBA', (n, n), (255, 255, 255, 0))
    im.putalpha(m)
    save(im, 'splat.webp', 92)


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    compile_renderer()
    want = [a for a in sys.argv[1:] if not a.startswith('-')]
    for fn in (portraits, props, road, ground, skyline, effects, leader, squad, zombies):
        if not want or fn.__name__ in want:
            rng = np.random.default_rng(7)      # hasil sama walau dibuat sebagian
            fn()

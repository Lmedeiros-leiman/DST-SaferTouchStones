#!/usr/bin/env python3
"""Render the mod icon from the game's own art and write modicon.tex / modicon.xml.

The scene is a Caves Touch Stone under a sinkhole light shaft, with grass and saplings
around it. Every sprite comes from the installed game: anim builds are assembled frame-0
the way the game draws them, the ground is the sinkhole turf noise texture, and the beam
is the game's light-ray sprite.

    tools/icon.py [--game <DST data folder>] [--png <preview.png>]

Needs Pillow (with DDS DXT5 support) and numpy.
"""
import argparse
import io
import os
import struct
import zipfile

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_GAME = os.path.expanduser("~/.local/share/Steam/steamapps/common/Don't Starve Together/data")
SIZE = 256  # modicon.tex edge, power of two


# --- KTEX ---------------------------------------------------------------------------

def ktex_decode(b):
    assert b[:4] == b"KTEX"
    v = struct.unpack("<I", b[4:8])[0]
    fmt, mips = (v >> 4) & 31, (v >> 13) & 31
    w, h, _pitch, size = struct.unpack("<HHHI", b[8:18])
    data = b[8 + 10 * mips: 8 + 10 * mips + size]
    four = {0: b"DXT1", 1: b"DXT3", 2: b"DXT5"}.get(fmt)
    if four:
        hdr = b"DDS " + struct.pack("<7I44x", 124, 0x1007 | 0x80000, h, w, size, 0, 1)
        hdr += struct.pack("<2I4s5I", 32, 4, four, 0, 0, 0, 0, 0) + struct.pack("<5I", 0x1000, 0, 0, 0, 0)
        im = Image.open(io.BytesIO(hdr + data))
        im.load()
    elif fmt == 4:
        im = Image.frombytes("RGBA", (w, h), data)
    else:
        raise ValueError(f"unsupported KTEX pixel format {fmt}")
    return im.convert("RGBA").transpose(Image.FLIP_TOP_BOTTOM)


def ktex_encode(im):
    """DXT5 KTEX with a full mip chain down to 1x1, like the game's own textures."""
    mips = []
    cur = im.convert("RGBA")
    while True:
        buf = io.BytesIO()
        cur.transpose(Image.FLIP_TOP_BOTTOM).save(buf, "DDS", pixel_format="DXT5")
        mips.append((cur.width, cur.height, buf.getvalue()[128:]))
        if cur.width == 1 and cur.height == 1:
            break
        cur = cur.resize((max(1, cur.width // 2), max(1, cur.height // 2)), Image.LANCZOS)
    v = 0 | (2 << 4) | (1 << 9) | (len(mips) << 13) | (0xFFF << 20)
    out = b"KTEX" + struct.pack("<I", v)
    out += b"".join(struct.pack("<HHHI", w, h, 0, len(d)) for w, h, d in mips)
    return out + b"".join(d for _, _, d in mips)


# --- anim build/anim.bin ------------------------------------------------------------

class _R:
    def __init__(self, b, o=4):
        self.b, self.o = b, o

    def u32(self):
        self.o += 4
        return struct.unpack_from("<I", self.b, self.o - 4)[0]

    def f(self, n):
        self.o += 4 * n
        return struct.unpack_from(f"<{n}f", self.b, self.o - 4 * n)

    def u8(self):
        self.o += 1
        return self.b[self.o - 1]

    def s(self):
        n = self.u32()
        self.o += n
        return self.b[self.o - n:self.o].decode(errors="replace")


def _read_build(z):
    r = _R(z.read("build.bin"))
    r.u32()
    nsym = r.u32()
    r.u32()
    r.s()
    atlases = [r.s() for _ in range(r.u32())]
    syms = {}
    for _ in range(nsym):
        h, frames = r.u32(), []
        for _ in range(r.u32()):
            fn = r.u32()
            r.u32()
            r.f(4)
            frames.append((fn, r.u32(), r.u32()))
        syms[h] = frames
    verts = [r.f(6) for _ in range(r.u32())]
    return {"syms": syms, "verts": verts, "atlas": [ktex_decode(z.read(a)) for a in atlases]}


def _read_frame(z, anim, frame):
    r = _R(z.read("anim.bin"))
    r.u32()
    r.u32()
    r.u32()
    r.u32()
    for _ in range(r.u32()):
        name = r.s()
        r.u8()
        r.u32()
        r.f(1)
        frames = []
        for _ in range(r.u32()):
            r.f(4)
            nevents = r.u32()
            r.o += 4 * nevents
            els = []
            for _ in range(r.u32()):
                sh, bf, _lh = r.u32(), r.u32(), r.u32()
                els.append((sh, bf, r.f(6)))
                r.f(1)
            frames.append(els)
        if name == anim:
            return frames[frame]
    raise KeyError(anim)


def sprite(game, bank, anim, build=None, frame=0):
    """Frame of an anim assembled at the game's native scale (1 build unit = 1 px)."""
    az = zipfile.ZipFile(f"{game}/anim/{bank}.zip")
    b = _read_build(zipfile.ZipFile(f"{game}/anim/{build}.zip") if build else az)
    pieces = []
    for sh, bf, (a, bb, c, d, tx, ty) in reversed(_read_frame(az, anim, frame)):
        frames = b["syms"].get(sh)
        if not frames:
            continue
        fr = max((f for f in frames if f[0] <= bf), default=frames[0], key=lambda f: f[0])
        _, vs, nv = fr
        if nv == 0:
            continue
        V = b["verts"][vs:vs + nv]
        at = b["atlas"][int(V[0][5])] if len(b["atlas"]) > 1 else b["atlas"][0]
        W, H = at.size
        us, vv = [v[3] for v in V], [v[4] for v in V]
        crop = at.crop((round(min(us) * W), round((1 - max(vv)) * H), round(max(us) * W), round((1 - min(vv)) * H)))
        x0, x1, y0, y1 = min(v[0] for v in V), max(v[0] for v in V), min(v[1] for v in V), max(v[1] for v in V)
        pieces.append((crop, (x0, y0, x1, y1), (a, bb, c, d, tx, ty)))
    pts = [(a * x + c * y + tx, bb * x + d * y + ty)
           for _, (x0, y0, x1, y1), (a, bb, c, d, tx, ty) in pieces
           for x, y in ((x0, y0), (x1, y0), (x0, y1), (x1, y1))]
    mnx, mny = min(p[0] for p in pts), min(p[1] for p in pts)
    W, H = int(max(p[0] for p in pts) - mnx) + 4, int(max(p[1] for p in pts) - mny) + 4
    can = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for crop, (x0, y0, x1, y1), (a, bb, c, d, tx, ty) in pieces:
        sx, sy = (x1 - x0) / crop.width, (y1 - y0) / crop.height
        M = np.array([[a * sx, c * sy, a * x0 + c * y0 + tx - mnx], [bb * sx, d * sy, bb * x0 + d * y0 + ty - mny], [0, 0, 1]])
        inv = np.linalg.inv(M)
        can.alpha_composite(crop.transform((W, H), Image.AFFINE, tuple(inv[:2].flatten()), resample=Image.BICUBIC))
    return can.crop(can.getbbox())


# --- scene --------------------------------------------------------------------------

def ground(game, name, W, H, squash=0.62, soften=0.45):
    t = ktex_decode(open(f"{game}/levels/textures/{name}.tex", "rb").read())
    t = t.resize((t.width, int(t.height * squash)), Image.LANCZOS)
    g = Image.new("RGBA", (W, H))
    for x in range(0, W, t.width):
        for y in range(0, H, t.height):
            g.paste(t, (x, y))
    a = np.array(g).astype(np.float32)
    a[..., :3] = a[..., :3] * (1 - soften) + a[..., :3].reshape(-1, 3).mean(0) * soften
    return Image.fromarray(a.astype(np.uint8))


def place(can, img, cx, bottom, flip=False):
    if flip:
        img = img.transpose(Image.FLIP_LEFT_RIGHT)
    can.alpha_composite(img, (int(cx - img.width / 2), int(bottom - img.height)))


def ground_shadow(can, cx, cy, rx, ry, alpha=110):
    m = Image.new("L", can.size, 0)
    ImageDraw.Draw(m).ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=alpha)
    s = Image.new("RGBA", can.size, (0, 0, 0, 255))
    s.putalpha(m.filter(ImageFilter.GaussianBlur(12)))
    can.alpha_composite(s)


def light(can, cx, cy, rx, ry, color=(255, 250, 235), inner=0.55, ambient=0.02, peak=1.15):
    """Light pool with a flat core and a firm edge; everything outside is near-black."""
    W, H = can.size
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    t = np.clip((1 - np.sqrt(((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2)) / (1 - inner), 0, 1)
    t = t * t * (3 - 2 * t)
    L = ambient + t[..., None] * (np.array(color, np.float32) / 255 * peak - ambient)
    a = np.array(can).astype(np.float32)
    a[..., :3] = np.clip(a[..., :3] * L, 0, 255)
    return Image.fromarray(a.astype(np.uint8))


def beam(can, rays, cx, bottom, scale, gain=1.9, color=(255, 248, 225)):
    """Additive light shaft; the ray sprite's alpha is its brightness."""
    im = rays.resize((round(rays.width * scale), round(rays.height * scale)), Image.LANCZOS)
    a = np.array(im)[..., 3].astype(np.float32) / 255 * gain
    base = np.array(can).astype(np.float32)
    x0, y0 = int(cx - im.width / 2), int(bottom - im.height)
    H, W = base.shape[:2]
    xs, ys = slice(max(0, x0), min(W, x0 + im.width)), slice(max(0, y0), min(H, y0 + im.height))
    sub = a[ys.start - y0:ys.stop - y0, xs.start - x0:xs.stop - x0]
    base[ys, xs, :3] = np.clip(base[ys, xs, :3] + sub[..., None] * np.array(color) * 0.55, 0, 255)
    return Image.fromarray(base.astype(np.uint8))


def render(game):
    stone = sprite(game, "resurrection_stone", "idle_activate")
    grass = sprite(game, "grass", "idle", build="grass1")
    sapling = sprite(game, "sapling", "idle")
    rays = sprite(game, "lightrays", "idle_loop")

    W = H = 2000
    can = ground(game, "noise_sinkhole", W, H)
    ground_shadow(can, 750, 1070, int(stone.width * 0.48), 60)
    for img, cx, bottom, flip in ((grass, 330, 1060, False), (sapling, 1170, 1050, True), (stone, 750, 1100, False),
                                  (sapling, 400, 1330, False), (grass, 1110, 1340, True)):
        place(can, img, cx, bottom, flip)
    can = light(can, 750, 1050, 640, 380)
    can = beam(can, rays, 750, 1130, 0.46)
    rgb = ImageEnhance.Contrast(ImageEnhance.Color(can.convert("RGB")).enhance(1.25)).enhance(1.1)
    return rgb.convert("RGBA").crop((0, 0, 1500, 1500)).resize((512, 512), Image.LANCZOS)


def rounded(im, radius):
    m = Image.new("L", im.size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, im.width - 1, im.height - 1), radius=radius, fill=255)
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.paste(im, (0, 0), m)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--game", default=DEFAULT_GAME, help="DST data folder")
    ap.add_argument("--png", help="also write a square 512x512 PNG (Workshop preview)")
    args = ap.parse_args()

    scene = render(args.game)
    if args.png:
        scene.convert("RGB").save(args.png)
    icon = rounded(scene, 56).resize((SIZE, SIZE), Image.LANCZOS)
    with open(os.path.join(ROOT, "modicon.tex"), "wb") as f:
        f.write(ktex_encode(icon))
    half = 0.5 / SIZE
    with open(os.path.join(ROOT, "modicon.xml"), "w") as f:
        f.write(f'<Atlas><Texture filename="modicon.tex" /><Elements><Element name="modicon.tex" '
                f'u1="{half}" u2="{1 - half}" v1="{half}" v2="{1 - half}" /></Elements></Atlas>\n')


if __name__ == "__main__":
    main()

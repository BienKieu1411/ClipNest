#!/usr/bin/env python3
"""Render the ClipNest app icon. Usage: python3 -I scripts/make_icon.py

Writes the ten PNG sizes into the AppIcon.appiconset, Images/ClipNest.png (1024 px master)
and Images/AppIcon.icns (used by scripts/build.sh).
"""
import math
import os
import shutil
import subprocess
import tempfile

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SET = os.path.join(ROOT, "HappyCopy/Assets.xcassets/AppIcon.appiconset")
S = 2048            # supersampled canvas (final master is 1024)
K = S / 1024        # scale from 1024-space


def px(v):
    return int(round(v * K))


def squircle_mask(size, n=5.0):
    """Superellipse |x|^n + |y|^n = 1, the macOS-style rounded square."""
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    r = size / 2
    pts = []
    for i in range(720):
        t = 2 * math.pi * i / 720
        c, s = math.cos(t), math.sin(t)
        x = r + r * math.copysign(abs(c) ** (2 / n), c)
        y = r + r * math.copysign(abs(s) ** (2 / n), s)
        pts.append((x, y))
    d.polygon(pts, fill=255)
    return m


def gradient(size, c1, c2):
    g = Image.new("RGB", (size, size))
    px_ = g.load()
    for y in range(size):
        for x in range(size):
            t = (x + y) / (2 * (size - 1))
            px_[x, y] = tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3))
    return g


def rounded(size, radius, fill):
    im = Image.new("RGBA", size, (0, 0, 0, 0))
    ImageDraw.Draw(im).rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], radius=radius, fill=fill)
    return im


def paste_center(base, layer, cx, cy):
    base.alpha_composite(layer, (int(cx - layer.width / 2), int(cy - layer.height / 2)))


def sparkle(size, fill):
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = size / 2
    pts = []
    for i in range(8):
        a = math.pi / 4 * i - math.pi / 2
        r = c if i % 2 == 0 else c * 0.28
        pts.append((c + r * math.cos(a), c + r * math.sin(a)))
    d.polygon(pts, fill=fill)
    return im


def render():
    canvas = Image.new("RGBA", (S, S), (0, 0, 0, 0))

    # Background squircle (824 px in the 1024 grid), indigo -> teal.
    tile = px(824)
    bg = gradient(tile, (67, 56, 202), (20, 184, 166)).convert("RGBA")
    bg.putalpha(squircle_mask(tile))
    # soft top highlight
    hl = Image.new("RGBA", (tile, tile), (0, 0, 0, 0))
    ImageDraw.Draw(hl).ellipse([-tile * 0.2, -tile * 0.75, tile * 1.2, tile * 0.35], fill=(255, 255, 255, 46))
    hl = hl.filter(ImageFilter.GaussianBlur(px(60)))
    hl.putalpha(ImageChops.multiply(hl.getchannel("A"), bg.getchannel("A")))
    bg.alpha_composite(hl)
    # glass rim: bright at the top edge, fading downward
    mask = bg.getchannel("A")
    inner = mask.filter(ImageFilter.MinFilter(px(7) | 1))
    rim = ImageChops.subtract(mask, inner)
    fade = Image.linear_gradient("L").resize((tile, tile))          # black top -> white bottom
    fade = ImageChops.invert(fade).point(lambda v: int(v * 0.85))
    rim_a = ImageChops.multiply(rim, fade)
    rim_layer = Image.new("RGBA", (tile, tile), (255, 255, 255, 0))
    rim_layer.putalpha(rim_a)
    bg.alpha_composite(rim_layer)
    canvas.alpha_composite(bg, ((S - tile) // 2, (S - tile) // 2))

    cx, cy = S / 2, S / 2 + px(14)

    # Back "clip cards": two translucent cards fanned behind the clipboard.
    for angle, alpha, dx, dy in ((-11, 80, -px(96), -px(26)), (11, 125, px(96), -px(10))):
        card = rounded((px(300), px(390)), px(40), (255, 255, 255, alpha)).rotate(angle, expand=True, resample=Image.BICUBIC)
        paste_center(canvas, card, cx + dx, cy + dy)

    # Clipboard shadow.
    board_w, board_h = px(360), px(450)
    shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        [cx - board_w / 2, cy - board_h / 2 + px(22), cx + board_w / 2, cy + board_h / 2 + px(22)],
        radius=px(52), fill=(20, 14, 80, 110))
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(px(22))))

    # Clipboard board.
    board = rounded((board_w, board_h), px(52), (255, 255, 255, 255))
    paste_center(canvas, board, cx, cy)

    # Text lines on the board.
    d = ImageDraw.Draw(canvas)
    left = cx - board_w / 2 + px(52)
    for i, w in enumerate((0.78, 0.78, 0.5)):
        y = cy - board_h / 2 + px(150) + i * px(74)
        d.rounded_rectangle([left, y, left + (board_w - px(104)) * w, y + px(26)], radius=px(13),
                            fill=(99, 102, 241, 255) if i < 2 else (20, 184, 166, 255))

    # Clip at the top.
    clip_w, clip_h = px(170), px(86)
    clip = rounded((clip_w, clip_h), px(30), (49, 46, 129, 255))
    ImageDraw.Draw(clip).ellipse([clip_w / 2 - px(15), clip_h / 2 - px(15), clip_w / 2 + px(15), clip_h / 2 + px(15)],
                                 fill=(165, 180, 252, 255))
    paste_center(canvas, clip, cx, cy - board_h / 2 + px(6))

    # Sparkle, top right of the tile.
    sp = sparkle(px(150), (254, 243, 199, 255))
    pad = px(60)
    glow = Image.new("RGBA", (sp.width + 2 * pad, sp.height + 2 * pad), (0, 0, 0, 0))
    glow.alpha_composite(sp, (pad, pad))
    glow = glow.filter(ImageFilter.GaussianBlur(px(14)))
    spx, spy = cx + px(236), cy - px(262)
    paste_center(canvas, glow, spx, spy)
    paste_center(canvas, sp, spx, spy)
    small = sparkle(px(62), (254, 243, 199, 235))
    paste_center(canvas, small, spx - px(98), spy + px(120))

    return canvas.resize((1024, 1024), Image.LANCZOS)


def main():
    master = render()
    os.makedirs(os.path.join(ROOT, "Images"), exist_ok=True)
    master.save(os.path.join(ROOT, "Images/ClipNest.png"))

    sizes = {"16x16": 16, "32x32": 32, "128x128": 128, "256x256": 256, "512x512": 512}
    names = {}
    for label, base in sizes.items():
        names[f"icon_{label}.png"] = base
        names[f"icon_{label}@2x.png"] = base * 2
    for name, size in names.items():
        master.resize((size, size), Image.LANCZOS).save(os.path.join(SET, name))

    with tempfile.TemporaryDirectory() as tmp:
        iconset = os.path.join(tmp, "AppIcon.iconset")
        os.makedirs(iconset)
        for name in names:
            shutil.copy(os.path.join(SET, name), os.path.join(iconset, name))
        subprocess.run(["iconutil", "-c", "icns", iconset, "-o", os.path.join(ROOT, "Images/AppIcon.icns")], check=True)
    print("icon written")


if __name__ == "__main__":
    main()

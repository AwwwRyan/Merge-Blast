"""Generates Merge Blast's app icon and store graphics from code.

The design echoes the Home screen logo: chunky, tilted number tiles in the
game's colours on the navy background, drawn exactly like in-game tiles
(darker lip, soft shine, Fredoka Bold numbers).

Run from the repo root:   python tool/make_icons.py
Outputs:
  android/app/src/main/res/mipmap-*/ic_launcher.png            legacy icons
  android/app/src/main/res/mipmap-*/ic_launcher_foreground.png adaptive fg
  android/app/src/main/res/mipmap-*/ic_launcher_monochrome.png themed icon
  android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml
  android/app/src/main/res/values/ic_launcher_background.xml
  fastlane/metadata/android/en-US/images/icon.png              512x512
  fastlane/metadata/android/en-US/images/featureGraphic.png    1024x500
Requires Pillow (pip install pillow).
"""
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT = os.path.join(ROOT, 'assets', 'fonts', 'fredoka', 'Fredoka-Variable.ttf')
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')
STORE = os.path.join(ROOT, 'fastlane', 'metadata', 'android', 'en-US', 'images')

BG = (0x14, 0x16, 0x2B)
SURFACE = (0x1F, 0x22, 0x40)
TEXT = (0xF4, 0xF1, 0xFF)
MUTED = (0xA9, 0xA6, 0xC9)
TILE_TEXT = (0x10, 0x12, 0x2A)
ACCENT = (0xFF, 0xC8, 0x57)
TILE = {2: (0x7F, 0xA8, 0xFF), 4: (0x4F, 0xD1, 0xC5), 8: (0x6B, 0xD6, 0x8A),
        16: (0xFF, 0xC8, 0x57), 32: (0xFF, 0x9F, 0x5A), 64: (0xFF, 0x7A, 0x9A)}

# 2x2 icon arrangement: (value, rotation in degrees), like the Home logo.
ICON_TILES = [(2, -6), (4, 4), (8, 3), (16, -5)]


def font(px):
    f = ImageFont.truetype(FONT, int(px))
    f.set_variation_by_axes([700, 100])  # weight 700, width 100
    return f


def mix(c, other, t):
    return tuple(round(a + (b - a) * t) for a, b in zip(c, other))


def tile_image(value, size, mono=False):
    """One tile (with lip, shine and number) on a transparent square."""
    pad = int(size * 0.25)  # room to rotate without clipping
    im = Image.new('RGBA', (size + 2 * pad, size + 2 * pad), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    x0, y0, x1, y1 = pad, pad, pad + size, pad + size
    r = int(size * 0.24)
    lip = int(size * 0.075)
    base = (255, 255, 255) if mono else TILE[value]
    if mono:
        # Themed icons are a single-colour silhouette; numbers are cut out.
        d.rounded_rectangle((x0, y0, x1, y1), r, fill=(255, 255, 255, 255))
    else:
        d.rounded_rectangle((x0, y0, x1, y1), r, fill=mix(base, (0, 0, 0), 0.28) + (255,))
        d.rounded_rectangle((x0, y0, x1, y1 - lip), r, fill=base + (255,))
        shine = Image.new('RGBA', im.size, (0, 0, 0, 0))
        ImageDraw.Draw(shine).rounded_rectangle(
            (x0 + size * 0.13, y0 + size * 0.08, x1 - size * 0.13, y0 + (size - lip) * 0.36),
            int(size * 0.12), fill=(255, 255, 255, 60))
        im = Image.alpha_composite(im, shine)
        d = ImageDraw.Draw(im)
    label = str(value)
    f = font(size * (0.56 if value < 10 else 0.46))
    cx, cy = (x0 + x1) / 2, (y0 + y1 - lip) / 2
    if mono:
        d.text((cx, cy), label, font=f, anchor='mm', fill=(0, 0, 0, 0))
    else:
        d.text((cx, cy), label, font=f, anchor='mm', fill=TILE_TEXT + (255,))
    return im


def tiles_layer(canvas, span, mono=False, shadow=True):
    """2x2 tilted tiles centred on a transparent canvas; [span] = fraction of
    the canvas the group occupies."""
    S = canvas
    layer = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    group = S * span
    gap = group * 0.07
    tile = (group - gap) / 2
    left = (S - group) / 2
    top = (S - group) / 2
    for i, (value, rot) in enumerate(ICON_TILES):
        t = tile_image(value, int(tile), mono=mono).rotate(rot, resample=Image.BICUBIC, expand=False)
        col, row = i % 2, i // 2
        cx = left + col * (tile + gap) + tile / 2
        cy = top + row * (tile + gap) + tile / 2
        if shadow and not mono:
            sh = Image.new('RGBA', t.size, (0, 0, 0, 0))
            sh.putalpha(t.getchannel('A').point(lambda a: int(a * 0.45)))
            sh = sh.filter(ImageFilter.GaussianBlur(tile * 0.05))
            layer.alpha_composite(sh, (int(cx - t.width / 2), int(cy - t.height / 2 + tile * 0.06)))
        layer.alpha_composite(t, (int(cx - t.width / 2), int(cy - t.height / 2)))
    return layer


def background(S, rounded=False):
    bg = Image.new('RGBA', (S, S), BG + (255,))
    glow = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((S * 0.1, S * 0.05, S * 0.9, S * 0.85), fill=SURFACE + (255,))
    bg = Image.alpha_composite(bg, glow.filter(ImageFilter.GaussianBlur(S * 0.12)))
    if rounded:
        mask = Image.new('L', (S, S), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, S - 1, S - 1), int(S * 0.22), fill=255)
        out = Image.new('RGBA', (S, S), (0, 0, 0, 0))
        out.paste(bg, (0, 0), mask)
        return out
    return bg


def save(im, path, size):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.resize((size, size), Image.LANCZOS).save(path, optimize=True)
    print('wrote', os.path.relpath(path, ROOT))


def main():
    M = 1024  # master resolution, downscaled for every output

    # Full-bleed square (Play Store; Google applies its own mask).
    store_icon = Image.alpha_composite(background(M), tiles_layer(M, 0.74))
    os.makedirs(STORE, exist_ok=True)
    store_icon.convert('RGB').resize((512, 512), Image.LANCZOS).save(os.path.join(STORE, 'icon.png'))
    print('wrote fastlane/.../icon.png')

    # Legacy launcher icon: rounded square.
    legacy = Image.alpha_composite(background(M, rounded=True), tiles_layer(M, 0.66))
    # Adaptive icon (Android 8+): 108dp canvas, keep content inside the 66dp
    # safe zone -> 61% of the canvas.
    fg = tiles_layer(M, 0.58)
    mono = tiles_layer(M, 0.58, mono=True, shadow=False)

    densities = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
    for name, k in densities.items():
        folder = os.path.join(RES, f'mipmap-{name}')
        save(legacy, os.path.join(folder, 'ic_launcher.png'), int(48 * k))
        save(fg, os.path.join(folder, 'ic_launcher_foreground.png'), int(108 * k))
        save(mono, os.path.join(folder, 'ic_launcher_monochrome.png'), int(108 * k))

    anydpi = os.path.join(RES, 'mipmap-anydpi-v26')
    os.makedirs(anydpi, exist_ok=True)
    with open(os.path.join(anydpi, 'ic_launcher.xml'), 'w', encoding='utf-8') as f:
        f.write('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
''')
    values = os.path.join(RES, 'values')
    os.makedirs(values, exist_ok=True)
    with open(os.path.join(values, 'ic_launcher_background.xml'), 'w', encoding='utf-8') as f:
        f.write('''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#14162B</color>
</resources>
''')
    print('wrote adaptive icon xml + background colour')

    # Feature graphic 1024x500: logo tiles + wordmark + tagline.
    W, H = 1024, 500
    fgfx = Image.new('RGBA', (W, H), BG + (255,))
    glow = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((W * 0.05, -H * 0.2, W * 0.75, H * 1.2), fill=SURFACE + (255,))
    fgfx = Image.alpha_composite(fgfx, glow.filter(ImageFilter.GaussianBlur(90)))
    logo_vals = [(2, -6), (4, 3), (8, -2), (16, 4), (32, -3), (64, 6)]
    tsize, gap = 104, 14
    gx, gy = 88, (H - (2 * tsize + gap)) // 2
    for i, (v, rot) in enumerate(logo_vals):
        t = tile_image(v, tsize).rotate(rot, resample=Image.BICUBIC)
        col, row = i % 3, i // 3
        cx = gx + col * (tsize + gap) + tsize / 2
        cy = gy + row * (tsize + gap) + tsize / 2
        fgfx.alpha_composite(t, (int(cx - t.width / 2), int(cy - t.height / 2)))
    d = ImageDraw.Draw(fgfx)
    tx = gx + 3 * tsize + 2 * gap + 56
    d.text((tx, H / 2 - 62), 'MERGE', font=font(92), fill=TEXT + (255,), anchor='lm')
    d.text((tx, H / 2 + 26), 'BLAST', font=font(92), fill=TEXT + (255,), anchor='lm')
    small = ImageFont.truetype(FONT, 34)
    small.set_variation_by_axes([500, 100])
    d.text((tx + 4, H / 2 + 104), 'Place. Merge. Clear.', font=small, fill=MUTED + (255,), anchor='lm')
    d.rounded_rectangle((tx, H / 2 + 136, tx + 64, H / 2 + 144), 4, fill=ACCENT + (255,))
    fgfx.convert('RGB').save(os.path.join(STORE, 'featureGraphic.png'))
    print('wrote fastlane/.../featureGraphic.png')


if __name__ == '__main__':
    main()

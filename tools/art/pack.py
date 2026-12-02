#!/usr/bin/env python3
"""
Comet Couriers art packer: Godot photo-booth renders (art/out) -> app resources and store graphics.

  portraits/p_<c>_<o>.png -> res/drawable-nodpi/portrait_<c>_<o>.webp   (256 px, transparent)
  districts/d_<w>.png     -> res/drawable-nodpi/district_<w>.webp      (720 x 400 crop of the run view)
  icon/icon_fg.png        -> adaptive launcher icon (foreground + sunset/comet background + monochrome), splash icon,
                             store/icon_512.png
  feature/home_0.png      -> store/feature_1024x500.png (with the logo)
Run tools/art/booth.sh first (it calls this at the end).
"""
import math
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "art", "out")
RES = os.path.join(ROOT, "app", "src", "main", "res")
STORE = os.path.join(ROOT, "store")
FONT = os.path.join(ROOT, "game", "fonts", "LilitaOne.ttf")


def save_webp(img, path, q=88):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, "WEBP", quality=q, method=6)


def trim(img, pad=8):
    box = img.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    if not box:
        return img
    return img.crop((max(0, box[0] - pad), max(0, box[1] - pad), min(img.width, box[2] + pad), min(img.height, box[3] + pad)))


def gradient(w, h, stops):
    """Vertical gradient from a list of (t, (r,g,b))."""
    img = Image.new("RGB", (w, h))
    px = img.load()
    for y in range(h):
        t = y / max(1, h - 1)
        for i in range(len(stops) - 1):
            t0, c0 = stops[i]
            t1, c1 = stops[i + 1]
            if t0 <= t <= t1:
                u = (t - t0) / max(1e-6, t1 - t0)
                c = tuple(int(c0[k] + (c1[k] - c0[k]) * u) for k in range(3))
                break
        for x in range(w):
            px[x, y] = c
    return img


def icon_background(size):
    bg = gradient(size, size, [(0.0, (255, 196, 92)), (0.45, (255, 122, 47)), (0.8, (229, 72, 122)), (1.0, (108, 70, 190))]).convert("RGBA")
    d = ImageDraw.Draw(bg)
    # soft sun rays
    cx, cy = size * 0.5, size * 0.42
    rays = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rays)
    for k in range(14):
        a0 = k * math.tau / 14
        a1 = a0 + math.tau / 28
        rd.polygon([(cx, cy), (cx + math.cos(a0) * size, cy + math.sin(a0) * size), (cx + math.cos(a1) * size, cy + math.sin(a1) * size)], fill=(255, 255, 255, 28))
    bg = Image.alpha_composite(bg, rays)
    # comet streak across the top-right
    comet = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    cd = ImageDraw.Draw(comet)
    for i in range(60):
        u = i / 59
        x = size * (0.18 + 0.66 * u)
        y = size * (0.30 - 0.18 * u)
        r = size * (0.008 + 0.035 * u)
        cd.ellipse([x - r, y - r, x + r, y + r], fill=(255, 241, 196, int(40 + 200 * u)))
    comet = comet.filter(ImageFilter.GaussianBlur(size * 0.006))
    bg = Image.alpha_composite(bg, comet)
    hx, hy, hr = size * 0.84, size * 0.12, size * 0.05
    d = ImageDraw.Draw(bg)
    d.ellipse([hx - hr, hy - hr, hx + hr, hy + hr], fill=(255, 251, 230, 255))
    # lantern dots along the bottom arc
    for k in range(9):
        u = k / 8
        x = size * (0.08 + 0.84 * u)
        y = size * (0.86 + 0.06 * math.sin(u * math.pi))
        r = size * 0.022
        d.ellipse([x - r, y - r * 1.3, x + r, y + r * 1.3], fill=[(232, 50, 30), (255, 154, 0), (255, 196, 0)][k % 3] + (255,))
    return bg


def launcher_icons():
    fg_src = trim(Image.open(os.path.join(OUT, "icon", "icon_fg.png")).convert("RGBA"))
    sizes = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}
    legacy = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    big = 1024
    bg_big = icon_background(big)
    # foreground: the head inside the 66% safe zone, slightly low
    fg_big = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    target = int(big * 0.62)
    scale = target / max(fg_src.width, fg_src.height)
    head = fg_src.resize((int(fg_src.width * scale), int(fg_src.height * scale)), Image.LANCZOS)
    shadow = Image.new("RGBA", head.size, (0, 0, 0, 0))
    shadow.paste((20, 10, 40, 110), (0, 0), head.getchannel("A"))
    shadow = shadow.filter(ImageFilter.GaussianBlur(big * 0.012))
    ox = (big - head.width) // 2
    oy = (big - head.height) // 2 + int(big * 0.04)
    fg_big.alpha_composite(shadow, (ox, oy + int(big * 0.015)))
    fg_big.alpha_composite(head, (ox, oy))
    mono_big = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    mono_big.paste((255, 255, 255, 255), (0, 0), fg_big.getchannel("A").point(lambda a: 255 if a > 60 else 0))
    for dens, px in sizes.items():
        d = os.path.join(RES, f"mipmap-{dens}")
        save_webp(fg_big.resize((px, px), Image.LANCZOS), os.path.join(d, "ic_launcher_foreground.webp"))
        save_webp(bg_big.convert("RGB").resize((px, px), Image.LANCZOS), os.path.join(d, "ic_launcher_background.webp"))
        save_webp(mono_big.resize((px, px), Image.LANCZOS), os.path.join(d, "ic_launcher_monochrome.webp"))
        full = Image.alpha_composite(bg_big, fg_big)
        lp = legacy[dens]
        sq = full.resize((lp, lp), Image.LANCZOS)
        mask = Image.new("L", (lp, lp), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, lp - 1, lp - 1], radius=int(lp * 0.22), fill=255)
        sq.putalpha(mask)
        save_webp(sq, os.path.join(d, "ic_launcher.webp"))
        rmask = Image.new("L", (lp, lp), 0)
        ImageDraw.Draw(rmask).ellipse([0, 0, lp - 1, lp - 1], fill=255)
        rd = full.resize((lp, lp), Image.LANCZOS)
        rd.putalpha(rmask)
        save_webp(rd, os.path.join(d, "ic_launcher_round.webp"))
    # remove the template's vector launcher drawables
    for f in ["ic_launcher_foreground.xml", "ic_launcher_background.xml"]:
        p = os.path.join(RES, "drawable", f)
        if os.path.exists(p):
            os.remove(p)
    for dens in sizes:
        for ext in ("png",):
            for n in ("ic_launcher", "ic_launcher_round"):
                p = os.path.join(RES, f"mipmap-{dens}", f"{n}.{ext}")
                if os.path.exists(p):
                    os.remove(p)
    anydpi = os.path.join(RES, "mipmap-anydpi-v26")
    os.makedirs(anydpi, exist_ok=True)
    xml = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />
</adaptive-icon>
"""
    for n in ("ic_launcher.xml", "ic_launcher_round.xml"):
        with open(os.path.join(anydpi, n), "w") as f:
            f.write(xml)
    # Android 12+ splash icon: the head on a circle of the sunset (shown inside a 192 dp mask)
    sp = 576
    splash = Image.new("RGBA", (sp, sp), (0, 0, 0, 0))
    disc = icon_background(sp)
    m = Image.new("L", (sp, sp), 0)
    ImageDraw.Draw(m).ellipse([sp * 0.17, sp * 0.17, sp * 0.83, sp * 0.83], fill=255)
    splash.paste(disc, (0, 0), m)
    h2 = head.resize((int(sp * 0.5), int(sp * 0.5 * head.height / head.width)), Image.LANCZOS)
    splash.alpha_composite(h2, ((sp - h2.width) // 2, (sp - h2.height) // 2 + int(sp * 0.03)))
    save_webp(splash, os.path.join(RES, "drawable-nodpi", "ic_splash.webp"))
    # store icon 512
    os.makedirs(STORE, exist_ok=True)
    Image.alpha_composite(bg_big, fg_big).resize((512, 512), Image.LANCZOS).convert("RGB").save(os.path.join(STORE, "icon_512.png"))
    print("icons: done")


def portraits():
    n = 0
    for f in sorted(os.listdir(os.path.join(OUT, "portraits"))):
        if not f.endswith(".png"):
            continue
        img = Image.open(os.path.join(OUT, "portraits", f)).convert("RGBA")
        img = img.resize((256, 256), Image.LANCZOS)
        save_webp(img, os.path.join(RES, "drawable-nodpi", "portrait_" + f[2:-4] + ".webp"))
        n += 1
    print(f"portraits: {n}")


def districts():
    for w in range(6):
        p = os.path.join(OUT, "districts", f"d_{w}.png")
        if not os.path.exists(p):
            continue
        img = Image.open(p).convert("RGB")
        top = int(img.height * 0.08)
        crop = img.crop((0, top, img.width, top + int(img.width * 0.62)))
        save_webp(crop.resize((720, int(720 * 0.62)), Image.LANCZOS), os.path.join(RES, "drawable-nodpi", f"district_{w}.webp"), 84)
    print("districts: done")


def feature():
    p = os.path.join(OUT, "districts", "d_0.png")
    if not os.path.exists(p):
        return
    src = Image.open(p).convert("RGB")
    W, H = 1024, 500
    scale = W / src.width
    s2 = src.resize((W, int(src.height * scale)), Image.LANCZOS)
    top = int(s2.height * 0.12)
    fg = s2.crop((0, top, W, top + H)).convert("RGBA")
    shade = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shade)
    for x in range(W):
        a = int(170 * max(0.0, 1.0 - x / (W * 0.62)))
        sd.line([(x, 0), (x, H)], fill=(18, 14, 52, a))
    fg = Image.alpha_composite(fg, shade)
    d = ImageDraw.Draw(fg)
    f1 = ImageFont.truetype(FONT, 118)
    f2 = ImageFont.truetype(FONT, 72)
    f3 = ImageFont.truetype(FONT, 34)
    for text, font, y, fill in [("COMET", f1, 70, (255, 170, 60)), ("COURIERS", f2, 190, (80, 230, 220))]:
        d.text((52, y), text, font=font, fill=fill, stroke_width=10, stroke_fill=(26, 20, 56))
    d.text((56, 300), "Run the Monsoon Market!", font=f3, fill=(255, 240, 210), stroke_width=5, stroke_fill=(26, 20, 56))
    if os.path.exists(os.path.join(OUT, "icon", "icon_body.png")):
        body = trim(Image.open(os.path.join(OUT, "icon", "icon_body.png")).convert("RGBA"))
        bh = int(H * 0.9)
        body = body.resize((int(body.width * bh / body.height), bh), Image.LANCZOS)
        fg.alpha_composite(body, (W - body.width - 40, H - bh))
    fg.convert("RGB").save(os.path.join(STORE, "feature_1024x500.png"))
    print("feature: done")


if __name__ == "__main__":
    launcher_icons()
    portraits()
    districts()
    feature()

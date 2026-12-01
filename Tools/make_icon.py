"""Generate the TVGuard tvOS brand assets (layered app icons + top shelf images)."""
import json, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = sys.argv[1]  # path to App/Assets.xcassets
SS = 4  # supersampling factor

TOP, BOTTOM = (44, 140, 255), (0, 56, 184)
LOCK = (10, 96, 224)

def gradient(w, h):
    img = Image.new("RGB", (w, h))
    px = img.load()
    for y in range(h):
        for x in range(w):
            t = min(1, max(0, (0.65 * y / h + 0.35 * x / w)))
            px[x, y] = tuple(int(a + (b - a) * t) for a, b in zip(TOP, BOTTOM))
    # soft highlight in the upper-left
    glow = Image.new("L", (w, h), 0)
    ImageDraw.Draw(glow).ellipse((-w * 0.2, -h * 0.6, w * 0.7, h * 0.6), fill=70)
    glow = glow.filter(ImageFilter.GaussianBlur(min(w, h) * 0.15))
    img.paste(Image.new("RGB", (w, h), (255, 255, 255)), (0, 0), glow)
    return img

def cubic(p0, p1, p2, p3, n=40):
    return [tuple((1-t)**3*a + 3*(1-t)**2*t*b + 3*(1-t)*t**2*c + t**3*d for a, b, c, d in zip(p0, p1, p2, p3))
            for t in (i / n for i in range(n + 1))]

def shield_points():
    # SVG: M12 2 L4 5 v6 c0 5 3.4 9.4 8 11 c4.6-1.6 8-6 8-11 V5 z  (24x24 box)
    pts = [(12, 2), (4, 5), (4, 11)]
    pts += cubic((4, 11), (4, 16), (7.4, 20.4), (12, 22))[1:]
    pts += cubic((12, 22), (16.6, 20.4), (20, 16), (20, 11))[1:]
    pts += [(20, 5)]
    return pts

def place(pts, cx, cy, size):
    s = size / 20.0  # shield spans y 2..22 → 20 units
    return [(cx + (x - 12) * s, cy + (y - 12) * s) for x, y in pts]

def shield_layer(w, h, cx, cy, size):
    W, H = w * SS, h * SS
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    pts = place(shield_points(), cx * SS, cy * SS, size * SS)
    # shadow
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(sh).polygon([(x, y + size * SS * 0.04) for x, y in pts], fill=(0, 20, 80, 110))
    sh = sh.filter(ImageFilter.GaussianBlur(size * SS * 0.05))
    img.alpha_composite(sh)
    ImageDraw.Draw(img).polygon(pts, fill=(255, 255, 255, 255))
    return img.resize((w, h), Image.LANCZOS)

def lock_layer(w, h, cx, cy, size):
    W, H = w * SS, h * SS
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    s = size * SS / 20.0
    X = lambda x: cx * SS + (x - 12) * s
    Y = lambda y: cy * SS + (y - 12) * s
    lw = max(2, int(1.35 * s))
    d.arc((X(9.4), Y(6.6), X(14.6), Y(11.8)), 180, 360, fill=LOCK, width=lw)
    d.rectangle((X(9.4), Y(9.2), X(9.4) + lw, Y(11.6)), fill=LOCK)
    d.rectangle((X(14.6) - lw, Y(9.2), X(14.6), Y(11.6)), fill=LOCK)
    d.rounded_rectangle((X(8.6), Y(11.2), X(15.4), Y(16.6)), radius=1.2 * s, fill=LOCK)
    d.ellipse((X(11.35), Y(13.0), X(12.65), Y(14.3)), fill=(255, 255, 255, 255))
    return img.resize((w, h), Image.LANCZOS)

def write_json(path, obj):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        json.dump(obj, f, indent=2)

INFO = {"info": {"author": "xcode", "version": 1}}

def imagestack(name, w, h, scales):
    root = os.path.join(BRAND, name + ".imagestack")
    layers = [("Front", lock_layer), ("Middle", shield_layer), ("Back", None)]
    write_json(os.path.join(root, "Contents.json"),
               {**INFO, "layers": [{"filename": f"{n}.imagestacklayer"} for n, _ in layers]})
    for lname, fn in layers:
        lroot = os.path.join(root, lname + ".imagestacklayer")
        write_json(os.path.join(lroot, "Contents.json"), INFO)
        images = []
        for sc in scales:
            W, H = w * sc, h * sc
            img = gradient(W, H) if fn is None else fn(W, H, W / 2, H / 2, H * 0.62)
            fname = f"{lname.lower()}@{sc}x.png"
            os.makedirs(os.path.join(lroot, "Content.imageset"), exist_ok=True)
            img.save(os.path.join(lroot, "Content.imageset", fname))
            images.append({"filename": fname, "idiom": "tv", "scale": f"{sc}x"})
        write_json(os.path.join(lroot, "Content.imageset", "Contents.json"), {**INFO, "images": images})

def top_shelf(name, w, h):
    root = os.path.join(BRAND, name + ".imageset")
    images = []
    for sc in (1, 2):
        W, H = w * sc, h * sc
        img = gradient(W, H).convert("RGBA")
        size = H * 0.5
        font = ImageFont.truetype("/System/Library/Fonts/HelveticaNeue.ttc", int(H * 0.2), index=1)
        text_w = ImageDraw.Draw(img).textlength("TVGuard", font=font)
        gap = size * 0.3
        group = size * 0.8 + gap + text_w
        cx = (W - group) / 2 + size * 0.4
        img.alpha_composite(shield_layer(W, H, cx, H / 2, size))
        img.alpha_composite(lock_layer(W, H, cx, H / 2, size))
        d = ImageDraw.Draw(img)
        d.text((cx + size * 0.4 + gap, H / 2), "TVGuard", font=font, fill="white", anchor="lm")
        fname = f"{name.lower().replace(' ', '-')}@{sc}x.png"
        img.convert("RGB").save(os.path.join(root, fname)) if os.makedirs(root, exist_ok=True) is None else None
        images.append({"filename": fname, "idiom": "tv", "scale": f"{sc}x"})
    write_json(os.path.join(root, "Contents.json"), {**INFO, "images": images})

BRAND = os.path.join(OUT, "App Icon & Top Shelf Image.brandassets")
write_json(os.path.join(OUT, "Contents.json"), INFO)
imagestack("App Icon", 400, 240, (1, 2))
imagestack("App Icon - App Store", 1280, 768, (1,))
top_shelf("Top Shelf Image", 1920, 720)
top_shelf("Top Shelf Image Wide", 2320, 720)
write_json(os.path.join(BRAND, "Contents.json"), {**INFO, "assets": [
    {"filename": "App Icon - App Store.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "1280x768"},
    {"filename": "App Icon.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "400x240"},
    {"filename": "Top Shelf Image Wide.imageset", "idiom": "tv", "role": "top-shelf-image-wide", "size": "2320x720"},
    {"filename": "Top Shelf Image.imageset", "idiom": "tv", "role": "top-shelf-image", "size": "1920x720"},
]})
print("done")

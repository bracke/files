"""Write a folder of sample files for checking the launcher and files by eye."""
import gzip, io, os, shutil, subprocess, sys
from PIL import Image, ImageDraw, ImageFont, ImageOps

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
made = []

def path(*parts):
    p = os.path.join(OUT, *parts)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    made.append(os.path.relpath(p, OUT))
    return p

def font(size):
    for f in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
              "/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf"):
        if os.path.exists(f):
            return ImageFont.truetype(f, size)
    return ImageFont.load_default()

def scene(w=640, h=480, label="", alpha=False):
    """A picture whose orientation is obvious: sky on top, ground below, an arrow up."""
    img = Image.new("RGBA" if alpha else "RGB", (w, h), (0, 0, 0, 0) if alpha else (255, 255, 255))
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / h
        if t < 0.62:
            c = (int(90 + 100 * t), int(160 + 60 * t), 255)
        else:
            c = (60, int(150 - 60 * (t - 0.62)), 50)
        if alpha:
            c = c + (int(255 * min(1.0, 0.25 + 1.2 * abs(0.5 - t) + 0.4)),)
        d.line([(0, y), (w, y)], fill=c)
    d.ellipse([w - 150, 30, w - 60, 120], fill=(255, 220, 40))
    cx = w // 2
    d.polygon([(cx, 40), (cx - 70, 150), (cx - 25, 150), (cx - 25, 300), (cx + 25, 300), (cx + 25, 150),
               (cx + 70, 150)], fill=(200, 30, 30), outline=(0, 0, 0))
    d.text((24, 20), "TOP", fill=(0, 0, 0), font=font(40))
    d.text((24, h - 70), label or "bottom", fill=(255, 255, 255), font=font(34))
    return img

# --- Phone photos: EXIF orientation 1-8, all of which must show the arrow pointing up.
store = {1: None, 2: Image.Transpose.FLIP_LEFT_RIGHT, 3: Image.Transpose.ROTATE_180,
         4: Image.Transpose.FLIP_TOP_BOTTOM, 5: Image.Transpose.TRANSPOSE, 6: Image.Transpose.ROTATE_90,
         7: Image.Transpose.TRANSVERSE, 8: Image.Transpose.ROTATE_270}
for n, op in store.items():
    upright = scene(label=f"EXIF orientation {n}")
    stored = upright if op is None else upright.transpose(op)
    exif = Image.Exif()
    exif[0x0112] = n
    p = path("photos-orientation", f"orientation-{n}.jpg")
    stored.save(p, quality=90, exif=exif.tobytes())
    back = ImageOps.exif_transpose(Image.open(p)).convert("RGB")
    assert back.size == upright.size, (n, back.size)
for n in (6, 8):
    upright = scene(label=f"TIFF orientation {n}")
    p = path("photos-orientation", f"tiff-orientation-{n}.tif")
    upright.transpose(store[n]).save(p, compression="tiff_lzw", tiffinfo={274: n})

# --- JPEG variants.
base = scene(label="JPEG")
base.save(path("jpeg", "baseline-420.jpg"), quality=90)
base.save(path("jpeg", "baseline-444.jpg"), quality=95, subsampling=0)
base.save(path("jpeg", "progressive.jpg"), quality=90, progressive=True)
base.convert("L").save(path("jpeg", "greyscale.jpg"), quality=90)
base.convert("CMYK").save(path("jpeg", "cmyk.jpg"), quality=90)
big = scene(4000, 3000, "JPEG 4000x3000 (12 MP)")
big.save(path("jpeg", "large-12mp.jpg"), quality=88)
big.save(path("jpeg", "large-12mp-progressive.jpg"), quality=88, progressive=True)

# --- PNG variants.
scene(label="PNG RGB").save(path("png", "rgb.png"))
scene(label="PNG RGBA", alpha=True).save(path("png", "rgba-transparent.png"))
scene(label="PNG palette").quantize(64).save(path("png", "palette-64.png"))
scene(label="PNG grey").convert("L").save(path("png", "greyscale.png"))
g16 = scene(label="PNG 16-bit grey").convert("L").convert("I").point(lambda v: v * 257).convert("I;16")
g16.save(path("png", "greyscale-16bit.png"))

# --- GIF: still and animated.
scene(label="GIF").quantize(128).save(path("gif", "still.gif"))
frames = []
for i in range(12):
    f = scene(240, 180, f"frame {i + 1}/12").rotate(i * 30, fillcolor=(255, 255, 255)).quantize(64)
    frames.append(f)
frames[0].save(path("gif", "animated.gif"), save_all=True, append_images=frames[1:], duration=120, loop=0)

# --- WebP: lossy, lossless, alpha, animated.
scene(label="WebP lossy").save(path("webp", "lossy.webp"), quality=80)
scene(label="WebP lossless").save(path("webp", "lossless.webp"), lossless=True)
scene(label="WebP alpha", alpha=True).save(path("webp", "lossy-alpha.webp"), quality=80)
scene(label="WebP lossless alpha", alpha=True).save(path("webp", "lossless-alpha.webp"), lossless=True)
anim = [scene(240, 180, f"WebP {i + 1}/8").rotate(i * 45, fillcolor=(255, 255, 255)) for i in range(8)]
anim[0].save(path("webp", "animated.webp"), save_all=True, append_images=anim[1:], duration=150, loop=0)

# --- TIFF: compressions, alpha, multi-page, JPEG-in-TIFF, BigTIFF.
t = scene(label="TIFF")
t.save(path("tiff", "uncompressed.tif"))
t.save(path("tiff", "lzw.tif"), compression="tiff_lzw")
t.save(path("tiff", "deflate.tif"), compression="tiff_adobe_deflate")
t.save(path("tiff", "packbits.tif"), compression="packbits")
t.save(path("tiff", "jpeg-in-tiff.tif"), compression="jpeg", quality=90)
scene(label="TIFF RGBA", alpha=True).save(path("tiff", "rgba-lzw.tif"), compression="tiff_lzw")
t.convert("L").save(path("tiff", "greyscale.tif"), compression="tiff_lzw")
t.convert("1").save(path("tiff", "bilevel-g4.tif"), compression="group4")
pages = [scene(label=f"TIFF page {i + 1}/3") for i in range(3)]
pages[0].save(path("tiff", "multipage.tif"), save_all=True, append_images=pages[1:], compression="tiff_lzw")

def magick(args, *rel):
    p = path(*rel)
    r = subprocess.run(["magick", *args, p], capture_output=True, text=True)
    if r.returncode != 0 or not os.path.exists(p):
        made.remove(os.path.relpath(p, OUT))
        print("skipped", rel[-1], r.stderr.strip()[:200])

src = os.path.join(OUT, "tiff", "uncompressed.tif")
bt = path("tiff", "bigtiff.tif")
subprocess.run(["magick", src, "-compress", "LZW", "TIFF64:" + bt], check=True)
il = path("png", "interlaced.png")
subprocess.run(["magick", os.path.join(OUT, "png", "rgb.png"), "-interlace", "PNG", il], check=True)
magick([os.path.join(OUT, "jpeg", "baseline-420.jpg"), "-define", "jpeg:arithmetic-coding=true"],
       "jpeg", "arithmetic.jpg")
magick([os.path.join(OUT, "jpeg", "baseline-420.jpg"), "-define", "jpeg:arithmetic-coding=true",
        "-interlace", "JPEG"], "jpeg", "arithmetic-progressive.jpg")

# --- BMP, ICO, PNM, XPM.
scene(label="BMP 24-bit").save(path("other", "rgb24.bmp"))
scene(label="BMP 8-bit").quantize(256).save(path("other", "palette8.bmp"))
scene(256, 256, "ICO", alpha=True).save(path("other", "icon.ico"), sizes=[(16, 16), (32, 32), (48, 48), (256, 256)])
scene(label="PPM").save(path("other", "colour.ppm"))
scene(label="PGM").convert("L").save(path("other", "grey.pgm"))
scene(label="PBM").convert("1").save(path("other", "bilevel.pbm"))
magick([os.path.join(OUT, "png", "palette-64.png"), "-resize", "160x120"], "other", "palette.xpm")

# --- SVG.
SVG = {
"gradients-strokes.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 64 64">
 <defs>
  <linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#6fb8ff"/><stop offset="1" stop-color="#1c5fb8"/></linearGradient>
  <radialGradient id="r" cx=".35" cy=".3" r=".7"><stop offset="0" stop-color="#fff" stop-opacity=".9"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>
 </defs>
 <rect x="6" y="10" width="52" height="44" rx="6" fill="url(#g)" stroke="#0b3470" stroke-width="2"/>
 <rect x="6" y="10" width="52" height="44" rx="6" fill="url(#r)"/>
 <path d="M14 44 L26 28 L34 38 L40 30 L50 44 Z" fill="#2e8b3e" stroke="#164d20" stroke-linejoin="round"/>
 <circle cx="44" cy="22" r="5" fill="#ffd23c"/>
 <path d="M12 16 h40" stroke="#fff" stroke-width="1.5" stroke-dasharray="3 2" stroke-linecap="round"/>
</svg>""",
"text-scripts.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="640" height="420">
 <rect width="100%" height="100%" fill="#fff"/>
 <g font-family="sans-serif" font-size="30">
  <text x="20" y="50">Latin: Größe, Ærø, naïve café</text>
  <text x="620" y="105" direction="rtl" text-anchor="start">العربية: مرحبا بالعالم</text>
  <text x="620" y="160" direction="rtl" text-anchor="start">עברית: שלום עולם</text>
  <text x="20" y="215">中文 日本語 한국어</text>
  <text x="20" y="270">Accents: e&#x301; a&#x323;&#x302; n&#x303;</text>
  <text x="20" y="325" font-family="serif" style="font-variant-ligatures: common-ligatures">Ligatures: office, affine, flow</text>
  <text x="20" y="380">Mixed: price 42 ₪ — مرحبا (world) עולם</text>
 </g>
</svg>""",
"text-otf-fonts.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="640" height="260">
 <rect width="100%" height="100%" fill="#fffbe8"/>
 <text x="20" y="60" font-family="C059" font-size="40">C059 (CFF .otf) Roman</text>
 <text x="20" y="120" font-family="Nimbus Sans" font-size="40">Nimbus Sans (.otf)</text>
 <text x="20" y="180" font-family="P052" font-style="italic" font-size="40">P052 Italic (.otf)</text>
 <text x="20" y="235" font-family="Noto Sans CJK JP" font-size="36">Noto Sans CJK 日本語 (.ttc)</text>
</svg>""",
"filters.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="640" height="360">
 <defs>
  <filter id="blur"><feGaussianBlur stdDeviation="6"/></filter>
  <filter id="shadow"><feDropShadow dx="6" dy="6" stdDeviation="4" flood-color="#000" flood-opacity=".5"/></filter>
  <filter id="noise"><feTurbulence type="fractalNoise" baseFrequency=".03" numOctaves="4"/></filter>
  <filter id="light"><feTurbulence baseFrequency=".05" numOctaves="2" result="t"/>
   <feDiffuseLighting in="t" surfaceScale="3" lighting-color="#ffe0b0"><feDistantLight azimuth="45" elevation="50"/></feDiffuseLighting></filter>
  <filter id="warp"><feTurbulence baseFrequency=".04" result="t"/><feDisplacementMap in="SourceGraphic" in2="t" scale="18"/></filter>
 </defs>
 <rect width="100%" height="100%" fill="#eef"/>
 <circle cx="90" cy="90" r="60" fill="#c33" filter="url(#blur)"/>
 <rect x="190" y="40" width="110" height="100" rx="10" fill="#39c" filter="url(#shadow)"/>
 <rect x="340" y="30" width="270" height="130" filter="url(#noise)"/>
 <rect x="30" y="200" width="270" height="130" filter="url(#light)"/>
 <text x="340" y="280" font-family="sans-serif" font-size="56" font-weight="bold" fill="#264" filter="url(#warp)">Warped</text>
</svg>""",
"patterns-markers.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="480" height="300">
 <defs>
  <pattern id="p" width="20" height="20" patternUnits="userSpaceOnUse"><rect width="10" height="10" fill="#f90"/><rect x="10" y="10" width="10" height="10" fill="#09f"/></pattern>
  <marker id="arrow" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="8" markerHeight="8" orient="auto-start-reverse"><path d="M0 0 L10 5 L0 10 z" fill="#333"/></marker>
  <clipPath id="c"><circle cx="120" cy="150" r="100"/></clipPath>
  <mask id="m"><linearGradient id="mg"><stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#000"/></linearGradient><rect x="260" y="40" width="200" height="220" fill="url(#mg)"/></mask>
 </defs>
 <rect width="100%" height="100%" fill="#fff"/>
 <rect x="20" y="50" width="200" height="200" fill="url(#p)" clip-path="url(#c)"/>
 <rect x="260" y="40" width="200" height="220" fill="#7a3" mask="url(#m)"/>
 <polyline points="40,280 140,230 240,270 340,220 440,260" fill="none" stroke="#333" stroke-width="3" marker-start="url(#arrow)" marker-end="url(#arrow)"/>
</svg>""",
}
for name, text in SVG.items():
    with open(path("svg", name), "w", encoding="utf-8") as f:
        f.write(text)
with gzip.open(path("svg", "compressed.svgz"), "wb") as f:
    f.write(SVG["gradients-strokes.svg"].encode())

# --- Fonts.
for src_font in ("/usr/share/fonts/opentype/urw-base35/C059-Roman.otf",
                 "/usr/share/fonts/opentype/urw-base35/NimbusSans-Regular.otf"):
    if os.path.exists(src_font):
        shutil.copy(src_font, path("fonts", os.path.basename(src_font)))

# --- Colour emoji in names and text.
scene(320, 240, "emoji name").save(path("emoji", "🎉 party.png"))
scene(320, 240, "emoji name").save(path("emoji", "📷 Foto vom Strand 🏖️.jpg"), quality=85)
scene(320, 240, "emoji name").save(path("emoji", "👨‍👩‍👧 family (ZWJ sequence).webp"), quality=80)
with open(path("emoji", "emoji text 😀.txt"), "w", encoding="utf-8") as f:
    f.write("Colour emoji: 😀 😂 🥳 👍🏽 ❤️ 🇩🇰 🇩🇪 👨‍👩‍👧 🏳️‍🌈\nFlags, skin tones and ZWJ sequences.\n")

# --- Damaged files: must show an error or a generic icon, never crash or hang.
good = {"png": os.path.join(OUT, "png", "rgb.png"), "jpg": os.path.join(OUT, "jpeg", "baseline-420.jpg"),
        "webp": os.path.join(OUT, "webp", "lossy.webp"), "tif": os.path.join(OUT, "tiff", "lzw.tif"),
        "gif": os.path.join(OUT, "gif", "still.gif")}
for ext, src_file in good.items():
    data = open(src_file, "rb").read()
    open(path("damaged", f"truncated.{ext}"), "wb").write(data[: len(data) // 3])
    flipped = bytearray(data)
    for i in range(64, len(flipped), 997):
        flipped[i] ^= 0x5A
    open(path("damaged", f"bit-flipped.{ext}"), "wb").write(bytes(flipped))
open(path("damaged", "not-really-a.png"), "wb").write(b"this is plain text, not a PNG\n")
open(path("damaged", "empty.jpg"), "wb").close()
open(path("damaged", "billion-laughs.svg"), "w").write(
    '<?xml version="1.0"?><!DOCTYPE svg [<!ENTITY a "aaaaaaaaaa"><!ENTITY b "&a;&a;&a;&a;&a;&a;&a;&a;&a;&a;">'
    '<!ENTITY c "&b;&b;&b;&b;&b;&b;&b;&b;&b;&b;"><!ENTITY d "&c;&c;&c;&c;&c;&c;&c;&c;&c;&c;">]>'
    '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100"><text y="50">&d;&d;&d;&d;</text></svg>')

print(len(made), "files")

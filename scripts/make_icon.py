#!/usr/bin/env python3
"""Generate Resources/AppIcon.icns for HarmonyDeck (requires Pillow)."""

from pathlib import Path
import subprocess
import tempfile

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
RESOURCES = ROOT / "Resources"
RESOURCES.mkdir(exist_ok=True)

SIZE = 1024
BG_TOP = (9, 12, 17, 255)
BG_BOTTOM = (16, 24, 32, 255)
GREEN = (74, 222, 128, 255)
CYAN = (34, 211, 238, 255)
INK = (7, 18, 11, 255)

canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))

# Vertical background gradient.
gradient = Image.new("RGBA", (SIZE, SIZE))
top = Image.new("RGBA", (SIZE, SIZE), BG_TOP)
bottom = Image.new("RGBA", (SIZE, SIZE), BG_BOTTOM)
mask = Image.new("L", (SIZE, SIZE))
mask_data = []
for y in range(SIZE):
    value = int(255 * (y / (SIZE - 1)))
    mask_data.extend([value] * SIZE)
mask.putdata(mask_data)
gradient = Image.composite(bottom, top, mask)

# Rounded square mask.
shape = Image.new("L", (SIZE, SIZE), 0)
ImageDraw.Draw(shape).rounded_rectangle([40, 40, SIZE - 40, SIZE - 40], radius=218, fill=255)
canvas.paste(gradient, (0, 0), shape)

# Soft accent glow behind the phone.
glow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
gdraw = ImageDraw.Draw(glow)
gdraw.ellipse([230, 280, 800, 850], fill=(74, 222, 128, 58))
glow = glow.filter(ImageFilter.GaussianBlur(120))
canvas.alpha_composite(glow, (0, 0))

draw = ImageDraw.Draw(canvas)

# Phone body.
phone = [322, 186, 702, 838]
draw.rounded_rectangle(phone, radius=118, fill=(4, 8, 10, 255), outline=(255, 255, 255, 34), width=4)
draw.rounded_rectangle([346, 210, 678, 814], radius=96, outline=(74, 222, 128, 235), width=13)
draw.rounded_rectangle([346, 210, 678, 814], radius=96, outline=(34, 211, 238, 70), width=3)

# Camera dot.
draw.ellipse([492, 236, 532, 276], fill=(8, 14, 18, 255), outline=(74, 222, 128, 110), width=3)
draw.ellipse([505, 249, 519, 263], fill=(34, 211, 238, 200))

# Geometric H monogram.
bar = 44
left_x, right_x = 418, 562
top_y, bottom_y = 380, 650
mid_y = (top_y + bottom_y) // 2
draw.rounded_rectangle([left_x, top_y, left_x + bar, bottom_y], radius=20, fill=GREEN)
draw.rounded_rectangle([right_x - bar, top_y, right_x, bottom_y], radius=20, fill=CYAN)
draw.rounded_rectangle([left_x + 8, mid_y - 22, right_x - 8, mid_y + 22], radius=14, fill=(160, 250, 210, 255))

# Bottom signal bars.
for index, height in enumerate([16, 26, 38, 52]):
    x = 454 + index * 32
    draw.rounded_rectangle([x, 742 - height, x + 18, 742], radius=8, fill=(255, 255, 255, 120))

# Inner hairline.
inner = Image.new("L", (SIZE, SIZE), 0)
ImageDraw.Draw(inner).rounded_rectangle([40, 40, SIZE - 40, SIZE - 40], radius=218, outline=255, width=3)
line = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 0))
line.putalpha(inner.point(lambda v: int(v * 0.16)))
canvas.alpha_composite(line, (0, 0))

# Trim to the rounded shape so the icon has transparent corners.
final = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
final.paste(canvas, (0, 0), shape)

final.save(RESOURCES / "AppIcon-1024.png")

with tempfile.TemporaryDirectory() as tmp:
    iconset = Path(tmp) / "AppIcon.iconset"
    iconset.mkdir()
    sizes = {
        "icon_16x16.png": 16,
        "icon_16x16@2x.png": 32,
        "icon_32x32.png": 32,
        "icon_32x32@2x.png": 64,
        "icon_128x128.png": 128,
        "icon_128x128@2x.png": 256,
        "icon_256x256.png": 256,
        "icon_256x256@2x.png": 512,
        "icon_512x512.png": 512,
        "icon_512x512@2x.png": 1024,
    }
    for name, size in sizes.items():
        final.resize((size, size), Image.LANCZOS).save(iconset / name)
    subprocess.run(["iconutil", "-c", "icns", str(iconset), "-o", str(RESOURCES / "AppIcon.icns")], check=True)

print("Wrote", RESOURCES / "AppIcon.icns")

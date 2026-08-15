#!/usr/bin/env python3
"""Generate GPX Editör app icons: GPS pin + route + edit pencil.

Requires: pip install pillow

Outputs:
  assets/icon/app_icon.png
  assets/icon/app_icon_maskable.png
  web/icons/Icon-{192,512}.png
  web/icons/Icon-maskable-{192,512}.png
  web/favicon.png
  android/.../mipmap-*/ic_launcher.png
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
SIZE = 1024
TEAL = (0, 121, 107, 255)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def make_icon(*, maskable: bool) -> Image.Image:
    top = (0, 77, 64, 255)
    mid = (0, 121, 107, 255)
    bot = (0, 150, 136, 255)

    grad = Image.new("RGBA", (SIZE, SIZE))
    gdraw = ImageDraw.Draw(grad)
    for y in range(SIZE):
        t = y / (SIZE - 1)
        color = lerp(top, mid, t / 0.55) if t < 0.55 else lerp(mid, bot, (t - 0.55) / 0.45)
        gdraw.line([(0, y), (SIZE, y)], fill=color)

    if maskable:
        img = grad
    else:
        img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        mask = Image.new("L", (SIZE, SIZE), 0)
        ImageDraw.Draw(mask).rounded_rectangle(
            [0, 0, SIZE - 1, SIZE - 1], radius=228, fill=255
        )
        img = Image.composite(grad, img, mask)

    highlight = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    hd = ImageDraw.Draw(highlight)
    for i in range(180):
        a = int(28 * (1 - i / 180))
        hd.ellipse([-200, -260 + i, SIZE + 200, 420 + i], outline=(255, 255, 255, a))
    img = Image.alpha_composite(img, highlight)

    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)

    cx, cy = 470, 400
    pin_r = 150

    # GPS route behind the pin
    track = [
        (95, 640),
        (180, 575),
        (270, 610),
        (360, 520),
        (455, 555),
        (560, 455),
        (660, 500),
        (760, 410),
        (860, 455),
        (940, 380),
    ]
    for width, alpha in [(22, 35), (12, 110), (7, 230)]:
        draw.line(track, fill=(255, 255, 255, alpha), width=width, joint="curve")
    for i, (x, y) in enumerate(track):
        r = 9 if 0 < i < len(track) - 1 else 12
        if i == 5:
            draw.ellipse(
                [x - r - 4, y - r - 4, x + r + 4, y + r + 4],
                fill=(255, 183, 77, 255),
            )
        else:
            draw.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 255, 245))

    # Pin shadow
    shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sx, sy = 10, 16
    sd.ellipse(
        [cx - pin_r + sx, cy - pin_r + sy, cx + pin_r + sx, cy + pin_r + sy],
        fill=(0, 0, 0, 55),
    )
    sd.polygon(
        [
            (cx - pin_r * 0.74 + sx, cy + pin_r * 0.5 + sy),
            (cx + pin_r * 0.74 + sx, cy + pin_r * 0.5 + sy),
            (cx + sx, cy + pin_r + 210 + sy),
        ],
        fill=(0, 0, 0, 55),
    )
    layer = Image.alpha_composite(layer, shadow.filter(ImageFilter.GaussianBlur(12)))
    draw = ImageDraw.Draw(layer)

    # Pin body
    draw.ellipse(
        [cx - pin_r, cy - pin_r, cx + pin_r, cy + pin_r], fill=(255, 255, 255, 255)
    )
    draw.polygon(
        [
            (cx - pin_r * 0.74, cy + pin_r * 0.5),
            (cx + pin_r * 0.74, cy + pin_r * 0.5),
            (cx, cy + pin_r + 210),
        ],
        fill=(255, 255, 255, 255),
    )
    draw.ellipse(
        [cx - pin_r, cy - pin_r, cx + pin_r, cy + pin_r], fill=(255, 255, 255, 255)
    )

    hole_r = 62
    draw.ellipse(
        [cx - hole_r, cy - hole_r, cx + hole_r, cy + hole_r], fill=(0, 90, 80, 255)
    )
    inner = [
        (cx - 40, cy + 12),
        (cx - 16, cy - 20),
        (cx + 6, cy + 6),
        (cx + 28, cy - 24),
        (cx + 42, cy - 2),
    ]
    draw.line(inner, fill=(255, 255, 255, 240), width=8, joint="curve")
    for j, (x, y) in enumerate(inner):
        col = (255, 193, 7, 255) if j == 2 else (255, 255, 255, 255)
        draw.ellipse([x - 6, y - 6, x + 6, y + 6], fill=col)

    # Edit pencil
    angle = math.radians(-40)
    ux, uy = math.cos(angle), math.sin(angle)
    px, py = -uy, ux
    tip_pt = (cx + 70, cy + 85)
    length = 430
    half_w = 36

    def pt(along: float, across: float):
        return (
            tip_pt[0] + along * ux + across * px,
            tip_pt[1] + along * uy + across * py,
        )

    graphite = [pt(0, 0), pt(58, half_w * 0.52), pt(58, -half_w * 0.52)]
    wood = [
        pt(58, half_w * 0.52),
        pt(58, -half_w * 0.52),
        pt(115, -half_w),
        pt(115, half_w),
    ]
    body = [
        pt(115, -half_w),
        pt(115, half_w),
        pt(length - 58, half_w),
        pt(length - 58, -half_w),
    ]
    metal = [
        pt(length - 58, -half_w),
        pt(length - 58, half_w),
        pt(length - 30, half_w),
        pt(length - 30, -half_w),
    ]
    eraser = [
        pt(length - 30, -half_w * 0.92),
        pt(length - 30, half_w * 0.92),
        pt(length, half_w * 0.8),
        pt(length, -half_w * 0.8),
    ]

    pshadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    ImageDraw.Draw(pshadow).polygon(
        [
            pt(a, c + 14)
            for a, c in [
                (20, 0),
                (115, half_w),
                (length, half_w * 0.8),
                (length, -half_w * 0.8),
                (115, -half_w),
            ]
        ],
        fill=(0, 0, 0, 50),
    )
    layer = Image.alpha_composite(layer, pshadow.filter(ImageFilter.GaussianBlur(10)))
    draw = ImageDraw.Draw(layer)

    draw.polygon(body, fill=(255, 202, 40, 255))
    draw.polygon(
        [pt(200, -half_w), pt(200, half_w), pt(235, half_w), pt(235, -half_w)],
        fill=TEAL,
    )
    draw.polygon(wood, fill=(255, 236, 179, 255))
    draw.polygon(graphite, fill=(55, 55, 55, 255))
    draw.polygon(metal, fill=(207, 216, 220, 255))
    for off in (8, 18):
        draw.line(
            [
                pt(length - 58 + off, -half_w + 2),
                pt(length - 58 + off, half_w - 2),
            ],
            fill=(158, 158, 158, 255),
            width=3,
        )
    draw.polygon(eraser, fill=(236, 90, 90, 255))
    outline = [
        pt(0, 0),
        pt(58, half_w * 0.52),
        pt(115, half_w),
        pt(length - 58, half_w),
        pt(length - 30, half_w),
        pt(length, half_w * 0.8),
        pt(length, -half_w * 0.8),
        pt(length - 30, -half_w),
        pt(length - 58, -half_w),
        pt(115, -half_w),
        pt(58, -half_w * 0.52),
    ]
    draw.line(outline + [outline[0]], fill=(255, 255, 255, 70), width=2)

    return Image.alpha_composite(img, layer)


def resize(src: Image.Image, size: int, path: Path, *, opaque_bg=None) -> None:
    im = src.resize((size, size), Image.Resampling.LANCZOS)
    path.parent.mkdir(parents=True, exist_ok=True)
    if opaque_bg is not None:
        out = Image.new("RGBA", (size, size), opaque_bg)
        out = Image.alpha_composite(out, im).convert("RGB")
        out.save(path, "PNG")
    else:
        im.save(path, "PNG")
    print(f"wrote {path.relative_to(ROOT)} ({size}x{size})")


def main() -> None:
    master = make_icon(maskable=False)
    maskable = make_icon(maskable=True)

    resize(master, SIZE, ROOT / "assets/icon/app_icon.png")
    resize(maskable, SIZE, ROOT / "assets/icon/app_icon_maskable.png")

    # PWA / browser icons (rounded master is fine in browsers that honor alpha)
    resize(master, 192, ROOT / "web/icons/Icon-192.png")
    resize(master, 512, ROOT / "web/icons/Icon-512.png")
    resize(maskable, 192, ROOT / "web/icons/Icon-maskable-192.png")
    resize(maskable, 512, ROOT / "web/icons/Icon-maskable-512.png")
    resize(master, 32, ROOT / "web/favicon.png")

    # iPhone Safari "Add to Home Screen" needs opaque full-bleed PNGs.
    # Transparent corners become black on iOS; Apple applies its own mask.
    # Prefer web/apple-touch-icon.png (discovered + linked from index.html).
    resize(maskable, 180, ROOT / "web/apple-touch-icon.png", opaque_bg=TEAL)
    resize(maskable, 180, ROOT / "web/icons/Icon-180.png", opaque_bg=TEAL)
    resize(maskable, 192, ROOT / "web/icons/Icon-192-opaque.png", opaque_bg=TEAL)

    for folder, size in {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }.items():
        resize(
            master,
            size,
            ROOT / f"android/app/src/main/res/{folder}/ic_launcher.png",
            opaque_bg=TEAL,
        )


if __name__ == "__main__":
    main()

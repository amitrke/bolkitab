"""Draws the app icon, an open book with sound bars, and writes every size.

    python tool/icon/make_icons.py      (needs Pillow)

The one drawing below produces the Android adaptive icon (vector drawables),
the PNGs for older Android, the iOS icon set, the 512 px Play Store icon and
the Play feature graphic (which uses the Segoe UI fonts that Windows has).
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
TEAL, PAPER, AMBER = "#0E6B66", "#F7F5EF", "#F2B441"

# The drawing, on a 120 x 120 square. Each page is a start point followed by
# segments: ("C", c1, c2, end) or ("L", end).
LEFT_PAGE = [(22, 66), ("C", (36, 60), (49, 62), (58, 70)), ("L", (58, 100)),
             ("C", (49, 92), (36, 90), (22, 96))]
RIGHT_PAGE = [(98, 66), ("C", (84, 60), (71, 62), (62, 70)), ("L", (62, 100)),
              ("C", (71, 92), (84, 90), (98, 96))]
BARS = [(30, 41, 49), (45, 34, 52), (60, 40, 54), (75, 34, 52), (90, 41, 49)]
BAR_WIDTH = 8
# The drawing's own middle, which is moved to the middle of each icon.
CENTRE = (60, 67)


def path_data(page):
    parts = ["M%d,%d" % page[0]]
    for segment in page[1:]:
        parts.append(segment[0] + " ".join("%d,%d" % p for p in segment[1:]))
    return "".join(parts) + "Z"


def outline(page, steps=40):
    points = [page[0]]
    for segment in page[1:]:
        if segment[0] == "L":
            points.append(segment[1])
            continue
        p0, (p1, p2, p3) = points[-1], segment[1:]
        for i in range(1, steps + 1):
            t = i / steps
            u = 1 - t
            points.append(tuple(
                u**3 * p0[k] + 3 * u * u * t * p1[k]
                + 3 * u * t * t * p2[k] + t**3 * p3[k] for k in (0, 1)))
    return points


def render(size, scale=1.0):
    """A square, opaque icon; the stores and launchers round the corners."""
    big = size * 4
    unit = big / 120
    image = Image.new("RGB", (big, big), TEAL)
    draw = ImageDraw.Draw(image)

    def at(x, y):
        return ((60 + (x - CENTRE[0]) * scale) * unit,
                (60 + (y - CENTRE[1]) * scale) * unit)

    for page in (LEFT_PAGE, RIGHT_PAGE):
        draw.polygon([at(*p) for p in outline(page)], fill=PAPER)
    half = BAR_WIDTH / 2 * scale * unit
    for x, top, bottom in BARS:
        (cx, y0), (_, y1) = at(x, top), at(x, bottom)
        draw.rounded_rectangle((cx - half, y0 - half, cx + half, y1 + half),
                               radius=half, fill=AMBER)
    return image.resize((size, size), Image.LANCZOS)


def feature_graphic():
    """Play's 1024 x 500 banner: the drawing beside the name."""
    image = Image.new("RGB", (1024, 500), TEAL)
    image.paste(render(400, 1.15), (40, 50))
    draw = ImageDraw.Draw(image)
    draw.text((470, 150), "BolKitab", fill=PAPER,
              font=ImageFont.truetype("segoeuib.ttf", 110))
    tagline = ImageFont.truetype("segoeui.ttf", 40)
    for y, line in [(300, "Your English books,"), (352, "read aloud in Hindi")]:
        draw.text((476, y), line, fill=AMBER, font=tagline)
    return image


def vector(page_colour, bar_colour):
    """An adaptive-icon layer: 108 dp, with the art inside the 66 dp safe circle."""
    scale = 0.64
    pages = "".join(
        f'        <path android:fillColor="{page_colour}"\n'
        f'            android:pathData="{path_data(p)}"/>\n'
        for p in (LEFT_PAGE, RIGHT_PAGE))
    bars = "".join(
        f'        <path android:strokeColor="{bar_colour}"\n'
        f'            android:strokeWidth="{BAR_WIDTH}" android:strokeLineCap="round"\n'
        f'            android:pathData="M{x},{top}L{x},{bottom}"/>\n'
        for x, top, bottom in BARS)
    return (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<!-- Written by tool/icon/make_icons.py. -->\n'
        '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
        '    android:width="108dp"\n    android:height="108dp"\n'
        '    android:viewportWidth="108"\n    android:viewportHeight="108">\n'
        '    <group\n'
        f'        android:scaleX="{scale}"\n        android:scaleY="{scale}"\n'
        f'        android:translateX="{54 - CENTRE[0] * scale:.2f}"\n'
        f'        android:translateY="{54 - CENTRE[1] * scale:.2f}">\n'
        f'{pages}{bars}'
        '    </group>\n</vector>\n')


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")


def main():
    res = ROOT / "android/app/src/main/res"
    write(res / "drawable/ic_launcher_foreground.xml", vector(PAPER, AMBER))
    write(res / "drawable/ic_launcher_monochrome.xml",
          vector("#FFFFFF", "#FFFFFF"))
    write(res / "values/ic_launcher_colors.xml",
          '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
          f'    <color name="ic_launcher_background">{TEAL}</color>\n'
          '</resources>\n')
    write(res / "mipmap-anydpi-v26/ic_launcher.xml",
          '<?xml version="1.0" encoding="utf-8"?>\n'
          '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
          '    <background android:drawable="@color/ic_launcher_background"/>\n'
          '    <foreground android:drawable="@drawable/ic_launcher_foreground"/>\n'
          '    <monochrome android:drawable="@drawable/ic_launcher_monochrome"/>\n'
          '</adaptive-icon>\n')
    for density, size in [("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
                          ("xxhdpi", 144), ("xxxhdpi", 192)]:
        render(size).save(res / f"mipmap-{density}/ic_launcher.png")

    # iOS: each file's size is in its name. No alpha, as App Store requires.
    for file in (ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset").glob("*.png"):
        points, factor = file.stem.removeprefix("Icon-App-").split("@")
        size = round(float(points.split("x")[0]) * int(factor.rstrip("x")))
        render(size).save(file)

    store = ROOT / "fastlane/metadata/android/en-US/images"
    store.mkdir(parents=True, exist_ok=True)
    render(512).save(store / "icon.png")
    feature_graphic().save(store / "featureGraphic.png")


if __name__ == "__main__":
    main()

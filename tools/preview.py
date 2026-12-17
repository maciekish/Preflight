"""Draw the addon's actual Lua layout against the offline WoW frame mock."""
import argparse
import hashlib
import json
import math
import os
import re
import sys
from functools import lru_cache
from http.client import IncompleteRead
from io import BytesIO
from pathlib import Path
from urllib.request import urlopen

from lupa.lua51 import LuaRuntime
from PIL import Image, ImageChops, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[1]
LIBRARY = Path(os.environ.get("SWICUI_DIR", ROOT.parent / "SwicUI")).resolve()
LAYERS = {"BACKGROUND": 0, "BORDER": 1, "ARTWORK": 2, "OVERLAY": 3}
DOCKS = ("top", "bottom", "left", "right")
VIEWS = ("drawer", "bar", "window", "settings", "pack", "selector", *DOCKS)


MANIFEST = json.loads(Path(__file__).with_name("preview-items.json").read_text(encoding="utf-8"))
ITEMS = {int(k): v for k, v in MANIFEST["items"].items()}
NAMES = {row["fileDataID"]: row["icon"] for row in ITEMS.values()}
CACHE = Path(os.getenv("PREFLIGHT_ICON_CACHE", Path.home() / ".cache" / "preflight-icons"))


@lru_cache(maxsize=128)
def icon(name):
    if not re.fullmatch(r"[a-z0-9_]+", name):
        raise ValueError(f"Invalid icon name: {name}")
    digest = MANIFEST["sha256"][name]
    path = CACHE / (name + ".jpg")
    if path.exists():
        if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            raise ValueError(f"Unexpected cached artwork for {name}. Check {path} before rerendering.")
        return path

    # Regional edges can return different JPEGs (or a placeholder with HTTP 200).
    # Fail closed: neither a preview nor the cache may contain unreviewed bytes.
    failures = []
    for region in ("us", "eu", "kr", "tw"):
        url = f"https://render.worldofwarcraft.com/{region}/icons/56/{name}.jpg"
        try:
            with urlopen(url, timeout=10) as response:
                data = response.read(65536)
        except (OSError, IncompleteRead) as exc:
            failures.append(f"{region}: {exc}")
            continue
        actual = hashlib.sha256(data).hexdigest()
        if actual == digest:
            CACHE.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            return path
        failures.append(f"{region}: {len(data)} bytes, sha256={actual}")
    raise ValueError(f"No verified preview artwork for {name}: {'; '.join(failures)}")


KEY = ROOT / "docs" / "task-icons.png"


def tile(index):
    x, y = 32 + index % 3 * 340, 96 + index // 3 * 78
    return x, y, x + 56, y + 56


def reference_digest(data):
    # Bind the order to the pixels, so editing the index cannot silently swap two icons.
    return hashlib.sha256("\n".join(MANIFEST["reference"]).encode("ascii") + data).hexdigest()


def make_reference():
    """Explicit maintenance step. The standard render never requests artwork."""
    labels = {"inv_box_01": "Bank reagents", "trade_blacksmithing": "Repair gear",
              "inv_misc_coin_01": "Sell junk"}
    for row in ITEMS.values():
        labels.setdefault(row["icon"], row["name"])
    entries = MANIFEST["reference"]
    rows = math.ceil(len(entries) / 3)
    page = Image.new("RGB", (1056, 140 + rows * 78), "#0b1322")
    draw = ImageDraw.Draw(page)
    face = str(LIBRARY / "SwicUI" / "Media" / "Inter.ttf")
    title, label, note = (ImageFont.truetype(face, n) for n in (30, 21, 16))
    draw.text((32, 24), "Preflight   /   Task icons", "#ffda93", title)
    draw.line((32, 73, 1024, 73), "#485673")
    for i, name in enumerate(entries):
        x, y, right, bottom = tile(i)
        if label.getlength(labels[name]) > 256:
            raise ValueError(f"Label too wide: {name}")
        with Image.open(icon(name)) as source:
            page.paste(source.convert("RGB"), (x, y, right, bottom))
        draw.text((x + 72, y + 28), labels[name], "#eff5ff", label, anchor="lm")
    draw.text((32, page.height - 41), "Preview examples    /    World of Warcraft artwork © Blizzard Entertainment",
              "#afc3dd", note)
    page.save(KEY)
    print(KEY, reference_digest(KEY.read_bytes()))


@lru_cache(maxsize=1)
def reference():
    data = KEY.read_bytes()
    if reference_digest(data) != MANIFEST["referenceSHA256"]:
        raise ValueError(f"Check the reviewed task icon reference: {KEY}")
    return Image.open(BytesIO(data)).convert("RGB")


def texture_source(name):
    if isinstance(name, int):
        name = NAMES[name]
    elif name.lower().startswith("interface\\icons\\"):
        name = name.split("\\")[-1].lower()
    else:
        return Image.open(asset(name).with_suffix(".tga"))
    return reference().crop(tile(MANIFEST["reference"].index(name)))


def asset(name):
    _, _, addon, *parts = name.replace("\\", "/").split("/")
    root = {"SwicUI": LIBRARY, "SwicPreflight": ROOT}[addon]
    return root.joinpath(addon, *parts)


@lru_cache(maxsize=64)
def font(name, pixels):
    return ImageFont.truetype(str(asset(name)), pixels)


def measure(name, size, text, zoom):
    return math.ceil(font(name, round(size * zoom)).getlength(text) / zoom)


def rgba(values, opacity=1):
    channels = [values[i] if values[i] is not None else 1 for i in range(1, 5)]
    channels[3] *= opacity
    return tuple(round(v * 255) for v in channels)


def texture(frame, size, alpha):
    if frame.color is not None:
        return Image.new("RGBA", size, rgba(frame.color, alpha))
    with texture_source(frame.texture) as source:
        if frame.uv is not None:
            u, v, top, bottom = (frame.uv[i] for i in range(1, 5))
            source = source.crop((round(source.width * min(u, v)), round(source.height * min(top, bottom)),
                                  round(source.width * max(u, v)), round(source.height * max(top, bottom))))
            if u > v:
                source = source.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            if top > bottom:
                source = source.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
        layer = source.convert("RGBA").resize(size, Image.Resampling.LANCZOS)
    if frame.vertex is not None:
        tint = Image.new("RGBA", size, rgba(frame.vertex, alpha))
        return ImageChops.multiply(layer, tint)
    if alpha < 1:
        layer.putalpha(layer.getchannel("A").point(lambda a: round(a * alpha)))
    return layer


def label(frame, size, zoom, alpha, warnings):
    face = font(frame.font, round(frame.fs * zoom))
    layer = Image.new("RGBA", size)
    width, height = size
    left, right = (round(frame.insets[i] * zoom) for i in (1, 2)) if frame.insets else (0, 0)
    align = frame.align or ("LEFT" if frame.kind == "EditBox" else "CENTER")
    x = {"LEFT": left, "CENTER": (width + left - right) // 2, "RIGHT": width - right}[align]
    text = frame.text
    if face.getlength(text) > width - left - right + 1:
        warnings.add(text)
        while text and face.getlength(text + "…") > width - left - right:
            text = text[:-1]
        text += "…"
    anchor = {"LEFT": "lm", "CENTER": "mm", "RIGHT": "rm"}[align]
    ImageDraw.Draw(layer).text((x, height // 2), text, fill=rgba(frame.textColor, alpha),
                               anchor=anchor, font=face)
    return layer


def bounds(frame, zoom):
    return (round(frame.GetLeft(frame) * zoom), -round(frame.GetTop(frame) * zoom),
            round(frame.GetRight(frame) * zoom), -round(frame.GetBottom(frame) * zoom))


def render(frames, zoom, warnings, view=None):
    visible = []
    for index, frame in frames.items():
        if frame.layer == "HIGHLIGHT" or not frame.IsVisible(frame):
            continue
        is_text = frame.kind in ("FontString", "EditBox") and frame.text
        if not is_text and not (frame.kind == "Texture" and (frame.color or frame.texture)):
            continue
        x, y, right, bottom = bounds(frame, zoom)
        width, height = right - x, bottom - y
        left, top, alpha = x, y, frame.alpha
        parent = frame.parent
        while parent:
            alpha *= parent.alpha
            if parent.clip or parent.kind == "ScrollFrame":
                a, b, c, d = bounds(parent, zoom)
                left, top, right, bottom = max(left, a), max(top, b), min(right, c), min(bottom, d)
            parent = parent.parent
        if right <= left or bottom <= top or alpha == 0:
            continue
        size = width, height
        pixels = label(frame, size, zoom, alpha, warnings) if is_text else texture(frame, size, alpha)
        clipped = pixels.crop((left - x, top - y, right - x, bottom - y))
        if view in DOCKS:
            # Font boxes extend beyond the bar. Only painted pixels should
            # determine the margin when the bar touches a screen edge.
            box = clipped.getbbox()
            if not box:
                continue
            left, top = left + box[0], top + box[1]
            clipped = clipped.crop(box)
        # Textures and font strings share their owning frame's drawing level.
        level = frame.level if frame.kind == "EditBox" else frame.parent.level
        priority = (level, LAYERS[frame.layer or "OVERLAY"], frame.order or 0, index)
        visible.append((priority, left, top, clipped))

    margin = round(10 * zoom)
    x0 = min(x for _, x, _, _ in visible) - margin
    y0 = min(y for _, _, y, _ in visible) - margin
    x1 = max(x + pixels.width for _, x, _, pixels in visible) + margin
    y1 = max(y + pixels.height for _, _, y, pixels in visible) + margin
    canvas = Image.new("RGBA", (x1 - x0, y1 - y0), "#263141")
    # Move the docked edge's margin to the opposite side, keeping the same
    # canvas size for each pair. Render the actual frame positions unchanged.
    x0 += {"left": margin, "right": -margin}.get(view, 0)
    y0 += {"top": margin, "bottom": -margin}.get(view, 0)
    for _, x, y, pixels in sorted(visible):
        canvas.alpha_composite(pixels, (x - x0, y - y0))
    return canvas.convert("RGB")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--output", type=Path)
    mode.add_argument("--write-icon-key", action="store_true", help="Rebuild the illustrated task key from verified sources")
    parser.add_argument("--zoom", type=float, default=2, help="Pixels per design unit (1-4)")
    parser.add_argument("--theme", action="append", help="Theme name or ID; repeat to combine")
    parser.add_argument("--view", choices=VIEWS, action="append", help="Repeat to combine views")
    parser.add_argument("--locale", default="auto",
                        choices=("auto","enUS","frFR","deDE","esES","ruRU","ptBR","plPL"))
    parser.add_argument("--strict", action="store_true", help="Fail on horizontal text overflow")
    args = parser.parse_args()
    if args.write_icon_key:
        make_reference()
        return
    if not 1 <= args.zoom <= 4:
        parser.error("--zoom must be between 1 and 4")
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.globals().measure = measure
    lua.globals().previewItems = lua.table_from(ITEMS, recursive=True)
    code = Path(__file__).with_suffix(".lua").read_text(encoding="utf-8")
    themes, scene = lua.execute(code, str(ROOT), str(LIBRARY))
    requested = {name.lower() for name in args.theme or []}
    available = {key.lower() for theme in themes.values() for key in (theme.id, theme.name)}
    if requested - available:
        parser.error("Unknown theme: " + ", ".join(sorted(requested - available)))
    args.output.mkdir(exist_ok=True, parents=True)
    warnings = set()
    for index, theme in themes.items():
        if requested and {theme.id.lower(), theme.name.lower()}.isdisjoint(requested):
            continue
        slug = re.sub("[^a-z0-9]+", "-", theme.name.lower())
        for view in args.view or VIEWS:
            frames = scene(theme.id, view, args.zoom, args.locale)
            path = args.output / f"{index:02d}-{slug}-{view}.png"
            render(frames, args.zoom, warnings, view).save(path)
            print(path)
    for warning in sorted(warnings):
        print(f"Text exceeds available width: {warning}", file=sys.stderr)
    if warnings and args.strict:
        raise SystemExit(1)


if __name__ == "__main__":
    main()

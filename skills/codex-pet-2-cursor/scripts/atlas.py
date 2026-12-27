"""Register four transparent 4x4 pose sheets as one native 8x8 sprite atlas."""
import argparse
import re
import subprocess
from pathlib import Path

NAMES = ("Play", "Roll", "Touch", "Travel")


def register(path):
    if not path.is_file() or path.stat().st_size > 32 * 1024**2:
        raise ValueError(f"{path}: expected a transparent PNG up to 32 MiB")
    png = path.read_bytes()
    if not png.startswith(b"\x89PNG\r\n\x1a\n"):
        raise ValueError(f"{path}: expected a transparent PNG up to 32 MiB")
    dims = subprocess.check_output(["magick", "identify", "-ping", "-format", "%w %h ", "png:-"], input=png)
    w, h = map(int, dims.split())
    if w != h or not 768 <= w <= 4096:
        raise ValueError(f"{path}: expected one square 4x4 sheet (768 to 4096 pixels)")
    stats = subprocess.check_output(["magick", "png:-", "-alpha", "extract", "-threshold", "25%",
                                     "-define", "connected-components:verbose=true", "-connected-components",
                                     "8", "null:"], input=png).decode()
    boxes = {}
    for line in stats.splitlines()[1:]:
        _, rect, _, area, color = line.split(maxsplit=4)
        if float(area) < w*h/220 or color.startswith(("srgb(0,", "gray(0)")):
            continue
        width, height, x, y = map(int, re.findall(r"\d+", rect))
        if max(width, height) > w * 0.30:
            raise ValueError(f"{path}: connected sprites or background, check alpha on a dark surface")
        col, row = int((x + width/2) * 4/w), int((y + height/2) * 4/h)
        slot = row * 4 + col
        if slot in boxes:
            raise ValueError(f"{path}: multiple subjects in cell {slot}")
        boxes[slot] = (x-2, y-2, width+4, height+4)
    missing = sorted(set(range(16)) - boxes.keys())
    if missing:
        raise ValueError(f"{path}: missing silhouettes at {missing}")
    return png, [boxes[i] for i in range(16)]


def pack(paths):
    strips = []
    for name, path in zip(NAMES, paths):
        png, boxes = register(path)
        # Keep scale fixed through a gesture. Bottom-align the feet, not the center of the image.
        for row in (0, 8):
            commands = ["magick", "png:-", "-write", "mpr:source", "+delete", "-background", "none"]
            for i in range(row, row + 8):
                group = 8 if name == "Touch" or (name in ("Roll", "Travel") and i < 8) else 4
                first = i // group * group
                scale = min(min(186 / w, 197 / h) for _, _, w, h in boxes[first:first+group])
                x, y, w, h = boxes[i]
                width, height = round(w * scale), round(h * scale)
                left = 189 - width if name == "Touch" else (192 - width) // 2
                if name == "Play" and i < 4:
                    left = max(3, 184 - width)
                commands += ["(", "mpr:source", "-crop", f"{w}x{h}{x:+d}{y:+d}", "+repage",
                             "-resize", f"{width}x{height}!", "-gravity", "NorthWest", "-extent",
                             f"192x208-{left}-{202-height}", "+repage", ")"]
            strips.append(subprocess.check_output(commands + ["+append", "-strip", "miff:-"], input=png))
    return subprocess.check_output(["magick", "miff:-", "-append", "-strip", "PNG32:-"], input=b"".join(strips))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sheets", type=Path, nargs=4, metavar="PNG", help="Play Roll Touch Travel, in order")
    parser.add_argument("--out", required=True, type=Path, help="new atlas PNG")
    args = parser.parse_args()
    try:
        atlas = pack(args.sheets)
        with args.out.open("xb") as f:
            f.write(atlas)
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        parser.error(str(error))

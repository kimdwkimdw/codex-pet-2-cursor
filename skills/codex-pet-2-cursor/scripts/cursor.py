"""Create a native cursor project from one or two local Codex Pet v2 sheets."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
from tempfile import TemporaryDirectory

SKILL = Path(__file__).resolve().parents[1]
TEMPLATE = SKILL / "assets/template"

PROJECT = """
.gitignore Info.plist LICENSE Makefile Shared/Motion.h Shared/Effects.h
Sources/App.swift Sources/Artwork.swift Sources/Controls.swift Sources/Motion.swift Sources/Session.swift
Sources/Target.swift Sources/OutputVolume.swift
Tests/Checks.swift Tests/Smoke.swift Tests/WindowsSmoke.cpp Tools/Icon.swift Tools/Preview.swift Tools/Actions.swift
Windows/Artwork.h Windows/Controls.h Windows/Elsa.manifest Windows/Main.cpp Windows/Resource.h
Windows/Resources.rc Windows/Windows.mk Windows/ThirdPartyNotices.txt
""".split()
SHEETS = ["Assets/elsa.webp", "Assets/elsa-realistic.webp"]
REACHES = ["Assets/ReachPixel.png", "Assets/ReachReal.png"]
ACTIONS = ["Assets/ActionsPixel.png", "Assets/ActionsReal.png"]
ICONS = ["Assets/AppIcon.icns", "Windows/Elsa.ico"]
COMMON = ["Assets/Rooftop.png", "Assets/Meow.wav"]
MEDIA = SHEETS + REACHES + ACTIONS + ICONS + COMMON
ELSA = ["63d9bdabff8617702523999c10ecd37f103bd7c3cb3032faa1f7dfad172d71f3",
        "b70161d658d3370341cc8c938c033c81e5ad43d24e13897e7fd226806bb8fc8e"]
PETS = Path(os.environ.get("CODEX_HOME") or "~/.codex").expanduser() / "pets"
COUNTS = [6, 8, 8, 4, 5, 8, 6, 6, 6, 8, 8]


def source_bytes(path):
    return (TEMPLATE / path).read_bytes()


def metadata(ref):
    path = Path(ref).expanduser()
    if path.name == ref and ref != "pet.json":
        path = PETS / ref
    if path.is_dir():
        path /= "pet.json"
    if path.name != "pet.json" or not path.is_file() or path.is_symlink() or path.stat().st_size > 65536:
        raise ValueError(f"{ref}: expected installed directory name, pet directory, or pet.json")
    meta = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(meta, dict):
        raise ValueError(f"{path}: invalid metadata")
    return path.parent.resolve(), meta


def magick(data, *args, fmt="webp"):
    return subprocess.run(["magick", f"{fmt}:-", *args], input=data, stdout=subprocess.PIPE, check=True).stdout


def check_image(data, fmt, size, cell, counts):
    info = subprocess.check_output(["magick", "identify", "-ping", "-format", "%wx%h ", f"{fmt}:-"],
                                   input=data).decode().split()
    if info != [size]:
        raise ValueError(f"expected a single {size} {fmt} image, got {info[:2]}")
    ranges = magick(data, "-alpha", "extract", "-crop", cell, "+repage",
                    "-format", "%[fx:minima],%[fx:maxima] ", "info:", fmt=fmt).decode().split()
    cols = max(counts)
    if len(ranges) != cols * len(counts):
        raise ValueError("invalid cell grid")
    for row, count in enumerate(counts):
        for col in range(count):
            low, high = map(float, ranges[row * cols + col].split(","))
            if low > 0.01 or high < 0.8:
                raise ValueError(f"blank or opaque sprite at row {row}, column {col} (zero-based)")


def load_pet(ref):
    root, meta = metadata(ref)
    rel = meta.get("spritesheetPath")
    if meta.get("spriteVersionNumber") != 2:
        raise ValueError(f"{ref}: v2 required with two gaze rows, original pet left unchanged")
    if not isinstance(rel, str) or not rel or Path(rel).is_absolute():
        raise ValueError(f"{ref}: expected relative spritesheetPath")
    path = (root / rel).resolve(strict=True)
    if root not in path.parents or not path.is_file() or path.stat().st_size > 32 * 1024**2:
        raise ValueError(f"{ref}: invalid or external sheet")
    data = path.read_bytes()
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        check_image(data, "png", "1536x2288", "192x208", COUNTS)
        return magick(data, "-strip", "-define", "webp:lossless=true", "webp:-", fmt="png")
    if not (data[:4] == b"RIFF" and data[8:12] == b"WEBP"):
        raise ValueError(f"{ref}: expected a WebP or PNG sheet")
    return data


def check_sheet(sheet):
    check_image(sheet, "webp", "1536x2288", "192x208", COUNTS)
    return hashlib.sha256(sheet).hexdigest()


def wave(sheet):
    return magick(sheet, "-crop", "192x208+384+624", "+repage", "-strip", "PNG32:-")


def bottoms(sheet):
    edges = magick(sheet, "-alpha", "extract", "-crop", "192x208", "+repage", "-threshold",
                   "1%", "-quiet", "-trim", "-format", "%[fx:page.y+h] ", "info:")
    return list(map(int, edges.split()))


def check_point(image, x, y, bounds):
    left, top, width, height = bounds
    if not (left <= x < left + width and top <= y < top + height):
        raise ValueError(f"contact ({x}, {y}) outside {bounds}")
    value = magick(image, "-format", f"%[fx:p{{{x},{y}}}.a]", "info:", fmt="png")
    if float(value) <= 0.95:
        raise ValueError(f"contact ({x}, {y}) is transparent, measure the center of the touching paw")


def png_bytes(path):
    path = Path(path).expanduser()
    if not path.is_file() or path.stat().st_size > 32 * 1024**2:
        raise ValueError("expected a PNG of at most 32 MiB")
    data = path.read_bytes()
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        raise ValueError("expected a transparent PNG")
    return data


def prepare(sheet, digest, tip, reach, slot):
    known = ELSA.index(digest) if digest in ELSA else None
    edges = bottoms(sheet) if known is None else None
    if tip:
        check_point(wave(sheet), *tip, (0, 0, 192, 208))
        left = tip[0] < 96
    elif known is not None:
        left = known == 0
    else:
        flag = "--tip" if slot == 0 else "--tip2"
        raise ValueError(f"pet {slot + 1}: use inspect and pass {flag} X Y in the 192x208 wave frame")

    if reach:
        path, x, y = reach
        atlas = png_bytes(path)
        crop, point, kind = (24, 0, 576, 624), (int(x), int(y)), "custom"
    elif known is not None:
        atlas = source_bytes(REACHES[known])
        crop = [(54, 52, 504, 546), (24, 0, 576, 624)][known]
        point = [(772, 774), (726, 714)][known]
        kind = ["elsa", "elsa-realistic"][known]
    else:
        # Pack the pet's own wave into the native 2x2 reach layout, with contact on the left.
        shift = max(0, 205 - max(edges[24:27]))
        atlas = magick(sheet, "-crop", "768x208+0+624", "+repage", "-crop", "192x208", "+repage",
                       "-delete", "3", "-clone", "2", *([] if left else ["-flop"]),
                       "-background", "none", "-gravity", "NorthWest", "-splice", f"217x{209 + shift}",
                       "-extent", "627x627", "+repage", "(", "-clone", "0,1", "+append", ")",
                       "(", "-clone", "2,3", "+append", ")", "-delete", "0-3", "-append", "-strip", "PNG32:-")
        crop = (217, 209, 192, 208)
        point = (627 + 217 + (tip[0] if left else 191 - tip[0]), 627 + 209 + shift + tip[1])
        kind = "wave"
    check_image(atlas, "png", "1254x1254", "627x627", [2, 2])
    x, y, w, h = crop
    check_point(atlas, *point, (627 + x, 627 + y, w // 2, h))
    profile = dict(sha256=digest, reach=kind, reach_sha256=hashlib.sha256(atlas).hexdigest(),
                   crop=crop, contact=point, wave_left=left, tip=tip)
    if edges:
        # Keep the running cycle's vertical bounce but ground stationary poses.
        floor = edges[0]
        run = round(sum(edges[8:24]) / 16)
        profile["offsets"] = [max(0, floor - (run if 8 <= i < 24 else edge)) if edge else 0
                              for i, edge in enumerate(edges)]
    return atlas, profile


def actions(sheet, pet, override):
    if override:
        data = png_bytes(override[0])
        side, low = tuple(map(int, override[1:3])), tuple(map(int, override[3:]))
        kind = "custom"
    elif pet["sha256"] in ELSA:
        i = ELSA.index(pet["sha256"])
        data = source_bytes(ACTIONS[i])
        side, low = [((25, 117), (22, 191)), ((25, 71), (18, 192))][i]
        kind = ["elsa", "elsa-realistic"][i]
    else:
        # shortcut: v2-only draft for offline callers, replace with four new sheets for distinct gestures.
        rows = ["24,25,26,27,32,33,34,35", "0,1,2,3,48,49,50,51", "32,33,34,35,36,35,34,33",
                "40,41,42,43,44,43,42,41", "24,24,25,25,25,26,26,26", "24,24,25,25,25,26,26,26",
                "8-15", "8,9,10,11,16,17,18,19"]
        x, y = pet["tip"]
        left = pet["wave_left"]
        side = low = (x if left else 191-x, y)
        commands = ["-crop", "192x208", "+repage"]
        for i, cells in enumerate(rows):
            commands.extend(["(", "-clone", cells])
            if i in (4, 5) and not left:
                commands.append("-flop")
            commands.extend(["+append", ")"])
        data = magick(sheet, *commands, "-delete", "0-87", "-append", "-strip", "PNG32:-")
        kind = "v2-draft"
    check_image(data, "png", "1536x1664", "192x208", [8]*8)
    for row, (x, y) in enumerate((side, low), 4):
        check_point(data, 1344+x, 208*row+y, (1344, 208*row, 96, 208))
    pet.update(actions=kind, actions_sha256=hashlib.sha256(data).hexdigest(), side=side, low=low)
    return data


def personalize(files, name, pets):
    def change(path, before, after):
        if files[path].count(before) != 1:
            raise ValueError(f"template drift in {path}: expected {before!r} once")
        files[path] = files[path].replace(before, after)

    single = len(pets) == 1
    a, b = pets[0], pets[-1]
    header = "Shared/Motion.h"
    checks = "Tests/Checks.swift"
    menu = "Windows/Controls.h"
    preview = "Tools/Preview.swift"
    motion = "Sources/Motion.swift"
    for key in files:
        files[key] = files[key].replace("Elsa Cursor", name + " Cursor").replace("ElsaCursor", name + "Cursor")
    change("Info.plist", "com.kimdwkimdw.", "local.codexpets.")
    change("Windows/Main.cpp", 'L"Elsa"', f'L"{name}"')
    change(preview, "x: 303, y: 54", "x: 80 + (\"" + name + " Cursor\" as NSString).size(withAttributes: [.font: title]).width, y: 54")
    for path in ["Sources/Controls.swift", menu]:
        files[path] = files[path].replace("Elsa와", "펫과").replace("고양이 크기", "펫 크기").replace("Cat size", "Pet size")

    def flag(value):
        return "true" if value else "false"

    def choose(first, second):
        return f"(pixel ? {flag(first)} : {flag(second)})"

    def crop(pet):
        return "(ElsaCrop){" + ", ".join(map(str, pet["crop"])) + "}"

    change(header, "(ElsaCrop){54, 52, 504, 546} : (ElsaCrop){24, 0, 576, 624}", crop(a) + " : " + crop(b))
    change(header, "pixel ? 772 : 726", f'pixel ? {a["contact"][0]} : {b["contact"][0]}')
    change(header, "pixel ? 774 : 714", f'pixel ? {a["contact"][1]} : {b["contact"][1]}')
    change(header, "pink pad", "contact point")
    for key, first, second in [("side", "25, 117", "25, 71"), ("low", "22, 191", "18, 192")]:
        points = ["(ElsaPoint){" + ", ".join(map(str, pet[key])) + "}" for pet in (a, b)]
        change(header, f"(ElsaPoint){{{first}}} : (ElsaPoint){{{second}}}", " : ".join(points))
    change(header, "p.mirrored = pixel ==", f'p.mirrored = {choose(a["wave_left"], b["wave_left"])} ==')
    native_pixel = choose(a["sha256"] == ELSA[0], b["sha256"] == ELSA[0])
    baseline = "static inline double elsaBaseline(ElsaPose p, bool pixel) {"
    calibrated = [f"static inline bool elsaPixelArt(bool pixel) {{ return {native_pixel}; }}", "", baseline]
    for i, pet in enumerate(pets):
        if "offsets" in pet:
            condition = "pixel" if i == 0 else "!pixel"
            offsets = ", ".join(map(str, pet["offsets"]))
            calibrated.extend([f"    if ({condition}) {{", f"        static const int offset[] = {{{offsets}}};",
                               "        return p.row >= ElsaReachRow ? 0 : offset[p.row * 8 + p.column] / 208.0;",
                               "    }"])
    calibrated.append("    pixel = elsaPixelArt(pixel);")
    change(header, baseline, "\n".join(calibrated))
    change("Sources/Artwork.swift", "actor.cat == .pixel && h >= 96", "elsaPixelArt(actor.cat == .pixel) && h >= 96")
    change("Windows/Artwork.h", "isPixel && h >= 96", "elsaPixelArt(isPixel) && h >= 96")
    change(checks, "pose(21.1).mirrored && !routine.pose(for: .real, at: 21.1, offset: right).mirrored",
           f'pose(21.1).mirrored == {flag(a["wave_left"])} && '
           f'routine.pose(for: .real, at: 21.1, offset: right).mirrored == {flag(b["wave_left"])}')
    if any(p["reach"] in ("wave", "custom") for p in pets):
        change(checks, " && color.redComponent - color.greenComponent > 0.12", "")
        change(checks, "pink pad pixels", "opaque contact pixels")
    for slot, (suffix, ko, en) in enumerate([("pixel", "픽셀", "Pixel"), ("real", "리얼", "Real")]):
        label, english = {"elsa": ("픽셀", "Pixel"), "elsa-realistic": ("리얼", "Real")}.get(
            [a, b][slot]["reach"], (name, name) if single else [("첫째", "First"), ("둘째", "Second")][slot])
        change(motion, f'case .{suffix}: "{ko}"', f'case .{suffix}: "{label}"')
        change(menu, f'Pick{en}, L"{ko}", L"{en}"', f'Pick{en}, L"{label}", L"{english}"')
    if single:
        # Keep a single selectable pet and a single copy of its artwork on both platforms.
        for kind in ("Cat", "Mode"):
            declaration = f"enum {kind}: String, CaseIterable {{"
            change(motion, declaration, declaration + f"\n    static let allCases: [{kind}] = [.pixel]")
        change("Sources/Session.swift", 'Mode(rawValue: defaults.string(forKey: "mode") ?? "") ?? .pixel', ".pixel")
        change("Sources/Artwork.swift", ', .real: try image("ReachReal.png")', "")
        change("Sources/Artwork.swift", ', .real: try image("ActionsReal.png")', "")
        change(menu, "16, 351, 104, 52", "88, 351, 184, 52")
        change(menu, "WS_VISIBLE | WS_CHILD", "(c.id == PickReal || c.id == PickBoth ? 0 : WS_VISIBLE) | WS_CHILD")
        change("Windows/Main.cpp", "mode <= Both", "mode == Pixel")
        change("Windows/Main.cpp", "case PickPixel: case PickReal: case PickBoth:", "case PickPixel:")
        for line in ["        real = decode(ID_REAL);\n", "        reachReal = decode(ID_REACH_REAL);\n",
                     "        actionsReal = decode(ID_ACTIONS_REAL);\n", ", real.get()", ", reachReal.get()", ", actionsReal.get()"]:
            change("Windows/Artwork.h", line, "")
        for line in ['ID_REAL RCDATA "elsa-realistic.png"\n', 'ID_REACH_REAL RCDATA "ReachReal.png"\n',
                     'ID_ACTIONS_REAL RCDATA "ActionsReal.png"\n']:
            change("Windows/Resources.rc", line, "")
        for line in ["\tmagick compare -metric AE Assets/elsa-realistic.webp .build/windows/elsa-realistic.png null:\n",
                     " .build/windows/elsa-realistic.png", " Assets/ReachReal.png", " Assets/ActionsReal.png"]:
            change("Windows/Windows.mk", line, "")
        for before, after in [("var mode = Mode.pixel", "let mode = Mode.pixel"),
                              ("                if frame == 144 { mode = .real }\n", ""),
                              ("                if frame == 306 { mode = .both }\n", ""),
                              ("둘이 함께 따라와요", "포인터를 따라와요"), ("함께 뛰어올라요", "높이 뛰어올라요"),
                              ("[mac ? .pixel : .real]", "[.pixel]"), ("h, 1, !mac,", "h, 1, false,")]:
            change(preview, before, after)
        for before, after in [("actors.count == 2", "actors.count == 1"),
                              ("reopened.mode == .both && reopened.height == 96", "reopened.mode == .pixel && reopened.height == 64"),
                              ("all three modes", "single pet")]:
            change("Tests/Smoke.swift", before, after)


def render_icons(root):
    def run(*args):
        subprocess.run(args, cwd=root, check=True)

    (root / ".build").mkdir()
    if sys.platform == "darwin":
        run("xcrun", "swift", "Tools/Icon.swift")
    else:
        run("magick", SHEETS[0], "-crop", "192x208+384+624", "+repage",
            "-background", "none", "-gravity", "center", "-extent", "224x224", "-resize", "1024x1024", ".build/Icon.png")
    run("magick", ".build/Icon.png", "-define", "icon:auto-resize=256,128,64,48,32,24,20,16", ICONS[1])
    # PNG entries in the modern ICNS container work even when staging on a non-Mac.
    entries = []
    for code, size in [("icp4", 16), ("ic11", 32), ("icp5", 32), ("ic12", 64), ("ic07", 128),
                       ("ic13", 256), ("ic08", 256), ("ic14", 512), ("ic09", 512), ("ic10", 1024)]:
        png = subprocess.check_output(["magick", ".build/Icon.png", "-resize", f"{size}x{size}",
                                      "-strip", "PNG32:-"], cwd=root)
        entries.append(code.encode() + (8 + len(png)).to_bytes(4, "big") + png)
    body = b"".join(entries)
    (root / ICONS[0]).write_bytes(b"icns" + (8 + len(body)).to_bytes(4, "big") + body)


def create(args):
    out = args.out.expanduser().absolute()
    if out.exists() or out.is_symlink():
        raise ValueError(f"refusing to overwrite {out}, choose a new directory")
    if args.elsa == bool(args.pets) or len(args.pets) > 2:
        raise ValueError("choose --elsa or give one or two local pets")
    if len(args.pets) == 1 and (args.tip2 or args.reach2 or args.actions2):
        raise ValueError("--tip2, --reach2 and --actions2 require a second pet")
    protected = [PETS.resolve(), SKILL, *(metadata(ref)[0] for ref in args.pets)]
    if any(out.resolve().is_relative_to(folder) for folder in protected):
        raise ValueError("choose an output outside the pet and skill directories")
    sheets = [source_bytes(p) for p in SHEETS] if args.elsa else [load_pet(p) for p in args.pets]
    hashes = [check_sheet(s) for s in sheets]
    if args.elsa and hashes != ELSA:
        raise ValueError("bundled Elsa sprite mismatch")
    if len(set(hashes)) != len(hashes):
        raise ValueError("duplicate sprite, use a single pet")
    original = hashes == ELSA and not any((args.tip, args.tip2, args.reach, args.reach2, args.actions, args.actions2))
    name = args.name or ("Elsa" if original else None)
    if not name or not re.fullmatch("[A-Za-z][A-Za-z0-9]{0,8}", name):
        raise ValueError("set --name to 1-9 ASCII letters or digits, starting with a letter")
    if name.lower() == "elsa" and not (name == "Elsa" and original):
        raise ValueError("Elsa is reserved for the original pair, choose another --name")
    assets = {path: source_bytes(path) for path in COMMON}
    pets = []
    for i, sheet in enumerate(sheets):
        assets[SHEETS[i]] = sheet
        assets[REACHES[i]], pet = prepare(sheet, hashes[i], [args.tip, args.tip2][i], [args.reach, args.reach2][i], i)
        assets[ACTIONS[i]] = actions(sheet, pet, [args.actions, args.actions2][i])
        pets.append(pet)
    files = {path: source_bytes(path).decode("utf-8") for path in PROJECT}
    if name != "Elsa":
        personalize(files, name, pets)
    if hashes[0] == ELSA[0]:
        assets.update({path: source_bytes(path) for path in ICONS})
    for pet in pets:
        pet.pop("offsets", None)
    files["cursor.json"] = json.dumps(dict(name=name, pets=pets), indent=2) + "\n"
    out.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=out.parent) as staging:
        root = Path(staging) / "project"
        for path, data in {**files, **assets}.items():
            (root / path).parent.mkdir(exist_ok=True, parents=True)
            (root / path).write_bytes(data.encode("utf-8") if isinstance(data, str) else data)
        if ICONS[0] not in assets:
            render_icons(root)
        if out.exists() or out.is_symlink():
            raise ValueError(f"target appeared during generation: {out}")
        root.rename(out)
    print(f"{name} Cursor | {', '.join(p['reach'] + '/' + p['actions'] for p in pets)} | {out}")
    if any(p["actions"] == "v2-draft" for p in pets):
        print("Draft reuses v2 poses. Supply --actions for the complete 64-pose extension.", file=sys.stderr)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    commands.add_parser("list", help="show pets under CODEX_HOME/pets")
    inspect = commands.add_parser("inspect", help="extract wave frame for paw calibration")
    inspect.add_argument("pet")
    inspect.add_argument("--out", required=True, type=Path, help="new PNG file")
    new = commands.add_parser("create", help="stage a standalone native project in a new directory")
    new.add_argument("pets", nargs="*", help="installed directory names, pet directories or pet.json paths")
    new.add_argument("--elsa", action="store_true", help="reproduce the included Elsa pair offline")
    new.add_argument("--name", help="app prefix, 1-9 ASCII letters/digits, required for custom projects")
    new.add_argument("--out", required=True, type=Path)
    for suffix in ("", "2"):
        new.add_argument("--tip" + suffix, type=int, nargs=2, metavar=("X", "Y"), help="paw center in the wave frame")
        new.add_argument("--reach" + suffix, nargs=3, metavar=("PNG", "X", "Y"), help="1254px reach atlas and absolute contact")
        new.add_argument("--actions" + suffix, nargs=5, metavar=("PNG", "SIDE_X", "SIDE_Y", "LOW_X", "LOW_Y"),
                         help="8x8 action atlas and two cell-local contact points")
    args = parser.parse_args()
    try:
        if args.action == "list":
            for path in sorted(PETS.glob("*/pet.json")):
                try:
                    _, meta = metadata(str(path))
                    print(json.dumps([path.parent.name, meta.get("displayName"), meta.get("spriteVersionNumber")], ensure_ascii=False))
                except (OSError, ValueError) as error:
                    print(error, file=sys.stderr)
        elif args.action == "inspect":
            sheet = load_pet(args.pet)
            digest = check_sheet(sheet)
            data = wave(sheet)
            with args.out.expanduser().open("xb") as file:
                file.write(data)
            print(digest, "dedicated Elsa poses" if digest in ELSA else "measure --tip X Y", args.out)
        else:
            create(args)
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()

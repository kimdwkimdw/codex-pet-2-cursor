"""Exercise the actual skill ZIP with no installed pets or access to Codex settings."""
import json
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
NAME = "codex-pet-2-cursor"
SKILL = ROOT / "skills" / NAME
TEMPLATE = SKILL / "assets/template"


def check(work):
    assert (TEMPLATE / "LICENSE").read_bytes() == (ROOT / "LICENSE").read_bytes()
    with ZipFile(ROOT / "dist" / (NAME + ".zip")) as package:
        for entry in package.namelist():
            assert entry.startswith(NAME + "/")
            assert package.read(entry) == (SKILL.parent / entry).read_bytes(), entry
            assert not {".originals", ".build", "dist", "..", "__pycache__"}.intersection(Path(entry).parts)
        package.extractall(work)
    home = work / "codex"
    env = dict(os.environ, CODEX_HOME=str(home))
    env["PATH"] = str(ROOT / ".build/toolchain/llvm-mingw/bin") + os.pathsep + env["PATH"]
    script = work / NAME / "scripts/cursor.py"

    def cursor(*args, error=None):
        result = subprocess.run([sys.executable, script, *args], cwd=work, env=env, capture_output=True, text=True)
        if error:
            assert result.returncode and error in result.stderr, result
        else:
            assert not result.returncode, result.stderr
        return result.stdout

    assert not cursor("list")
    pair = work / "Elsa pair"
    cursor("create", "--elsa", "--out", pair)
    cursor("create", "--elsa", "--out", pair, error="refusing to overwrite")
    for path in pair.rglob("*"):
        if path.is_file() and path.name != "cursor.json":
            assert path.read_bytes() == (TEMPLATE / path.relative_to(pair)).read_bytes(), path
    cursor("create", "--elsa", "--out", work / NAME / "nested", error="outside the pet and skill")
    cursor("create", "--elsa", "--out", home / "pets/sub", error="outside the pet and skill")
    assert [p["actions"] for p in json.loads((pair / "cursor.json").read_text())["pets"]] == ["elsa", "elsa-realistic"]
    assert (work / NAME / "references/animation.md").is_file()
    for variant in ("Pixel", "Real"):
        packed = work / f"{variant}.png"
        originals = [ROOT / "examples/elsa/poses" / f"{action}{variant}.png" for action in ("Play", "Roll", "Touch", "Travel")]
        subprocess.run([sys.executable, script.with_name("atlas.py"), *originals, "--out", packed], check=True)
        assert packed.read_bytes() == (pair / f"Assets/Actions{variant}.png").read_bytes()
    print("PASS both 64-frame atlases rebuilt from eight original sheets", flush=True)

    pet = home / "pets/Mori"
    pet.mkdir(parents=True)
    sheet = pet / "sheet.png"
    subprocess.run(["magick", pair / "Assets/elsa-realistic.webp", "-strip", "PNG32:" + str(sheet)], check=True)
    metadata = pet / "pet.json"
    solo = work / "Solo"
    args = ["create", "Mori", "--name", "Mori", "--out", solo]
    metadata.write_text('{"spriteVersionNumber":1}')
    cursor(*args, error="v2 required")
    metadata.write_text('{"spriteVersionNumber":2,"spritesheetPath":"../outside.png"}')
    (pet.parent / "outside.png").symlink_to(pair / "Assets/elsa.webp")
    cursor(*args, error="external sheet")
    metadata.write_text('{"spriteVersionNumber":2,"spritesheetPath":"sheet.png"}')
    originals = [p.read_bytes() for p in (metadata, sheet)]
    cursor("inspect", metadata, "--out", work / "wave.png")
    cursor(*args, error="--tip")
    cursor(*args, "--tip", "0", "0", error="transparent")
    cursor(*args, "--tip", "123", "79", "--actions", work / "Real.png", "0", "0", "18", "192", error="transparent")
    cursor(*args, "--tip", "123", "79", "--actions", work / "Real.png", "25", "71", "18", "192")
    cursor("create", "Mori", "Mori", "--name", "Pair", "--out", work / "Duplicates", error="duplicate sprite")
    assert originals == [p.read_bytes() for p in (metadata, sheet)]
    profile, = json.loads((solo / "cursor.json").read_text())["pets"]
    assert not profile["wave_left"] and profile["reach"] == "wave"
    assert profile["actions"] == "custom" and profile["side"] == [25, 71] and profile["low"] == [18, 192]
    assert (solo / "Assets/ActionsPixel.png").read_bytes() == (work / "Real.png").read_bytes()
    assert not (solo / "Assets/ActionsReal.png").exists()
    assert not (solo / "Assets/ReachReal.png").exists()
    assert not (solo / "Assets/elsa-realistic.webp").exists()
    draft = work / "Draft"
    cursor(*args[:-1], draft, "--tip", "123", "79")
    assert json.loads((draft / "cursor.json").read_text())["pets"][0]["actions"] == "v2-draft"
    reversed_pair = work / "Reversed"
    for name in ("elsa", "elsa-realistic"):
        folder = home / "pets" / name
        folder.mkdir()
        (folder / "pet.json").write_text('{"spriteVersionNumber":2,"spritesheetPath":"sheet.webp"}')
        (folder / "sheet.webp").write_bytes((pair / "Assets" / (name + ".webp")).read_bytes())
    cursor("create", "elsa-realistic", "elsa", "--name", "Flip", "--out", reversed_pair,
           "--actions2", work / "Pixel.png", "25", "117", "22", "191")
    profiles = json.loads((reversed_pair / "cursor.json").read_text())["pets"]
    assert [p["actions"] for p in profiles] == ["elsa-realistic", "custom"]
    assert [p["side"] for p in profiles] == [[25, 71], [25, 117]]
    for folder in (draft, reversed_pair):
        subprocess.run(["make", "-s", "test"], cwd=folder, env=env, check=True)
    print("PASS isolated ZIP, offline pair, PNG pet, contact calibration, source and output protection", flush=True)

    for folder in (pair, solo):
        subprocess.run(["make", "-s", "-j4", "test", "smoke", "bundle", "windows-check"],
                       cwd=folder, env=env, check=True)
        subprocess.run(["make", "-s", "windows-check"], cwd=folder, env=env, check=True)
    print("PASS clean and repeat builds for two pets and one pet")


if __name__ == "__main__":
    with TemporaryDirectory() as tmp:
        check(Path(tmp))

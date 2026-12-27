"""Package exactly the app inputs and the skill, with reproducible file order and timestamps."""
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parent.parent
SKILL = ROOT / "skills/codex-pet-2-cursor"


def pack():
    sys.path.insert(0, str(SKILL / "scripts"))
    from cursor import MEDIA, PROJECT, source_bytes

    files = {p: (SKILL / p).read_bytes() for p in (
        "SKILL.md", "agents/openai.yaml", "scripts/cursor.py", "references/poses.md",
        "scripts/atlas.py", "references/animation.md", "assets/icon.png", "assets/icon-large.png"
    )}
    for path in PROJECT + MEDIA:
        files["assets/template/" + path] = source_bytes(path)
    out = ROOT / "dist" / (SKILL.name + ".zip")
    out.parent.mkdir(exist_ok=True)
    with TemporaryDirectory(dir=out.parent) as tmp:
        archive = Path(tmp) / out.name
        with ZipFile(archive, "w") as z:
            for path, content in sorted(files.items()):
                entry = ZipInfo(SKILL.name + "/" + path)
                entry.external_attr = 0o100644 << 16
                z.writestr(entry, content, compress_type=ZIP_DEFLATED)
        with ZipFile(archive) as z:
            if bad := z.testzip():
                raise ValueError(f"Corrupt entry {bad}")
        archive.replace(out)
    print(out)


if __name__ == "__main__":
    pack()

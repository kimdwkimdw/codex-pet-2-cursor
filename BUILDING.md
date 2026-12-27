# Build Elsa Cursor

You can build Elsa locally without Codex. The [template](skills/codex-pet-2-cursor/assets/template/) includes both cats.

| Task | Requirements |
| --- | --- |
| Package the skill | Python 3.9+ |
| Generate a project | Python 3.9+ and ImageMagick 7 with WebP support |
| Build for Mac | macOS 14+, full Xcode with Swift 6, GNU Make |
| Build for Windows | POSIX shell, GNU Make, ImageMagick 7, LLVM-MinGW UCRT for x64 and ARM64 |
| Render video | Mac build tools, FFmpeg with libx264 and AAC, ffprobe |

## Generate the project

Run these commands from the repository root. Choose a new output directory.

```sh
cursor=skills/codex-pet-2-cursor/scripts/cursor.py
out="$PWD/.build/elsa"
python3 "$cursor" create --elsa --out "$out"
```

The generator records sheet hashes and paw positions in `cursor.json`. For another pet, follow the [skill instructions](skills/codex-pet-2-cursor/SKILL.md).

## macOS

Run the tests in a graphical session. If Accessibility access is off, the test between apps may be skipped.

```sh
make -C "$out" test smoke zip
```

- `test` checks 282 poses, 54 paw contacts and motion at 30, 60 and 120 Hz.
- `smoke` checks the overlay, menu placement, controls and preferences.
- `zip` verifies both CPU architectures and the ad hoc signature. Find the app and ZIP in `$out/dist/`.

## Windows

Add both targets' `clang++` and `windres` tools to `PATH`. For a local LLVM-MinGW installation, use its `bin` directory.

```sh
export PATH="$PWD/.build/toolchain/llvm-mingw/bin:$PATH"
make -C "$out" -j2 windows-check
```

This checks the converted sprites and builds the apps and smoke tests for both architectures.

To test on Windows, quit Elsa. Open PowerShell in the generated project. On ARM64, replace both instances of `x64` with `arm64`.

```powershell
.\.build\windows\Smoke-x64.exe .\dist\ElsaCursor-Windows-x64.exe
```

The test checks the overlay, relaunch, menu bounds, 16 actions, simulated lock and suspend events, and exit.

## Videos

On a Mac, render the silent previews first. Then create the demo with sound and the six-second README loop.

```sh
make -C "$out" preview
tools="$PWD/Tools"
(cd "$out" && bash "$tools/Demo.sh")
```

## Local release

Run these targets from the repository root. The last two require both toolchains. The release also requires the video tools.

| Command | Result |
| --- | --- |
| `make skill` | Creates `dist/codex-pet-2-cursor.zip`. |
| `make test` | Extracts the ZIP, rebuilds both atlases and tests one-pet and two-pet projects. |
| `make release` | Stages six files and `SHA256SUMS` in `dist/v1.2.1/`. |

The release command stops if the directory exists. It does not publish files or create a tag.

To verify all six files on a Mac, run the following command. Each file must report `OK`.

```sh
(cd dist/v1.2.1 && shasum -a 256 -c SHA256SUMS)
```

For a Windows download, compare the result with the matching entry in `SHA256SUMS`.

```powershell
Get-FileHash .\ElsaCursor-Windows-x64.exe -Algorithm SHA256
```

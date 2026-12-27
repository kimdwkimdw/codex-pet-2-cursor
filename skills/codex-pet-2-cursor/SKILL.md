---
name: codex-pet-2-cursor
description: Build native macOS and Windows cursor companions from one or two Codex Pet v2 sheets or the bundled Elsa pair. Use for 펫 커서 만들기, new poses, paw contact, button detection and packaging. Excludes CSS cursors and changing the active Codex pet.
---

# Codex Pet to Cursor

Keep the original pet files, metadata and Codex selection intact. Choose a new output folder outside the skill and pet folders. For an existing project, generate a separate copy and merge only the requested changes.

## Select the pet

Use Python 3.9+, ImageMagick 7 and a POSIX shell. Adjust the path if the skill is installed elsewhere.

```sh
cursor="${CODEX_HOME:-$HOME/.codex}/skills/codex-pet-2-cursor/scripts/cursor.py"
```

**Elsa** includes both looks and all poses. Build the pair offline.

```sh
out="$PWD/elsa-cursor"
python3 "$cursor" create --elsa --out "$out"
```

For a **custom pet**, run `python3 "$cursor" list`. Accept a folder name, directory path or `pet.json` path. Ask only if the choice is unclear. With two pets, the first is the default.

- Require a transparent v2 PNG or WebP, 1536 × 2288 pixels. The 8 × 11 grid contains 73 required frames. If the gaze rows are missing, request the v2 sheet.
- Choose a unique `--name` for the executable and preferences. Use 1–9 ASCII letters or digits. Start with a letter. Reserve `Elsa` for the original pair.

## Add poses

1. Inspect the pet's markings, proportions and gait. Reuse matching art. The generator recognizes Elsa by sheet hash.
2. [Measure the wave frame](references/poses.md). Prepare four high reaches.
3. For a full set, [create 64 more poses](references/animation.md) per pet. Use the supplied artwork with an image generator. Keep the source sheets and prompts outside runtime assets.
4. Pack the four transparent 4 × 4 sheets in the order below. Measure side and low contacts on the packed sheet.
5. Replace the example name, paths and coordinates with the measured values. For a second pet, add `--tip2`, `--reach2` and `--actions2`.

```sh
python3 "$(dirname "$cursor")/atlas.py" Play.png Roll.png Touch.png Travel.png --out Actions.png
out="$PWD/milo-cursor"
python3 "$cursor" create Milo --name Milo --tip 25 77 --reach Reach.png 726 714 \
  --actions Actions.png 25 71 18 192 --out "$out"
```

For an offline draft, omit `--reach` and `--actions`. Report `v2-draft` in `cursor.json` as reused poses. If the user requests new poses, finish and test the dedicated sheets.

## Preserve behavior

- Share `Shared/Motion.h` and `Shared/Effects.h` across platforms. Use elapsed time. Stagger paired reactions. Only the nearer pet touches the button.
- Keep the overlay transparent to clicks. Never send clicks or change permissions. Keep the size control. Open the Mac settings panel below the cat icon.
- On macOS, check AX roles, subroles, enabled state, parents and `AXPress` support. Include window and full-screen buttons, checkboxes, radios, pop-ups, toggles, segments and custom controls. Without access, estimate standard window button positions.
- On Windows, check title bars and native Win32 controls.

## Build and test

Check installed tools and `PATH` first. Build only the requested targets.

| Target | Requirements | Command |
| --- | --- | --- |
| Mac | Xcode with Swift 6 | `make -C "$out" test smoke zip` |
| Windows | GNU Make and LLVM-MinGW UCRT with `clang++` and `windres` for x64 and ARM64 | `make -C "$out" windows-check` |
| Video | Mac build tools, FFmpeg and ffprobe | `make -C "$out" preview` |
| Both apps in one ZIP | Both toolchains on a Mac | `make -C "$out" bundle` |

Verify the toolchain before extraction. For `llvm-mingw-20261215-ucrt-macos-universal.tar.xz`, the SHA-256 is `b4351e7d29b9b0a706802a29e9006b0c617e06608d8d781d521d463c783bf46c`.

- Test 16 gaze directions, walking, running, three mouse buttons, double-click, drag, loading, scrolling, volume, both shakes, sleep and wake.
- Test motion at 30, 60 and 120 Hz. Check reduced motion and [paw contact](references/poses.md). Report skipped AX checks. Use a disposable window for live tests.
- Check `.build/menu-*.png` for the selected pets and 16 actions. Review the 17 scenes in `dist/*-actions.mp4` at 60 fps.
- For a Windows runtime test, quit the app. Run `.\.build\windows\Smoke-x64.exe .\dist\ElsaCursor-Windows-x64.exe` in the project. Substitute the actual name and architecture.

Link the project, binaries and previews. Distinguish builds, simulations and native runs. Mac builds have ad hoc signatures. Windows builds are unsigned. Install or replace apps only on request.

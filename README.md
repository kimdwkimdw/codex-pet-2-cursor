# codex-pet-2-cursor

Turn your Codex Pet into a desktop companion for macOS or Windows.
Our cat Elsa follows the pointer and puts her paw on the button you click.

[![Pixel Elsa and Realistic Elsa follow the pointer](examples/elsa/preview.gif)](https://github.com/kimdwkimdw/codex-pet-2-cursor/releases/download/v1.2.1/ElsaCursor-demo.mp4)

[Watch the demo · 25 s](https://github.com/kimdwkimdw/codex-pet-2-cursor/releases/download/v1.2.1/ElsaCursor-demo.mp4) · [All 17 scenes](https://github.com/kimdwkimdw/codex-pet-2-cursor/releases/download/v1.2.1/ElsaCursor-actions.mp4) · [한국어](README.ko.md)

## Use your own pet

1. Check the [build requirements](BUILDING.md).
2. Paste this command into Codex.

   ```text
   $skill-installer install https://github.com/kimdwkimdw/codex-pet-2-cursor/tree/v1.2.1/skills/codex-pet-2-cursor
   ```

   To install offline, extract the [skill ZIP](https://github.com/kimdwkimdw/codex-pet-2-cursor/releases/download/v1.2.1/codex-pet-2-cursor.zip) into `$CODEX_HOME/skills/` (default `~/.codex/skills/`).

3. Start a new chat. Replace `Milo` with your v2 pet's folder name.

   ```text
   $codex-pet-2-cursor Build a cursor app for Milo in a new folder.
   Add walking and rolling poses. Check that the paw touches each button.
   ```

The [skill](skills/codex-pet-2-cursor/SKILL.md) accepts one or two pets. It keeps the original sheets and your active pet unchanged.

## Try Elsa without Codex

| Platform | Download |
| --- | --- |
| macOS 14+ · Apple silicon or Intel | [Universal ZIP](https://github.com/kimdwkimdw/codex-pet-2-cursor/releases/download/v1.2.1/ElsaCursor-macOS-universal.zip) |
| Windows 10 1703+ or 11 · Intel or AMD | [x64 EXE](https://github.com/kimdwkimdw/codex-pet-2-cursor/releases/download/v1.2.1/ElsaCursor-Windows-x64.exe) |
| Windows 11 on Arm | [ARM64 EXE](https://github.com/kimdwkimdw/codex-pet-2-cursor/releases/download/v1.2.1/ElsaCursor-Windows-arm64.exe) |

The Mac app has an ad hoc signature and no notarization. The Windows apps are unsigned. [Verify your download](https://github.com/kimdwkimdw/codex-pet-2-cursor/releases/download/v1.2.1/SHA256SUMS).

1. On macOS, unzip and open the app. On Windows, run the EXE.
2. Click the cat icon in the menu bar or system tray.
3. Choose **Pixel**, **Realistic** or **Both**. Right-click the icon to pause or resume.

![Elsa reaches for the close button on simulated Mac and Windows title bars](examples/elsa/contact.gif)

Clicks pass through Elsa to the app below. On macOS, allow Accessibility access if you want Elsa to detect more buttons.

[Controls](examples/elsa/README.md) · [Artwork](examples/elsa/Artwork.md) · [Release notes](releases/v1.2.1.md)

[MIT License](LICENSE)

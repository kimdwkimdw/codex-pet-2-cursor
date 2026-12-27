# Elsa Cursor

[Download Elsa](../../README.md) · [Build from source](../../BUILDING.md) · [Artwork](Artwork.md) · [한국어](../../README.ko.md)

## Start Elsa

1. On macOS, move the unzipped app to Applications and open it. On Windows, run the EXE.
2. Click the cat icon in the Mac menu bar or Windows notification area. Check hidden icons if necessary.
3. Choose a look. Try the 16 actions on the rooftop.
4. Close the panel to return to the desktop. Right-click the icon to pause or resume.

| macOS · AppKit test | Windows · Wine session |
| :---: | :---: |
| <img src="macOS.png" width="340" alt="Two cats jump in the Mac settings panel"> | <img src="Windows.png" width="340" alt="Two cats react to volume in the Windows panel"> |

| Menu | Function |
| --- | --- |
| 픽셀 · 리얼 · 함께 | Pixel (default), Realistic or Both |
| 일시 정지 · 다시 시작 | Pause or resume |
| 크기 · 울음소리 | Size (36–96, default 64) and sound (off by default) |
| 버튼 인식 · 손쉬운 사용 설정 | Check or open macOS Accessibility settings |
| 종료 | Quit |

## Actions

| Input | Elsa's response |
| --- | --- |
| Move | Looks in 16 directions, walks or runs |
| Hold a button | The nearer cat keeps a paw on the pointer until release |
| Left, right or middle click | Raises the left paw, right paw or both |
| Double-click | Jumps with a heart |
| Drag | Chases a ball of yarn |
| Scroll | Rolls in the scroll direction |
| Change volume or mute | Shows a meter if the output device reports volume |
| Shake gently or quickly | Nuzzles or tumbles |
| Wait for an app | Shows a spinner on Mac app launch, accessible progress indicators or the Windows wait cursor |
| Stop moving | Sleeps after about 16 seconds and stretches when you move |

![Elsa touches the close button on each platform](contact.gif)

The previews use scripted input and simulated controls. On the desktop, clicks pass through Elsa to the app below.

## Button detection

On **macOS**, Elsa estimates the close, minimize and zoom positions without permission. To detect more controls, enable **Elsa Cursor** in **System Settings → Privacy & Security → Accessibility**. Check this setting after replacing the app. Elsa skips disabled controls and secure text fields.

On **Windows**, Elsa checks title bars, Win32 buttons, toolbars and links. Custom controls and web content can trigger a generic paw gesture. Secure desktops and exclusive full-screen apps can hide Elsa.

## Privacy and removal

Elsa processes pointer events and volume locally. It sends no telemetry. It does not record your screen, audio or keystrokes.

To remove Elsa, select **종료** and delete the app or EXE. Preferences can remain in `UserDefaults` or `HKEY_CURRENT_USER\Software\ElsaCursor`. Elsa adds no login item and leaves your Codex Pet unchanged.

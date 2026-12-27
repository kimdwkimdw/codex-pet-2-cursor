# codex-pet-2-cursor

Codex Pet으로 마우스를 따라다니는 macOS·Windows 앱을 만드세요.
버튼을 클릭하면 우리 집 고양이 Elsa가 그 자리에 앞발을 얹습니다.

[![포인터를 따라가는 픽셀 Elsa와 리얼 Elsa](examples/elsa/preview.gif)](https://github.com/kimdwkimdw/codex-pet-2-cursor/releases/download/v1.2.1/ElsaCursor-demo.mp4)

[25초 데모](https://github.com/kimdwkimdw/codex-pet-2-cursor/releases/download/v1.2.1/ElsaCursor-demo.mp4) · [동작 17개 보기](https://github.com/kimdwkimdw/codex-pet-2-cursor/releases/download/v1.2.1/ElsaCursor-actions.mp4) · [English](README.md)

## Use your own pet

1. [빌드에 필요한 도구](BUILDING.md)를 확인하세요.
2. Codex에 다음 명령을 붙여 넣으세요.

   ```text
   $skill-installer install https://github.com/kimdwkimdw/codex-pet-2-cursor/tree/v1.2.1/skills/codex-pet-2-cursor
   ```

   오프라인에서는 [스킬 ZIP](https://github.com/kimdwkimdw/codex-pet-2-cursor/releases/download/v1.2.1/codex-pet-2-cursor.zip)을 `~/.codex/skills/`에 푸세요. `CODEX_HOME`을 설정했다면 `$CODEX_HOME/skills/`를 사용하세요.

3. 새 대화를 여세요. 아래 문장에서 `Milo`를 설치한 v2 펫의 폴더명으로 바꾸세요.

   ```text
   $codex-pet-2-cursor Milo로 커서 앱을 새 폴더에 만들어 주세요.
   걷기와 구르기 포즈를 추가하고 버튼에 발끝이 닿는지 확인해 주세요.
   ```

[스킬](skills/codex-pet-2-cursor/SKILL.md)은 펫을 두 마리까지 지원합니다. 원본 이미지와 Codex의 펫 설정은 그대로 유지됩니다.

## Try Elsa without Codex

| Platform | Download |
| --- | --- |
| macOS 14 이상 · Apple Silicon 또는 Intel | [Universal ZIP](https://github.com/kimdwkimdw/codex-pet-2-cursor/releases/download/v1.2.1/ElsaCursor-macOS-universal.zip) |
| Windows 10 1703 이상 또는 11 · Intel 또는 AMD | [x64 EXE](https://github.com/kimdwkimdw/codex-pet-2-cursor/releases/download/v1.2.1/ElsaCursor-Windows-x64.exe) |
| Windows 11 Arm 기반 PC | [ARM64 EXE](https://github.com/kimdwkimdw/codex-pet-2-cursor/releases/download/v1.2.1/ElsaCursor-Windows-arm64.exe) |

Mac 앱은 로컬 서명만 했습니다. Apple 공증과 Windows 코드 서명은 받지 않았습니다. [SHA-256 확인](https://github.com/kimdwkimdw/codex-pet-2-cursor/releases/download/v1.2.1/SHA256SUMS)

1. Mac에서는 ZIP을 풀고 앱을 여세요. Windows에서는 EXE를 실행하세요.
2. 메뉴 막대나 알림 영역에서 고양이 아이콘을 누르세요.
3. **픽셀**, **리얼**, **함께** 중 하나를 선택하세요. 우클릭으로 일시 정지하거나 다시 시작할 수 있습니다.

![Mac과 Windows의 모의 창에서 닫기 버튼에 앞발을 얹는 Elsa](examples/elsa/contact.gif)

클릭은 커서 아래의 앱에 전달됩니다. Mac에서 일반 버튼까지 인식하려면 **시스템 설정 → 개인정보 보호 및 보안 → 손쉬운 사용**에서 Elsa Cursor를 허용하세요.

[조작법](examples/elsa/README.md) · [그림 제작 과정](examples/elsa/Artwork.md) · [Release Notes](releases/v1.2.1.md)

[MIT License](LICENSE)

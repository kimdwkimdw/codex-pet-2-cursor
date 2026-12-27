MINGW ?= $(if $(wildcard .build/toolchain/llvm-mingw/bin),.build/toolchain/llvm-mingw/bin/,)
WINFLAGS := -std=c++17 -O2 -Wall -Wextra -Werror -fno-exceptions -fno-rtti -DUNICODE -D_UNICODE -DNOMINMAX -D_WIN32_WINNT=0x0A00 -IShared -Wl,--no-insert-timestamp
WINLIBS := -static -municode -mwindows -s -lgdiplus -lshlwapi -lshell32 -lcomctl32 -lwinmm -lshcore -lwtsapi32 -lgdi32 -lole32
WINART := .build/windows/elsa.png .build/windows/elsa-realistic.png

.PHONY: windows windows-check
windows: dist/ElsaCursor-Windows-x64.exe dist/ElsaCursor-Windows-arm64.exe
windows-check: windows $(WINART) .build/windows/Smoke-x64.exe .build/windows/Smoke-arm64.exe
	magick compare -metric AE Assets/elsa.webp .build/windows/elsa.png null:
	magick compare -metric AE Assets/elsa-realistic.webp .build/windows/elsa-realistic.png null:

# Windows does not always include a WebP codec. Keep the full RGBA atlas in the exe.
.build/windows/%.png: Assets/%.webp
	mkdir -p .build/windows
	magick "$<" -strip "PNG32:$@"

dist/ElsaCursor-Windows-x64.exe .build/windows/Smoke-x64.exe: TRIPLE = x86_64-w64-mingw32
dist/ElsaCursor-Windows-arm64.exe .build/windows/Smoke-arm64.exe: TRIPLE = aarch64-w64-mingw32
.build/windows/Smoke-%.exe: Tests/WindowsSmoke.cpp Windows/Windows.mk Windows/Controls.h Windows/Artwork.h \
	Windows/Resource.h Shared/Motion.h Shared/Effects.h
	mkdir -p .build/windows
	$(MINGW)$(TRIPLE)-clang++ $(WINFLAGS) $< -static -municode -s -o $@

dist/ElsaCursor-Windows-%.exe: Windows/Main.cpp Windows/Artwork.h Windows/Controls.h Shared/Motion.h Shared/Effects.h \
	LICENSE Windows/ThirdPartyNotices.txt Windows/Resources.rc Windows/Elsa.ico Windows/Elsa.manifest Windows/Resource.h \
	$(WINART) Assets/ReachPixel.png Assets/ReachReal.png Assets/ActionsPixel.png Assets/ActionsReal.png Assets/Rooftop.png Assets/Meow.wav Windows/Windows.mk
	mkdir -p dist
	$(MINGW)$(TRIPLE)-windres -IWindows -I.build/windows -IAssets Windows/Resources.rc -o .build/windows/$*.o
	$(MINGW)$(TRIPLE)-clang++ $(WINFLAGS) Windows/Main.cpp .build/windows/$*.o $(WINLIBS) -o $@

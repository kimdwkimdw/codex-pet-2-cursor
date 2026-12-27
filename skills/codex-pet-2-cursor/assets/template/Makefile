APP := dist/Elsa Cursor.app
ARCH := $(shell uname -m)
SWIFTC := xcrun swiftc -swift-version 6 -import-objc-header Shared/Motion.h
NATIVE := $(SWIFTC) -target $(ARCH)-apple-macosx14.0
ifneq ($(wildcard /Applications/Xcode.app),)
export DEVELOPER_DIR ?= /Applications/Xcode.app/Contents/Developer
endif

.PHONY: build test smoke run zip bundle preview
build: .build/ElsaCursor
	plutil -lint Info.plist
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Resources"
	cp Info.plist "$(APP)/Contents/"
	cp LICENSE Assets/* "$(APP)/Contents/Resources/"
	cp .build/ElsaCursor "$(APP)/Contents/MacOS/"
	codesign --force --sign - --timestamp=none "$(APP)"
	codesign --verify --strict --all-architectures "$(APP)"

.build/ElsaCursor: .build/mac/arm64 .build/mac/x86_64
	xcrun lipo -create $^ -output $@
	xcrun lipo $@ -verify_arch arm64
	xcrun lipo $@ -verify_arch x86_64

.build/mac/%: $(wildcard Sources/*.swift) Shared/Motion.h Shared/Effects.h Makefile
	mkdir -p .build/mac
	$(SWIFTC) -target $*-apple-macosx14.0 -O -whole-module-optimization Sources/*.swift -o $@

test:
	mkdir -p .build
	$(NATIVE) Sources/Motion.swift Sources/Artwork.swift Tests/Checks.swift -o .build/Checks
	.build/Checks

smoke: build
	$(NATIVE) $(filter-out Sources/App.swift,$(wildcard Sources/*.swift)) Tests/Smoke.swift -o .build/Smoke
	.build/Smoke

run: build
	open "$(APP)"

zip: build
	ditto -c -k --norsrc --keepParent "$(APP)" dist/ElsaCursor-macOS-universal.zip

bundle: zip windows
	cd dist && zip -q -X -FS ../.build/ElsaCursor-macOS-Windows.zip \
		ElsaCursor-macOS-universal.zip ElsaCursor-Windows-x64.exe ElsaCursor-Windows-arm64.exe
	mv .build/ElsaCursor-macOS-Windows.zip dist/

preview:
	mkdir -p .build dist
	$(NATIVE) -O Sources/Motion.swift Sources/Artwork.swift Tools/Preview.swift Tools/Actions.swift -o .build/Preview
	.build/Preview | ffmpeg -loglevel error -y -f rawvideo -pixel_format rgba -video_size 1280x640 \
		-framerate 60 -i - -c:v libx264 -crf 16 -pix_fmt yuv420p -movflags +faststart .build/preview.mp4
	test "$$(ffprobe -v error -select_streams v:0 -show_entries stream=nb_frames -of csv=p=0 .build/preview.mp4)" = 1140
	mv .build/preview.mp4 dist/ElsaCursor-preview.mp4
	.build/Preview --close | ffmpeg -loglevel error -y -f rawvideo -pixel_format rgba -video_size 1280x640 \
		-framerate 60 -i - -c:v libx264 -crf 16 -pix_fmt yuv420p -movflags +faststart .build/close.mp4
	test "$$(ffprobe -v error -select_streams v:0 -show_entries stream=nb_frames -of csv=p=0 .build/close.mp4)" = 216
	mv .build/close.mp4 dist/ElsaCursor-close.mp4
	ffmpeg -loglevel error -y -i dist/ElsaCursor-close.mp4 -filter_complex \
		"fps=24,scale=880:-2:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=diff_mode=rectangle" \
		-loop 0 dist/ElsaCursor-close.gif
	.build/Preview --actions | ffmpeg -loglevel error -y -f rawvideo -pixel_format rgba -video_size 1280x640 \
		-framerate 60 -i - -c:v libx264 -crf 16 -pix_fmt yuv420p -movflags +faststart .build/actions.mp4
	test "$$(ffprobe -v error -select_streams v:0 -show_entries stream=nb_frames -of csv=p=0 .build/actions.mp4)" = 1734
	mv .build/actions.mp4 dist/ElsaCursor-actions.mp4
	ffmpeg -loglevel error -y -ss 21.9 -i dist/ElsaCursor-actions.mp4 -filter_complex \
		"fps=24,scale=808:-2:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=diff_mode=rectangle" \
		-loop 0 dist/ElsaCursor-buttons.gif

include Windows/Windows.mk

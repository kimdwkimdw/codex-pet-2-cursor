#!/bin/bash
# Run inside the generated project after "make preview".
set -euo pipefail
tools="$(cd "$(dirname "$0")" && pwd)"
if [[ -d /Applications/Xcode.app ]]; then
    export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
fi
xcrun swiftc -swift-version 6 -import-objc-header Shared/Motion.h -O \
    Sources/Motion.swift Sources/Artwork.swift "$tools/Demo.swift" -o .build/Demo
.build/Demo | ffmpeg -loglevel error -y -f rawvideo -pixel_format rgba -video_size 1280x720 \
    -framerate 60 -i - -i Assets/Meow.wav -filter_complex \
    '[0:v]split[movie][intro];[intro]trim=end_frame=360,fps=24,scale=848:-2:flags=lanczos,split[a][b];
     [a]palettegen[p];[b][p]paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle[gif]' \
    -map '[movie]' -map 1:a -af 'volume=3dB,adelay=16500,apad' -c:a aac -b:a 128k \
    -c:v libx264 -crf 16 -pix_fmt yuv420p -movflags +faststart -shortest .build/demo.mp4 \
    -map '[gif]' -loop 0 .build/demo.gif
test "$(ffprobe -v error -select_streams v:0 -show_entries stream=nb_frames -of csv=p=0 .build/demo.mp4)" = 1512
test "$(ffprobe -v error -count_frames -show_entries stream=nb_read_frames -of csv=p=0 .build/demo.gif)" = 144
mv .build/demo.mp4 dist/ElsaCursor-demo.mp4
mv .build/demo.gif dist/ElsaCursor-demo.gif

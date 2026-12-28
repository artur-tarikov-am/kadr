#!/bin/sh
# Draws docs/images/demo.gif. The windows on it and everything in them are made up. The overlay is the real one
# from Kadr/Overlay, driven by mouse and key events.
#
# Needs ffmpeg and a running Kadr with Allow Agents (MCP) on: it takes the pictures of the windows.
set -eu

cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

swift build -c release
pictures=.build/release/pictures

# Opens a made-up window behind all others and photographs it: photograph <file> <window> [<picture>]
photograph() {
  file=$1
  shift
  "$pictures" "$@" > "$work/id" &
  sleep 2
  echo '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"take_screenshot","arguments":{"window_id":'"$(cat "$work/id")"'}}}' \
    | /Applications/Kadr.app/Contents/MacOS/Kadr mcp | grep -o '/[^"]*\.png' > "$work/path"
  kill $!
  wait $! 2>/dev/null || true
  mv "$(cat "$work/path")" "$work/$file"
}

photograph invoices.png invoices
"$pictures" copied "$work" > "$work/copied.png"
photograph letter.png letter
photograph letter-with-picture.png letter "$work/copied.png"

"$pictures" movie "$work" \
  | ffmpeg -v error -y -f rawvideo -pixel_format rgb0 -video_size 1560x936 -framerate 25 -i - \
      -filter_complex "split[a][b];[a]palettegen=stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" \
      ../../docs/images/demo.gif

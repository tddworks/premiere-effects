#!/bin/sh
# Record a booted simulator into assets/recordings. Perform the gestures while it runs.
# Usage: record.sh <simulator-udid> <effect-name> [seconds]
set -eu
[ $# -ge 2 ] || { echo "usage: record.sh <simulator-udid> <effect-name> [seconds]" >&2; exit 64; }
root=$(cd "$(dirname "$0")" && cd "$(git rev-parse --show-toplevel)" && pwd)
raw=$(mktemp -d)/recording.mov
trap 'rm -rf "$(dirname "$raw")"' EXIT
xcrun simctl io "$1" recordVideo --codec h264 --force "$raw" &
recorder=$!
sleep "$(( ${3:-10} + 1 ))"
kill -INT "$recorder"
wait "$recorder" || true
mkdir -p "$root/assets/recordings"
# The first second shows the recorder starting.
ffmpeg -v error -y -ss 1 -i "$raw" -vf "fps=60,scale=720:-2" -c:v libx264 -crf 22 -preset slow \
    -pix_fmt yuv420p -movflags +faststart -an "$root/assets/recordings/$2.mp4"
echo "$root/assets/recordings/$2.mp4"

#!/bin/sh
# Lay out nine evenly spaced frames of a video in one image.
# Usage: frames.sh <video> <output.png> [start seconds] [length in seconds]
set -eu
[ $# -ge 2 ] || { echo "usage: frames.sh <video> <output.png> [start] [length]" >&2; exit 64; }
start=${3:-0}
total=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$1")
length=${4:-$(echo "$total - $start" | bc -l)}
rate=$(echo "9 / $length" | bc -l)
ffmpeg -v error -y -ss "$start" -t "$length" -i "$1" \
    -vf "fps=$rate,scale=800:-1,tile=3x3" -frames:v 1 "$2"
echo "$2"

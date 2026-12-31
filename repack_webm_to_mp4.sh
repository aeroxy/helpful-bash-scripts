#!/usr/bin/env bash
# Repack a WebM into MP4 without re-encoding. Writes <name>.mp4 next to the
# input, never overwrites an existing file, and leaves the input untouched.
#   usage: repack_webm_to_mp4.sh <video.webm>
set -euo pipefail

if [ $# -ne 1 ]; then
  echo "usage: $(basename "$0") <video.webm>" >&2
  exit 2
fi

in=$1
case $in in
  *.webm|*.WEBM) ;;
  *) echo "error: not a .webm file: $in" >&2; exit 2 ;;
esac
if [ ! -f "$in" ]; then
  echo "error: no such file: $in" >&2
  exit 2
fi
out="${in%.*}.mp4"

smear -hide_banner -v error -n -i "$in" \
  -map 0:v:0 -map '0:a?' \
  -c copy -movflags +faststart \
  "$out"

echo "repacked: $out"

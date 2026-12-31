#!/usr/bin/env bash
# Re-encode a video to H.265 (HEVC). Writes <name>_h265.<ext> next to the input
# (.mp4 for a .webm input), replacing an earlier one, and leaves the input
# untouched.
#   usage: convert_to_h265.sh <video>
set -euo pipefail

CRF=23        # x265 quality: lower is better and bigger. 23 is roughly x264's 18-20.
PRESET=slow

if [ $# -ne 1 ]; then
  echo "usage: $(basename "$0") <video>" >&2
  exit 2
fi

in=$1
if [ ! -f "$in" ]; then
  echo "error: no such file: $in" >&2
  exit 2
fi

base=$(basename "$in")
case $base in
  *.*) ;;
  *) echo "error: $base has no extension, so the output format is unknown" >&2; exit 2 ;;
esac
name=${base%.*}
ext=${base##*.}
# WebM cannot hold HEVC, so those inputs are written as mp4.
case $ext in
  webm|WEBM) ext=mp4 ;;
esac
out="$(dirname "$in")/${name}_h265.$ext"

# Only mp4/mov containers understand faststart and the hvc1 tag. hvc1 is what
# QuickTime, Safari and iOS need to play HEVC; without it they refuse the file.
# Left unquoted below on purpose, so it expands to arguments or to none.
container=""
case $ext in
  mp4|MP4|mov|MOV|m4v|M4V) container="-tag:v hvc1 -movflags +faststart" ;;
esac

# The pixel format is left alone, so a 10-bit source stays 10-bit. The audio is
# copied rather than re-encoded, so it is bit-identical to the input.
smear -hide_banner -v error -stats -y -i "$in" \
  -map 0:v:0 -map '0:a?' \
  -c:v libx265 -preset "$PRESET" -crf "$CRF" \
  -c:a copy $container \
  "$out"

# wc -c rather than stat, whose flags differ between macOS and Linux.
in_bytes=$(wc -c < "$in")
out_bytes=$(wc -c < "$out")
awk -v a="$in_bytes" -v b="$out_bytes" -v f="$out" 'BEGIN {
  printf "%.1f MB -> %.1f MB (%.0f%%): %s\n", a / 1e6, b / 1e6, 100 * b / a, f
}'

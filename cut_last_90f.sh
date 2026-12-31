#!/usr/bin/env bash
# Remove the last 90 video frames from a video without re-encoding it. Writes
# <name>_trimmed.<ext> next to the input, replacing an earlier one, and leaves
# the input untouched.
#   usage: cut_last_90f.sh <video>
set -euo pipefail

FRAMES=90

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
out="$(dirname "$in")/${name}_trimmed.$ext"

# One timestamp per video packet (one frame each), sorted into display order, so
# nothing has to be decoded. The timestamp of the first dropped frame is where the
# audio has to end, which also holds for variable-frame-rate video.
ts=$(ffprobe -v error -select_streams v:0 \
  -show_entries packet=pts_time -of csv=p=0 "$in" | awk -F, 'NF { print $1 }' | sort -n)
case $ts in
  *N/A*) echo "error: $base has frames without timestamps" >&2; exit 1 ;;
esac
total=$(printf '%s\n' "$ts" | awk 'NF { n++ } END { print n + 0 }')
keep=$((total - FRAMES))
if [ "$keep" -le 0 ]; then
  echo "error: $base has $total frames, so removing $FRAMES would leave nothing" >&2
  exit 1
fi
start=$(printf '%s\n' "$ts" | sed -n 1p)
cut=$(printf '%s\n' "$ts" | sed -n "$((keep + 1))p")
duration=$(awk -v a="$start" -v b="$cut" 'BEGIN { printf "%.6f", b - a }')

# Only mp4/mov containers understand faststart. Left unquoted below on purpose,
# so it expands to two arguments or none.
faststart=""
case $ext in
  mp4|MP4|mov|MOV|m4v|M4V) faststart="-movflags +faststart" ;;
esac

# Streams are copied, so quality is unchanged. With B-frames (common in H.264 and
# HEVC) packets are stored out of display order, so the last few kept frames can
# differ by a frame or two. The audio ends within one audio frame of the cut.
smear -hide_banner -v error -y -i "$in" \
  -map 0:v:0 -map '0:a?' \
  -frames:v "$keep" -t "$duration" \
  -c copy $faststart \
  "$out"

echo "kept $keep of $total frames ($duration s): $out"

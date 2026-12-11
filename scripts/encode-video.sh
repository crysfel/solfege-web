#!/usr/bin/env bash
# Builds the web and App Store versions of the gameplay recording.
#   Usage: scripts/encode-video.sh [source.mov]   (default: videos/solfege-video.mov)
#
# Outputs
#   videos/hero.mp4, videos/hero.webm   - 1400px wide with audio (page starts it muted)
#   videos/hero-poster.jpg              - first frame, shown while the video loads
#   appstore/app-preview.mp4            - 1920x886 landscape, 30 fps, H.264 + AAC (not deployed)
set -euo pipefail
cd "$(dirname "$0")/.."

SRC="${1:-videos/solfege-video.mov}"
[ -f "$SRC" ] || { echo "Source not found: $SRC" >&2; exit 1; }
mkdir -p videos appstore

DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$SRC")
echo "Source: $SRC (${DUR}s)"

# --- Web: H.264 MP4 (all browsers) -------------------------------------------
ffmpeg -v error -stats -y -i "$SRC" \
  -vf "scale=1400:-2:flags=lanczos,fps=30,format=yuv420p" \
  -c:v libx264 -preset slow -crf 26 -profile:v high -level 4.0 \
  -c:a aac -b:a 96k -ac 2 -movflags +faststart videos/hero.mp4

# --- Web: VP9 WebM (smaller, Chrome/Firefox/Edge) ----------------------------
ffmpeg -v error -stats -y -i "$SRC" \
  -vf "scale=1400:-2:flags=lanczos,fps=30" \
  -c:v libvpx-vp9 -b:v 0 -crf 46 -row-mt 1 -deadline good -cpu-used 2 \
  -c:a libopus -b:a 80k -ac 2 videos/hero.webm

# --- Poster -----------------------------------------------------------------
ffmpeg -v error -y -i "$SRC" -frames:v 1 -vf "scale=1400:-2:flags=lanczos" -q:v 4 videos/hero-poster.jpg

# --- App Store preview -------------------------------------------------------
# Spec: 1920x886 (6.5"/6.9" landscape), <=30 fps, H.264 High, stereo AAC 256k, 15-30 s.
ffmpeg -v error -stats -y -i "$SRC" -t 30 \
  -vf "scale=1920:886:flags=lanczos,setsar=1,fps=30,format=yuv420p" \
  -c:v libx264 -preset slow -crf 18 -profile:v high -level 4.0 \
  -c:a aac -b:a 256k -ar 48000 -ac 2 \
  -movflags +faststart appstore/app-preview.mp4

ls -lh videos/hero.* appstore/app-preview.mp4
if awk "BEGIN{exit !($DUR < 15)}"; then
  echo "WARNING: source is ${DUR}s. App Store previews must be 15-30 s; App Store Connect will reject this one." >&2
fi

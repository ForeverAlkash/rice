#!/bin/bash
# Thunar "Convert > <fmt>" action: $1 = target format, the rest are files.
# Batch — select as many as you like; output lands next to each original.
shopt -s nullglob
fmt="$1"; shift
FILES=("$@")
failed=0

for f in "${FILES[@]}"; do
  out="${f%.*}.$fmt"
  case "$fmt" in
    mp3)  ffmpeg -hide_banner -loglevel error -y -i "$f" -vn -b:a 320k "$out" ;;
    ogg)  ffmpeg -hide_banner -loglevel error -y -i "$f" -vn -q:a 6 "$out" ;;
    flac) ffmpeg -hide_banner -loglevel error -y -i "$f" -vn "$out" ;;
    wav)  ffmpeg -hide_banner -loglevel error -y -i "$f" -vn "$out" ;;
    mp4)  ffmpeg -hide_banner -loglevel error -y -i "$f" -c:v libx264 -crf 20 -c:a aac -b:a 192k -movflags +faststart "$out" ;;
    mkv)  ffmpeg -hide_banner -loglevel error -y -i "$f" -c copy "$out" ;;
    webm) ffmpeg -hide_banner -loglevel error -y -i "$f" -c:v libvpx-vp9 -crf 34 -b:v 0 -c:a libopus -b:a 128k "$out" ;;
    mov)  ffmpeg -hide_banner -loglevel error -y -i "$f" -c:v libx264 -crf 20 -c:a aac "$out" ;;
    png)  ffmpeg -hide_banner -loglevel error -y -i "$f" "$out" ;;
    jpg)  ffmpeg -hide_banner -loglevel error -y -i "$f" -q:v 2 "$out" ;;
    webp) ffmpeg -hide_banner -loglevel error -y -i "$f" "$out" ;;
    gif)  ffmpeg -hide_banner -loglevel error -y -i "$f" -vf "fps=15,scale=640:-1:flags=lanczos" "$out" ;;
    pdf)
      # img2pdf embeds losslessly; ffmpeg would re-encode the image
      if command -v img2pdf >/dev/null; then img2pdf "$f" -o "$out"
      else ffmpeg -hide_banner -loglevel error -y -i "$f" "$out"; fi
      ;;
    *) exit 1 ;;
  esac
  if (( $? )); then
    failed=1
    notify-send -u critical "Convert" "Failed: $f"
  fi
done

(( failed )) || notify-send "Convert" "Done: ${#FILES[@]} file(s) -> $fmt"

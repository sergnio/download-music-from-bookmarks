#!/usr/bin/env bash
# Rename files in ~/Documents/sergnio/music from "<video title> [<id>]_clip.ext"
# to "<bookmark name>.<ext>" using Vivaldi's music folder.
# Portable for bash 3.2 (macOS) — uses a tmp lookup file instead of assoc arrays.

set -u
BOOKMARKS="$HOME/Library/Application Support/Vivaldi/Default/Bookmarks"
DIR="$HOME/Music/bookmarks-downloads"
MAP=$(mktemp)
trap 'rm -f "$MAP"' EXIT

# Build "videoId<TAB>bookmark name" lookup
while IFS=$'\t' read -r url name; do
  vid=""
  if [[ "$url" == *"looptube.io"* ]]; then
    vid=$(sed -nE 's/.*[?&]videoId=([^&]+).*/\1/p' <<<"$url")
  elif [[ "$url" == *"youtu.be/"* ]]; then
    vid=$(sed -nE 's#.*youtu\.be/([^?&#]+).*#\1#p' <<<"$url")
  elif [[ "$url" == *"youtube.com/watch"* ]]; then
    vid=$(sed -nE 's/.*[?&]v=([^&]+).*/\1/p' <<<"$url")
  fi
  [[ -z "$vid" ]] && continue
  if grep -q "^${vid}	" "$MAP" 2>/dev/null; then
    echo "  (collision) videoId $vid already mapped, ignoring extra: $name"
    continue
  fi
  printf '%s\t%s\n' "$vid" "$name" >> "$MAP"
done < <(jq -r '
  [.. | objects | select(.type=="folder" and (.name|ascii_downcase)=="music")
   | .children[]? | select(.type=="url") | [.url, .name] | @tsv] | .[]' "$BOOKMARKS")

shopt -s nullglob
for f in "$DIR"/*_clip.*; do
  base=$(basename "$f")
  ext="${base##*.}"
  vid=$(sed -nE 's/.*\[([A-Za-z0-9_-]{6,})\]_clip\.[^.]+$/\1/p' <<<"$base")
  if [[ -z "$vid" ]]; then
    echo "  no id parsed: $base"
    continue
  fi
  new=$(awk -F'\t' -v v="$vid" '$1==v {print $2; exit}' "$MAP")
  if [[ -z "$new" ]]; then
    echo "  no bookmark for id $vid: $base"
    continue
  fi
  safe=$(printf '%s' "$new" | tr '/:' '__' )
  target="$DIR/$safe.$ext"
  if [[ "$f" == "$target" ]]; then continue; fi
  if [[ -e "$target" ]]; then
    echo "  target exists, skipping: $safe.$ext"
    continue
  fi
  mv -v "$f" "$target"
done

echo "Done."

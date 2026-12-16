#!/usr/bin/env bash
# Downloads audio for every bookmark in the Vivaldi "music" folder.
# - looptube.io links → clip from start to end
# - youtu.be / youtube.com with ?t= → clip from t to end of video
# - plain video URLs → full audio
# - channel/playlist URLs → skipped (logged)

set -u
BOOKMARKS="$HOME/Library/Application Support/Vivaldi/Default/Bookmarks"
OUT="$HOME/Music/bookmarks-downloads"
STATE_DIR="$HOME/Library/Application Support/music-bookmarks"
DOWNLOADED_LOG="$STATE_DIR/downloaded.tsv"
KEEP_LOCAL="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/keep-local.txt"
mkdir -p "$OUT" "$STATE_DIR"
touch "$DOWNLOADED_LOG"
cd "$OUT"

# Extract every URL + bookmark name from the "music" folder
urls=(); names=()
while IFS=$'\t' read -r url name; do
  urls+=("$url")
  names+=("$name")
done < <(jq -r '
  [.. | objects | select(.type=="folder" and (.name|ascii_downcase)=="music")
   | .children[]? | select(.type=="url") | [.url, .name] | @tsv] | .[]' "$BOOKMARKS")

total=${#urls[@]}
echo "Found $total bookmarks"

i=0
for url in "${urls[@]}"; do
  bookmark_name="${names[$i]}"
  i=$((i+1))
  echo ""
  echo "[$i/$total] $url"

  vid=""; start=""; end=""

  if [[ "$url" == *"looptube.io"* ]]; then
    vid=$(   sed -nE 's/.*[?&]videoId=([^&]+).*/\1/p' <<<"$url")
    start=$( sed -nE 's/.*[?&]start=([0-9.]+).*/\1/p' <<<"$url")
    end=$(   sed -nE 's/.*[?&]end=([0-9.]+).*/\1/p'   <<<"$url")
  elif [[ "$url" == *"youtu.be/"* || "$url" == *"youtube.com/watch"* ]]; then
    if [[ "$url" == *"youtu.be/"* ]]; then
      vid=$(sed -nE 's#.*youtu\.be/([^?&#]+).*#\1#p' <<<"$url")
    else
      vid=$(sed -nE 's/.*[?&]v=([^&]+).*/\1/p' <<<"$url")
    fi
    start=$(sed -nE 's/.*[?&]t=([0-9]+).*/\1/p' <<<"$url")
  else
    echo "  skip (not a single video URL)"
    continue
  fi

  if [[ -z "$vid" ]]; then
    echo "  skip (no video id parsed)"
    continue
  fi

  if grep -q "^${vid}	" "$KEEP_LOCAL" 2>/dev/null; then
    echo "  skip (keep-local.txt: local copy is the keeper)"
    continue
  fi

  key="${vid}|${start}|${end}"
  if grep -qF "$key	" "$DOWNLOADED_LOG" 2>/dev/null; then
    echo "  skip (already downloaded: $key)"
    continue
  fi

  yturl="https://www.youtube.com/watch?v=$vid"
  safe_name=$(printf '%s' "$bookmark_name" | tr '/:' '__')
  args=(-f bestaudio --no-overwrites -o "${safe_name} [%(id)s]_clip.%(ext)s")

  if [[ -n "$start" && -n "$end" ]]; then
    args+=(--download-sections "*${start}-${end}" --force-keyframes-at-cuts)
  elif [[ -n "$start" ]]; then
    args+=(--download-sections "*${start}-inf" --force-keyframes-at-cuts)
  fi

  if yt-dlp "${args[@]}" "$yturl"; then
    printf '%s\t%s\n' "$key" "$(date '+%Y-%m-%d %H:%M:%S')" >> "$DOWNLOADED_LOG"
  else
    echo "  FAILED: $yturl"
  fi
done

echo ""
echo "Done. Files in $OUT"
unset i total

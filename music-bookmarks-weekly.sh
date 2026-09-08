#!/usr/bin/env bash
# Runs the music-bookmarks download+rename pipeline once every 7 days.
# Invoked daily by launchd; skips if it already ran within the last week
# so a missed day (sleep, laptop off) is caught by the next day's run.

set -u
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE_DIR="$HOME/Library/Application Support/music-bookmarks"
MARKER="$STATE_DIR/last-run"
mkdir -p "$STATE_DIR"

if [[ -f "$MARKER" ]]; then
  last=$(stat -f %m "$MARKER")
  now=$(date +%s)
  age=$(( (now - last) / 86400 ))
  if (( age < 7 )); then
    echo "$(date '+%Y-%m-%d %H:%M:%S') skip (last run $age day(s) ago)"
    exit 0
  fi
fi

echo "$(date '+%Y-%m-%d %H:%M:%S') running download-music-bookmarks.sh"
"$DIR/download-music-bookmarks.sh"

touch "$MARKER"
echo "$(date '+%Y-%m-%d %H:%M:%S') done"

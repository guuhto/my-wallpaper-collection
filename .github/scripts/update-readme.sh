#!/usr/bin/env bash
#
# update-readme.sh — regenerate README.md for my-wallpaper-collection.
#
# Layout it expects
#   static-wallpapers/<theme>/*.jpg|png|...   -> shown as a thumbnail grid
#   live-wallpapers/<theme>/*.mp4             -> shown as a table (GitHub can't
#                                                embed videos in a README)
#   Any new <theme> folder shows up automatically.
#
# When it runs
#   Automatically: .github/workflows/update-readme.yml runs it on every push to
#   main and commits the new README, so you never have to remember.
#   Manually (to preview before pushing):
#     bash .github/scripts/update-readme.sh      # from anywhere inside the repo
#
# File naming the script relies on
#   Static: Character_Description_Wallpaper.png  -> caption "Character Description"
#   Live:   Character_Description_1920x1080.mp4  -> resolution read from the name

set -u
shopt -s nullglob nocaseglob

# Always work from the repository root.
cd "$(git rev-parse --show-toplevel)" || exit 1

# ---------------------------------------------------------------------------
# Settings
# ---------------------------------------------------------------------------
COLS=3               # thumbnails per row
THUMB_WIDTH=260      # wallpapers are wide, so fix the width instead of height
STATIC_EXTS=(jpg jpeg png webp)

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

# title_case NAME   "asa-mitaka" -> "Asa Mitaka"
title_case() {
  echo "$1" | tr '-' ' ' | awk '{for (i = 1; i <= NF; i++) $i = toupper(substr($i,1,1)) substr($i,2)} 1'
}

# display_name FILE
#   Strip the extension, the "_Wallpaper" suffix and a trailing resolution,
#   then turn underscores into spaces.
#   "Reze_Flower_Beach_3840x2160.mp4" -> "Reze Flower Beach"
display_name() {
  local base="${1%.*}"
  base="${base%_Wallpaper}"
  base=$(echo "$base" | sed -E 's/_[0-9]{3,4}x[0-9]{3,4}$//')
  echo "${base//_/ }"
}

# resolution FILE   "Reze_Flower_Beach_3840x2160.mp4" -> "3840x2160" (or "-")
resolution() {
  local res
  res=$(echo "$1" | grep -oE '[0-9]{3,4}x[0-9]{3,4}' | tail -1)
  echo "${res:--}"
}

# url_encode PATH   percent-encode characters that break Markdown links
url_encode() {
  printf '%s' "$1" | sed -e 's/%/%25/g' -e 's/ /%20/g' -e 's/"/%22/g' -e 's/#/%23/g'
}

# list_static DIR   static images in DIR, sorted case-insensitively
list_static() {
  local ext file
  for ext in "${STATIC_EXTS[@]}"; do
    for file in "$1"/*."$ext"; do echo "$file"; done
  done | sort -f
}

# count_files PATTERN...   how many files the globs expand to
count_files() { echo $#; }

# ---------------------------------------------------------------------------
# Totals (for the header)
# ---------------------------------------------------------------------------
static_total=0
for theme in static-wallpapers/*/; do
  static_total=$((static_total + $(list_static "${theme%/}" | wc -l)))
done
live_total=$(count_files live-wallpapers/*/*.mp4)

# ---------------------------------------------------------------------------
# Write README.md
# ---------------------------------------------------------------------------
{
  echo "# 🎨 My Wallpaper Collection"
  echo
  echo "A personal collection of desktop wallpapers — **$static_total static** and **$live_total live**."
  echo

  # Table of contents with a count per theme.
  echo "## 📂 Contents"
  echo
  for theme in static-wallpapers/*/; do
    key=$(basename "$theme")
    echo "- [🖼️ Static · $(title_case "$key")](#static-$key) ($(list_static "${theme%/}" | wc -l))"
  done
  for theme in live-wallpapers/*/; do
    key=$(basename "$theme")
    echo "- [🎞️ Live · $(title_case "$key")](#live-$key) ($(count_files "$theme"*.mp4))"
  done
  echo

  # Static: thumbnail grid per theme. Explicit <a id> anchors keep the
  # table-of-contents links stable regardless of how GitHub slugs headings.
  echo "# 🖼️ Static Wallpapers"
  echo
  for theme in static-wallpapers/*/; do
    key=$(basename "$theme")
    echo "<a id=\"static-$key\"></a>"
    echo "## $(title_case "$key")"
    echo
    echo "<table>"
    i=0
    while IFS= read -r file; do
      [ -z "$file" ] && continue
      link=$(url_encode "$file")
      [ $((i % COLS)) -eq 0 ] && echo "<tr>"
      echo "<td align=\"center\" valign=\"top\" width=\"33%\">" \
           "<a href=\"$link\"><img src=\"$link\" width=\"$THUMB_WIDTH\"></a>" \
           "<br><sub>$(display_name "$(basename "$file")")</sub></td>"
      i=$((i + 1))
      [ $((i % COLS)) -eq 0 ] && echo "</tr>"
    done < <(list_static "${theme%/}")
    [ $((i % COLS)) -ne 0 ] && echo "</tr>"   # close an incomplete last row
    echo "</table>"
    echo
  done

  # Live: one table per theme with resolution and size.
  echo "# 🎞️ Live Wallpapers"
  echo
  echo "MP4 videos — click a name to preview or download."
  echo
  for theme in live-wallpapers/*/; do
    key=$(basename "$theme")
    echo "<a id=\"live-$key\"></a>"
    echo "## $(title_case "$key")"
    echo
    echo "| Wallpaper | Resolution | Size |"
    echo "|---|---|---|"
    for file in "$theme"*.mp4; do
      name=$(basename "$file")
      size_mb=$(du -m "$file" | cut -f1)
      echo "| [$(display_name "$name")]($(url_encode "$file")) | $(resolution "$name") | ${size_mb} MB |"
    done
    echo
  done

  echo "## 🔄 Updating"
  echo
  echo "Drop new files into the right theme folder and push. A GitHub Action runs"
  echo "\`.github/scripts/update-readme.sh\` on every push and commits the refreshed README."
  echo "New theme folders are picked up automatically."
  echo
  echo "---"
  echo
  echo "<sub>Wallpapers I use on KDE Plasma (NixOS). All rights belong to their original artists."
  echo "This README is generated by \`.github/scripts/update-readme.sh\`.</sub>"
} > README.md

echo "Updated README.md: $static_total static, $live_total live."

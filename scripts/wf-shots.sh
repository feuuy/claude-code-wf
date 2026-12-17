#!/usr/bin/env bash
# Prepares matrix screenshots for Product QA: hashes, smaller model copies and
# the list of shots that need a model's eyes.
# Usage:
#   wf-shots.sh prep <dir> [<prev-dir>]
#   wf-shots.sh pairs <dir> <concept-dir>
# <dir> holds the PNGs, named <page>__<state>__<390|1440>__<light|dark>.png.
# Writes into <dir>:
#   manifest.tsv  shot, sha256, width, height (one row per original PNG)
#   model/        copies to open: 1440 shots resized to 1152 wide, 390 shots kept;
#                 a copy taller than 1568 is split into tiles of at most 1568 high
#                 with 64px overlap, named <shot>__t<n>.png
#   review.txt    absolute paths of the model copies and tiles to open
#   carried.tsv   shot, score, open finding IDs of shots not sent again
#   blank.txt     shots that are one flat colour (also listed on stdout)
# With <prev-dir>, a shot is carried only when its sha256 equals the one in
# <prev-dir>/manifest.tsv and <prev-dir>/scores.tsv has a score for it (a row
# whose score is not "-"). Every other shot goes to review.txt, and so does every
# shot of its page (the name before the first "__").
# scores.tsv (written by Product QA): shot, score or "-", open finding IDs
# comma-separated or "-"; the shot name has no .png.
# pairs: for every concept still in <concept-dir> named like a shot in <dir>,
# writes <dir>/pairs/<shot>.png: the still on the left, the build on the right,
# a 16px grey gap between, each scaled to 800 wide (390 shots kept) and cut to
# the top 1568px. Writes <dir>/pairs.txt (pair paths) and <dir>/unpaired.txt
# (stills with no shot of that name). No scoring.
# Needs ImageMagick 7 (magick) and sha256sum.
set -euo pipefail

width_1440=1152 max_h=1568 overlap=64

die() { echo "wf-shots: $*" >&2; exit 1; }
usage() { sed -n '2,/^set -/p' "$0" | sed '$d; s/^# \{0,1\}//' >&2; exit "${1:-2}"; }

# tiles <resized png> <name> <out dir>: one copy, or overlapping tiles when tall.
tiles() {
  local src=$1 name=$2 out=$3 h='' y=0 n=1 w=''
  read -r w h < <(magick "$src" -format '%w %h\n' info:)
  [[ -n $h ]] || return 1
  if ((h <= max_h)); then
    cp -- "$src" "$out/$name.png" || return 1
    echo "$out/$name.png"
    return
  fi
  while :; do
    magick "$src" -crop "${w}x${max_h}+0+$y" +repage "$out/${name}__t$n.png" || return 1
    echo "$out/${name}__t$n.png"
    ((y + max_h >= h)) && break
    y=$((y + max_h - overlap)) n=$((n + 1))
  done
}

prep() {
  local dir=$1 prev=${2:-} f name hash w h flat tmp
  [[ -d $dir ]] || die "not a directory: $dir"
  dir=$(cd "$dir" && pwd -P)
  [[ -z $prev ]] || [[ -d $prev ]] || die "not a directory: $prev"
  command -v magick >/dev/null || die "ImageMagick 7 (magick) is required"
  command -v sha256sum >/dev/null || die "sha256sum is required"

  local -a shots=()
  for f in "$dir"/*.png; do [[ -e $f ]] && shots+=("$f"); done
  ((${#shots[@]})) || die "no PNG files in $dir"

  # Read every shot before touching any output, so a bad PNG leaves the folder as it was.
  declare -A hash_of=() blank=() prev_hash=() prev_row=() dirty_page=()
  local manifest='' blanks=''
  for f in "${shots[@]}"; do
    name=$(basename -- "$f" .png)
    read -r w h flat < <(magick "$f" -format '%w %h %[standard-deviation]\n' info:) || die "cannot read $f"
    hash=$(sha256sum -- "$f" | cut -d' ' -f1)
    hash_of[$name]=$hash
    manifest+=$(printf '%s\t%s\t%s\t%s' "$name" "$hash" "$w" "$h")$'\n'
    if [[ $flat == 0 ]]; then
      blank[$name]=1
      blanks+=$name$'\n'
    fi
  done

  # A failed resize or tiling removes every output, so a partial run cannot serve as <prev-dir>.
  fail() {
    rm -rf -- "$dir/model" "$dir/manifest.tsv" "$dir/blank.txt" "$dir/review.txt" "$dir/carried.tsv"
    die "$1; removed the partial outputs in $dir"
  }
  rm -rf -- "$dir/model"
  mkdir -p "$dir/model"
  printf '%s' "$manifest" >"$dir/manifest.tsv"; printf '%s' "$blanks" >"$dir/blank.txt"
  : >"$dir/review.txt"; : >"$dir/carried.tsv"
  tmp=$(mktemp -d -t wf-shots.XXXXXX)
  # shellcheck disable=SC2064 # expand now: tmp is local and gone by exit
  trap "rm -rf -- $(printf %q "$tmp")" EXIT

  if [[ -n $prev && -f $prev/manifest.tsv && -f $prev/scores.tsv ]]; then
    while IFS=$'\t' read -r name hash _; do prev_hash[$name]=$hash; done <"$prev/manifest.tsv"
    local row score
    while IFS= read -r row; do
      IFS=$'\t' read -r name score _ <<<"$row"
      [[ -n $name && -n $score && $score != - ]] && prev_row[$name]=$row
    done <"$prev/scores.tsv"
  fi

  # A shot is carried when nothing about it changed; a page with any sent shot is sent whole.
  declare -A carry=()
  for f in "${shots[@]}"; do
    name=$(basename -- "$f" .png)
    if [[ ${prev_hash[$name]:-} == "${hash_of[$name]}" && -n ${prev_row[$name]:-} && -z ${blank[$name]:-} ]]; then
      carry[$name]=1
    else
      dirty_page[${name%%__*}]=1
    fi
  done

  local sent=0 kept=0 copies=0 copy
  for f in "${shots[@]}"; do
    name=$(basename -- "$f" .png)
    if [[ -n ${carry[$name]:-} && -z ${dirty_page[${name%%__*}]:-} ]]; then
      printf '%s\n' "${prev_row[$name]}" >>"$dir/carried.tsv"
      kept=$((kept + 1))
      continue
    fi
    sent=$((sent + 1))
    read -r w _ < <(magick "$f" -format '%w %h\n' info:) || fail "cannot read $f"
    if ((w == 1440)); then
      magick "$f" -resize "${width_1440}x" "$tmp/r.png" || fail "cannot resize $f"
    else
      cp -- "$f" "$tmp/r.png" || fail "cannot copy $f"
    fi
    tiles "$tmp/r.png" "$name" "$dir/model" >"$tmp/list" || fail "cannot tile $f"
    while IFS= read -r copy; do
      echo "$copy" >>"$dir/review.txt"
      copies=$((copies + 1))
    done <"$tmp/list"
  done

  echo "wf-shots: ${#shots[@]} shots, $sent to review ($copies images), $kept carried"
  if [[ -s $dir/blank.txt ]]; then
    echo "wf-shots: blank shots (one flat colour):"
    sed 's/^/  /' "$dir/blank.txt"
  fi
}

pairs() {
  local dir=$1 concept=$2 f name w out n=0
  [[ -d $dir ]] || die "not a directory: $dir"
  [[ -d $concept ]] || die "not a directory: $concept"
  command -v magick >/dev/null || die "ImageMagick 7 (magick) is required"
  dir=$(cd "$dir" && pwd -P)
  rm -rf -- "$dir/pairs"
  mkdir -p "$dir/pairs"
  : >"$dir/pairs.txt"; : >"$dir/unpaired.txt"
  for f in "$concept"/*.png; do
    [[ -e $f ]] || continue
    name=$(basename -- "$f" .png)
    if [[ ! -f $dir/$name.png ]]; then
      echo "$name" >>"$dir/unpaired.txt"
      continue
    fi
    read -r w _ < <(magick "$dir/$name.png" -format '%w %h\n' info:) || die "cannot read $dir/$name.png"
    if ((w > 800)); then w=800; fi
    out=$dir/pairs/$name.png
    magick \( "$f" -resize "${w}x" -crop "${w}x${max_h}+0+0" +repage \) \
      \( -size 16x1 xc:'#888' \) \
      \( "$dir/$name.png" -resize "${w}x" -crop "${w}x${max_h}+0+0" +repage \) \
      -background '#888' -gravity north +append "$out" || die "cannot pair $name"
    echo "$out" >>"$dir/pairs.txt"
    n=$((n + 1))
  done
  echo "wf-shots: $n pairs, $(grep -c . "$dir/unpaired.txt") stills without a shot"
}

case ${1:-} in
  pairs) (($# == 3)) || usage; pairs "${@:2}" ;;
  prep) (($# == 2 || $# == 3)) || usage; prep "${@:2}" ;;
  -h | --help | help) usage 0 ;;
  *) usage ;;
esac

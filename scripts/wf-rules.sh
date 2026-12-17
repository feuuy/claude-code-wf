#!/usr/bin/env bash
# Static rule check for UI source and concept stills (wf:standards references/ui.md; wf:verify UI evidence).
# Usage: wf-rules.sh [<project-dir>]      (default: the current directory)
# Prints one line per finding: <file>:<line>: <rule>: <message>. Exit 0 clean, 2 findings, 1 usage or scan error.
# Rules:
#   font-cdn       a font CDN (Google Fonts, Typekit, Bunny and others); self-host from Fontsource
#   remote-image   an <img>/<Image> src or CSS url() pointing at http(s); vendor the file
#   inline-svg     <svg> in source outside the allowlist: components/ui, components/charts,
#                  icons folders, plus globs in .wf-rules-allow (one per line, matched against the
#                  relative path). Concept stills are checked too: a still that inlines a vendored
#                  icon file waives the line with `wf-rules-ok: icon <path to the vendored file>`
#   asset-credit   a file in public/ or apps/*/public/ (image, video, svg) whose name is in no design README
#                  Visuals list or docs/design.md
#   reduced-motion useScroll, useTransform, useMotionValue or useSpring in a file without
#                  useReducedMotion (imperative hooks bypass MotionConfig)
#   hidden-at-rest opacity 0 (opacity: 0 or opacity-0) in a file that uses whileInView; lines
#                  with an exit= prop are skipped
# Waive one line with a comment containing `wf-rules-ok: <reason>` on it or on the line above.
set -euo pipefail

usage() { sed -n '2,/^set -/p' "$0" | sed '$d; s/^# \{0,1\}//' >&2; exit "${1:-1}"; }
case ${1:-} in -h | --help) usage 0 ;; -*) usage ;; esac
(($# <= 1)) || usage
root=${1:-.}
[ -d "$root" ] || { echo "wf-rules: not a directory: $root" >&2; exit 1; }
cd "$root"

found=0
report() { printf '%s: %s: %s\n' "$1" "$2" "$3"; found=2; }

mapfile -t files < <(find . \( -name node_modules -o -name .next -o -name .git -o -name dist \
  -o -name build -o -name out -o -name coverage -o -name .turbo \) -prune -o -type f \
  \( -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.jsx' -o -name '*.mjs' \
  -o -name '*.css' -o -name '*.html' -o -name '*.mdx' \) -print | sed 's|^\./||' | sort)

allow=()
[ -f .wf-rules-allow ] && mapfile -t allow < <(grep -v '^[[:space:]]*\(#\|$\)' .wf-rules-allow)
svg_allowed() {
  case $1 in components/ui/* | */components/ui/* | components/charts/* | */components/charts/* \
    | */icons/* | icons/*) return 0 ;; esac
  local g
  for g in "${allow[@]}"; do
    # shellcheck disable=SC2053 # glob match on purpose
    [[ $1 == $g ]] && return 0
  done
  return 1
}

# grep_rule <rule> <message> <ERE> <file...>: report matches not waived on the line or the line above.
# Lines matching $skip_re (when set) are ignored.
skip_re=''
grep_rule() {
  local rule=$1 msg=$2 re=$3; shift 3
  (($#)) || return 0
  local f n line
  while IFS=: read -r f n line; do
    if [ -n "$skip_re" ] && grep -qE -- "$skip_re" <<<"$line"; then continue; fi
    if sed -n "$((n > 1 ? n - 1 : 1)),${n}p" "$f" | grep -q 'wf-rules-ok:'; then continue; fi
    report "$f:$n" "$rule" "$msg"
  done < <(grep -nEiH -- "$re" "$@" || true)
}

((${#files[@]})) && {
  grep_rule font-cdn "self-host fonts from Fontsource, never a font CDN" \
    'fonts\.(googleapis|gstatic|bunny)\.(com|net)|use\.typekit\.net|fast\.fonts\.net|cloud\.typography\.com' "${files[@]}"
  grep_rule remote-image "hot-linked image; vendor the file and credit it" \
    '<(img|Image)[^>]*[[:space:]]src=\{?["'"'"'`]https?://|url\(["'"'"']?https?://' "${files[@]}"

  svg_files=()
  for f in "${files[@]}"; do svg_allowed "$f" || svg_files+=("$f"); done
  grep_rule inline-svg "inline <svg> outside the allowlist; use a vendored icon file, a chart library or a registry item" \
    '<svg([[:space:]>]|$)' "${svg_files[@]}"

  for f in "${files[@]}"; do
    if grep -qE '\b(useScroll|useTransform|useMotionValue|useSpring)\b' "$f" && ! grep -q 'useReducedMotion' "$f"; then
      n=$(grep -nE '\b(useScroll|useTransform|useMotionValue|useSpring)\b' "$f" | head -n1 | cut -d: -f1)
      sed -n "$((n > 1 ? n - 1 : 1)),${n}p" "$f" | grep -q 'wf-rules-ok:' ||
        report "$f:$n" reduced-motion "imperative motion hook without useReducedMotion()"
    fi
    if grep -q 'whileInView' "$f"; then
      skip_re='exit='
      grep_rule hidden-at-rest "content hidden at rest; keep opacity 1 and animate transform or clip-path" \
        'opacity:[[:space:]]*0([^.0-9]|$)|(^|[^a-z0-9:-])opacity-0([^0-9]|$)' "$f"
      skip_re=''
    fi
  done
}

# Assets in public/ must be credited in a design README (Visuals) or docs/design.md.
publics=()
for d in public apps/*/public; do [ -d "$d" ] && publics+=("$d"); done
if ((${#publics[@]})); then
  credits=$(cat docs/design.md docs/design/*/README.md 2>/dev/null || true)
  while IFS= read -r a; do
    case ${a##*/} in favicon.* | icon.* | apple-icon.* | robots.txt | site.webmanifest) continue ;; esac
    grep -qFw -- "${a##*/}" <<<"$credits" || report "$a:1" asset-credit "not listed in a design README Visuals list or docs/design.md"
  done < <(find "${publics[@]}" -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \
    -o -iname '*.avif' -o -iname '*.gif' -o -iname '*.svg' -o -iname '*.mp4' -o -iname '*.webm' \) | sort)
fi

exit "$found"

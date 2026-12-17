#!/usr/bin/env bash
# Installs the wf systemd user timers from this checkout: the temp clean (daily)
# and the plugin clone sync (hourly).
# Usage: install-clean-timer.sh [--dry-run]
set -uo pipefail

repo="$(cd "$(dirname -- "$0")/.." && pwd -P)"
unit_dir="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
dry_run=0

case ${1:-} in
  '') ;;
  --dry-run) dry_run=1 ;;
  *) echo "usage: install-clean-timer.sh [--dry-run]" >&2; exit 2 ;;
esac
(($# <= 1)) || { echo "usage: install-clean-timer.sh [--dry-run]" >&2; exit 2; }

# render <unit>: prints the unit with @REPO@ replaced by this checkout.
render() {
  local file=$repo/systemd/$1 line
  [[ -f $file ]] || { echo "install-clean-timer: missing $file" >&2; return 1; }
  while IFS= read -r line || [[ -n $line ]]; do
    printf '%s\n' "${line//@REPO@/$repo}"
  done <"$file"
}

units=(wf-clean wf-plugin-sync)
if ((dry_run)); then
  for u in "${units[@]}"; do
    render "$u.service" || exit 1
    echo
    render "$u.timer" || exit 1
    echo
  done
  exit 0
fi

mkdir -p -- "$unit_dir" || exit 1
for u in "${units[@]}"; do
  render "$u.service" >"$unit_dir/$u.service" || exit 1
  render "$u.timer" >"$unit_dir/$u.timer" || exit 1
done
systemctl --user daemon-reload || exit 1
rc=0
for u in "${units[@]}"; do
  systemctl --user enable --now "$u.timer" || rc=1
done
exit "$rc"

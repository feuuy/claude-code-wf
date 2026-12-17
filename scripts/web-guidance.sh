#!/usr/bin/env bash
# Pinned, offline Modern Web Guidance (Apache-2.0).
#   web-guidance.sh install            fetch the pinned tarball once, check its hash, unpack
#   web-guidance.sh search <words>     query the local copy; no network
#   web-guidance.sh retrieve <ids>
set -euo pipefail

version=1.0.0
integrity='sha512-vafIZwC8AS6QjM2yyoflZbnc7n3/TVOMLbEMRdPTwcFy0f9/Tq8s5rJQ8UIqRt2KPl9ixravyaMR4nTGuUrcmg=='
dir="${WF_WEB_GUIDANCE_HOME:-$HOME/.local/share/modern-web-guidance}/$version"
cli="$dir/package/skills/modern-web-guidance/modern-web.mjs"

die() { echo "web-guidance: $*" >&2; exit 1; }

install_pinned() {
  local tarball=${WF_WEB_GUIDANCE_TARBALL:-} actual
  work=""  # global: the EXIT trap runs after this function returns
  if [[ -f $dir/INTEGRITY && $(cat "$dir/INTEGRITY") == "$integrity" && -f $cli ]]; then
    echo "web-guidance: $version already installed at $dir"
    return
  fi
  work=$(mktemp -d)
  trap 'rm -rf -- "$work"' EXIT
  if [[ -z $tarball ]]; then
    (cd "$work" && npm pack "modern-web-guidance@$version" --cache "$work/npm-cache" --silent >/dev/null) || die "download failed"
    tarball="$work/modern-web-guidance-$version.tgz"
  fi
  actual="sha512-$(openssl dgst -sha512 -binary "$tarball" | openssl base64 -A)"
  [[ $actual == "$integrity" ]] || die "integrity mismatch for $tarball; nothing installed"
  mkdir -p "$work/out"
  tar -xzf "$tarball" -C "$work/out"
  printf '%s\n' "$integrity" >"$work/out/INTEGRITY"
  rm -rf -- "$dir"
  mkdir -p "$(dirname -- "$dir")"
  mv -- "$work/out" "$dir"
  echo "web-guidance: installed $version at $dir"
}

case ${1:-} in
  install) install_pinned ;;
  search|retrieve|list)
    [[ -f $cli ]] || die "not installed; run scripts/web-guidance.sh install"
    DISABLE_TELEMETRY=1 exec node "$cli" "$@" ;;
  *) die "usage: web-guidance.sh install | search <words> | retrieve <ids> | list" ;;
esac

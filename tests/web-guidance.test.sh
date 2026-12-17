#!/usr/bin/env bash
# Pin and offline use of scripts/web-guidance.sh, without network.
set -euo pipefail
repo="$(cd "$(dirname -- "$0")/.." && pwd)"
work=$(mktemp -d)
trap 'rm -r -- "$work"' EXIT
export WF_WEB_GUIDANCE_HOME="$work/home"
run() { "$repo/scripts/web-guidance.sh" "$@"; }
fail() { echo "web-guidance test: FAILED: $*"; exit 1; }

out=$(run search forms 2>&1) && fail "missing install should fail"
[[ $out == *"not installed"* ]] || fail "missing install message: $out"

echo junk | gzip >"$work/bad.tgz"
WF_WEB_GUIDANCE_TARBALL="$work/bad.tgz" run install 2>/dev/null && fail "bad hash should fail"
[[ ! -e $WF_WEB_GUIDANCE_HOME/1.0.0 ]] || fail "bad tarball left an install"

# Stub install: the call must run the local copy with telemetry off.
cli="$WF_WEB_GUIDANCE_HOME/1.0.0/package/skills/modern-web-guidance"
mkdir -p "$cli"
echo 'console.log(process.env.DISABLE_TELEMETRY + " " + process.argv.slice(2).join(" "))' >"$cli/modern-web.mjs"
[[ $(run search date picker) == "1 search date picker" ]] || fail "offline search"

run bogus 2>/dev/null && fail "unknown command should fail"
echo "web-guidance test: passed"

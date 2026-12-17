#!/usr/bin/env bash
# One review preview per project, served over tailnet HTTPS (tailscale serve) or,
# without Tailscale, at http://127.0.0.1:<port>. WF_PREVIEW_SERVE picks: auto (default:
# tailscale when the command is on PATH), tailscale or local.
# Review previews default to a production build plus start, for example
#   pnpm build && wf-preview.sh start app 3240 "$PWD" -- pnpm exec next start -H 127.0.0.1 -p 3240
# Use a dev server only when the reviewer needs hot reload; it must read
# PREVIEW_ALLOWED_ORIGINS into its allowed-origin list (Next allowedDevOrigins).
# Usage:
#   wf-preview.sh start <project> <port> <dir> -- <command...>
#   wf-preview.sh stop <project>
#   wf-preview.sh check <project>
#   wf-preview.sh list
#   wf-preview.sh prune
# start stops the project's old preview, then runs <command> in <dir> as the
# transient user unit wf-preview-<project> with HOST=127.0.0.1, PORT=<port> and
# PREVIEW_ALLOWED_ORIGINS (the caller's value plus the tailnet host, comma-separated,
# for dev servers' allowed-origin lists), and serves it at https://<tailnet host>:<https port>. The https port is the
# first one in WF_PREVIEW_PORTS (8450-8499) that `tailscale serve` does not use.
# The unit gets the caller's PATH and stops itself after WF_PREVIEW_TTL (12h).
# start waits up to WF_PREVIEW_WAIT (30) seconds for the port to answer; if the
# unit dies first it cleans up and fails. It prints the URL.
# stop stops the unit and removes its serve entry. The unit is transient, so
# stop removes it: it cannot be restarted with systemctl, run start again.
# check fails loudly when the unit is not active, its journal cannot be read, or
# its journal since start has Next dev's "Blocked cross-origin" warning (the
# page will not hydrate). list prints project, unit
# state, url, port and start time as TSV. prune stops entries whose unit is gone
# and drops them. A serve entry is removed only while it still proxies to the
# recorded local port, so entries others own are never touched. Calls run one
# at a time under a lock. State: ${WF_STATE_DIR:-$HOME/.local/state/wf}/previews.tsv.
set -uo pipefail
mode=${WF_PREVIEW_SERVE:-auto}
if [[ $mode == auto ]]; then
  if command -v tailscale >/dev/null; then mode=tailscale; else mode=local; fi
fi
[[ $mode == tailscale || $mode == local ]] || { echo "wf-preview: WF_PREVIEW_SERVE must be auto, tailscale or local" >&2; exit 2; }

state_dir=${WF_STATE_DIR:-$HOME/.local/state/wf}
state=$state_dir/previews.tsv
ttl=${WF_PREVIEW_TTL:-12h}
ports=${WF_PREVIEW_PORTS:-8450-8499}
wait_s=${WF_PREVIEW_WAIT:-30}

die() { echo "wf-preview: $*" >&2; exit 1; }
unit_of() { printf 'wf-preview-%s' "$1"; }
# row <project>: the state line for a project, or nothing.
row() { [[ -f $state ]] && awk -F'\t' -v p="$1" '$1 == p' "$state"; }
drop() {
  [[ -f $state ]] || return 0
  local rest
  rest=$(awk -F'\t' -v p="$1" '$1 != p' "$state")
  if [[ -n $rest ]]; then printf '%s\n' "$rest" >"$state"; else : >"$state"; fi
}
active() { systemctl --user is-active --quiet "$(unit_of "$1").service"; }
# serve_off <https port> <local port>: turn the entry off only if it is still ours.
serve_off() {
  local target
  [[ $2 == - || $1 == - ]] && return 0
  [[ $mode == tailscale ]] || return 0
  target=$(tailscale serve status --json 2>/dev/null | jq -r --arg p ":$1" \
    '(.Web // {}) | to_entries[] | select(.key | endswith($p)) | .value.Handlers["/"].Proxy // empty' 2>/dev/null)
  [[ $target == "http://127.0.0.1:$2" ]] && tailscale serve --https="$1" off >/dev/null
  return 0
}

stop() {
  local project=$1 line https
  line=$(row "$project")
  systemctl --user stop "$(unit_of "$project").service" 2>/dev/null
  if [[ -n $line ]]; then
    serve_off "$(cut -f4 <<<"$line")" "$(cut -f3 <<<"$line")"
    drop "$project"
  fi
  return 0
}

free_port() {
  local used p lo=${ports%-*} hi=${ports#*-}
  # pipefail: a failed status call or bad JSON refuses to pick a port.
  used=$(tailscale serve status --json 2>/dev/null | jq -r '(.TCP // {}) | keys[]' 2>/dev/null) || return 1
  for ((p = lo; p <= hi; p++)); do
    grep -qx "$p" <<<"$used" && continue
    [[ -f $state ]] && cut -f4 "$state" | grep -qx "$p" && continue
    echo "$p"
    return 0
  done
  return 1
}

start() {
  if (($# < 5)) || [[ $4 != -- ]]; then
    die "usage: start <project> <port> <dir> -- <command...>"
  fi
  local project=$1 port=$2 dir=$3 https host url
  shift 4
  [[ $project =~ ^[A-Za-z0-9._-]+$ ]] || die "project must match [A-Za-z0-9._-]+"
  [[ $port =~ ^[0-9]+$ ]] || die "port must be a number"
  [[ -d $dir ]] || die "no such directory: $dir"
  stop "$project"
  if [[ $mode == tailscale ]]; then
    https=$(free_port) || die "no free https port in $ports"
    host=$(tailscale status --json 2>/dev/null | jq -r '.Self.DNSName // empty' | sed 's/\.$//')
    [[ -n $host ]] || die "tailscale host not found"
  else
    https=- host=127.0.0.1
  fi
  local origins=${PREVIEW_ALLOWED_ORIGINS:+$PREVIEW_ALLOWED_ORIGINS,}$host
  systemd-run --user --quiet --collect --unit "$(unit_of "$project")" \
    --working-directory="$dir" --setenv=HOST=127.0.0.1 --setenv=PORT="$port" --setenv=PATH="$PATH" \
    --setenv=PREVIEW_ALLOWED_ORIGINS="$origins" \
    --property=RuntimeMaxSec="$ttl" -- "$@" || die "systemd-run failed"
  local i
  for ((i = 0; i < wait_s; i++)); do
    (: >"/dev/tcp/127.0.0.1/$port") 2>/dev/null && break
    active "$project" || die "the command exited; see journalctl --user -u $(unit_of "$project")"
    sleep 1
  done
  active "$project" || die "the command exited; see journalctl --user -u $(unit_of "$project")"
  ((i < wait_s)) || echo "wf-preview: port $port not answering yet" >&2
  if [[ $mode == tailscale ]] && ! tailscale serve --bg --https="$https" "http://127.0.0.1:$port" >/dev/null; then
    systemctl --user stop "$(unit_of "$project").service" 2>/dev/null
    die "tailscale serve failed"
  fi
  if [[ $mode == tailscale ]]; then url="https://$host:$https"; else url="http://127.0.0.1:$port"; fi
  mkdir -p "$state_dir"
  printf '%s\t%s\t%s\t%s\t%s\n' "$project" "$url" "$port" "$https" "$(date -u +%FT%TZ)" >>"$state"
  echo "$url"
}

check() {
  local project=$1 line at log hits
  line=$(row "$project")
  [[ -n $line ]] || die "no preview for $project"
  active "$project" || die "preview $project is not running; see journalctl --user -u $(unit_of "$project")"
  at=$(cut -f5 <<<"$line")
  at=${at%Z}
  log=$(journalctl --user -u "$(unit_of "$project").service" --since "${at/T/ } UTC" -o cat --no-pager 2>&1) ||
    die "FAILED: cannot read the journal of $(unit_of "$project"): $log"
  hits=$(grep -i 'blocked cross-origin' <<<"$log")
  if [[ -n $hits ]]; then
    printf '%s\n' "$hits" >&2
    die "FAILED: $project blocks the tailnet origin, so the page will not hydrate. Use a production build, or read PREVIEW_ALLOWED_ORIGINS into allowedDevOrigins (Next) or server.allowedHosts (Vite)."
  fi
  echo "wf-preview: $project ok"
}

list() {
  [[ -f $state ]] || return 0
  local project url port https at s
  while IFS=$'\t' read -r project url port https at; do
    [[ -n $project ]] || continue
    if active "$project"; then s=active; else s=gone; fi
    printf '%s\t%s\t%s\t%s\t%s\n' "$project" "$s" "$url" "$port" "$at"
  done <"$state"
}

prune() {
  [[ -f $state ]] || return 0
  local project projects
  mapfile -t projects < <(cut -f1 "$state")
  for project in "${projects[@]}"; do
    active "$project" || stop "$project"
  done
}

mkdir -p "$state_dir" || die "cannot create $state_dir"
exec 9>"$state_dir/previews.lock"
flock 9 || die "cannot lock $state_dir/previews.lock"
case ${1:-} in
  start) shift; start "$@" ;;
  stop) (($# == 2)) || die "usage: stop <project>"; stop "$2" ;;
  check) (($# == 2)) || die "usage: check <project>"; check "$2" ;;
  list) list ;;
  prune) prune ;;
  *) die "usage: start|stop|check|list|prune" ;;
esac

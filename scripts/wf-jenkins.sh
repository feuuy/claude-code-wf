#!/usr/bin/env bash
set +x # a traced run (bash -x, SHELLOPTS=xtrace) would print the auth header
# Small Jenkins client for sessions: status, log tail, multibranch scan, PR rebuild and wait.
# The Jenkins MCP stays for reads; writes go through here so the safety rules live in code.
#   wf-jenkins status <job> [build]          number, result, building, DEPLOY_PRODUCTION, url
#   wf-jenkins log <job> [build] [lines]     last lines of the console (default 80)
#   wf-jenkins scan <multibranch-job>        scan the repo for new branches and PRs
#   wf-jenkins rebuild <job>/PR-<n>          new build of a PR job, DEPLOY_PRODUCTION=false
#   wf-jenkins wait <job> <build> [minutes]  quiet wait for the result (default 45)
# Jobs are full names as the MCP shows them: MyApp, MyApp/PR-42, MyApp/feat%2Fx. build is a
# number or "last". Only PR jobs can be rebuilt and only multibranch parents scanned. A scan builds
# every branch whose head changed, main included, always with DEPLOY_PRODUCTION=false, so it never
# deploys. The URL comes only from ~/.claude/settings.json and the header from the plugin's helper;
# the header is never printed.
# Exit: 0 ok or SUCCESS, 1 build not SUCCESS, 2 usage or HTTP error, 3 no credentials or URL,
# 4 refused by a safety rule, 8 timed out.
set -fuo pipefail
interval=${WF_JENKINS_INTERVAL:-30}

die() { echo "wf-jenkins: $2" >&2; exit "$1"; }
usage() { sed -n '3,7p' "$0" | sed 's/^# *//' >&2; exit 2; }

base_url() {
  # The main config only: an overridable URL would send the header to any host.
  local u f=$HOME/.claude/settings.json
  [[ -r $f ]] && u=$(jq -r '.pluginConfigs["wf@claude-code-wf"].options.jenkins_url // empty' "$f" 2>/dev/null)
  [[ $u == http* ]] || die 3 "no jenkins_url in the plugin settings"
  printf '%s' "${u%/}"
}

auth_header() {
  local h
  [[ -n ${WF_JENKINS_AUTH:-} ]] || die 3 "WF_JENKINS_AUTH is not set: point it at a command that prints {\"Authorization\": \"Basic ...\"}"
  h=$("$WF_JENKINS_AUTH" 2>/dev/null | jq -r 'to_entries[] | "\(.key): \(.value)"' 2>/dev/null)
  [[ $h == Authorization:* ]] || die 3 "WF_JENKINS_AUTH printed no Authorization header"
  printf '%s' "$h"
}

# job/MyApp/job/PR-42; each name is URL-encoded once more, as Jenkins expects (feat%2Fx -> feat%252Fx).
job_path() {
  local IFS=/ seg out=""
  [[ -n $1 && $1 != /* && $1 != */ && $1 != *//* ]] || die 2 "bad job name: $1"
  for seg in $1; do out+="/job/$(jq -rn --arg s "$seg" '$s | @uri')"; done
  printf '%s' "$out"
}

build_ref() {
  case ${1:-last} in
    last) printf lastBuild ;;
    *[!0-9]* | '') die 2 "build must be a number or last: $1" ;;
    *) printf '%s' "$1" ;;
  esac
}

# api <method> <path> [curl args...] -> body on stdout; sets $loc to the Location header.
api() {
  local method=$1 path=$2 code hdrs body
  shift 2
  hdrs=$(mktemp); body=$(mktemp)
  code=$(curl -gsS -X "$method" -H @- -D "$hdrs" -o "$body" -w '%{http_code}' "$@" "$url$path" <<<"$auth" 2>/dev/null)
  loc=$(tr -d '\r' <"$hdrs" | sed -n 's/^[Ll]ocation: *//p' | tail -1)
  # Print the body only on success, so callers' jq never parses an error page.
  [[ $code == 2* || $code == 3* ]] || { rm -f "$hdrs" "$body"; die 2 "$method $path returned HTTP ${code:-none}"; }
  cat "$body"; rm -f "$hdrs" "$body"
}

cmd=${1:-}; shift || true
case $cmd in status | log | scan | rebuild | wait) ;; *) usage ;; esac
job=${1:-}; [[ -n $job ]] || usage
url=$(base_url) || exit $?
auth=$(auth_header) || exit $?
jp=$(job_path "$job") || exit $?

case $cmd in
  status)
    b=$(build_ref "${2:-last}") || exit $?
    api GET "$jp/$b/api/json?tree=number,result,building,url,actions[parameters[name,value]]" |
      jq -r '[.number, (.result // "RUNNING"), (if .building then "building" else "done" end),
        "DEPLOY_PRODUCTION=\([.actions[]?.parameters[]? | select(.name == "DEPLOY_PRODUCTION") | .value | tostring][0] // "n/a")", .url] | @tsv'
    ;;
  log)
    b=$(build_ref "${2:-last}") || exit $?
    lines=${3:-80}; [[ $lines =~ ^[0-9]+$ ]] || die 2 "lines must be a number"
    api GET "$jp/$b/consoleText" | tail -n "$lines"
    ;;
  scan)
    [[ $job != */* ]] || die 4 "scan takes a multibranch parent (MyApp), not $job"
    cls=$(api GET "$jp/api/json?tree=_class" | jq -r '._class // empty') || exit $?
    [[ $cls == *MultiBranchProject ]] || die 4 "$job is not a multibranch job (${cls:-unknown}); refusing to start it"
    api POST "$jp/build?delay=0" >/dev/null || exit $?
    echo "scan started: $url$jp/indexing/"
    ;;
  rebuild)
    [[ ${job##*/} =~ ^PR-[0-9]+$ && $job == */* ]] || die 4 "only PR jobs (<job>/PR-<n>) can be rebuilt from a session; $job is not one"
    cls=$(api GET "$(job_path "${job%/*}")/api/json?tree=_class" | jq -r '._class // empty') || exit $?
    [[ $cls == *MultiBranchProject ]] || die 4 "${job%/*} is not a multibranch job; refusing to rebuild $job"
    params=$(api GET "$jp/api/json?tree=property[parameterDefinitions[name]]" |
      jq -r '[.property[]?.parameterDefinitions[]?.name] | join(" ")') || exit $?
    if [[ -n $params ]]; then
      args=(--data-urlencode DEPLOY_PRODUCTION=false)
      [[ " $params " == *" DEPLOY_PRODUCTION "* ]] || args=()
      api POST "$jp/buildWithParameters" "${args[@]}" >/dev/null || exit $?
    else
      api POST "$jp/build" >/dev/null || exit $?
    fi
    [[ $loc == */queue/item/* ]] || die 2 "queued, but Jenkins gave no queue item"
    echo "queued: $loc"
    # Jenkins may report its own root host; keep only the path, minus any context path in the URL.
    qpath=$(sed -E 's#^https?://[^/]+##' <<<"$loc"); qpath=${qpath#"$(sed -E 's#^https?://[^/]+##' <<<"$url")"}
    for _ in $(seq 1 40); do
      n=$(api GET "${qpath}api/json?tree=executable[number],cancelled" | jq -r 'if .cancelled then "cancelled" else (.executable.number // empty) end') || exit $?
      [[ $n == cancelled ]] && die 1 "the queue item was cancelled"
      [[ -n $n ]] && { echo "build: $n $url$jp/$n/"; exit 0; }
      sleep "$interval"
    done
    die 8 "still queued; check later with: wf-jenkins status $job"
    ;;
  wait)
    [[ ${2:-} =~ ^[0-9]+$ ]] || die 2 "wait needs a build number"
    minutes=${3:-45}; [[ $minutes =~ ^[0-9]+$ ]] || die 2 "minutes must be a number"
    deadline=$((SECONDS + minutes * 60))
    while :; do
      r=$(api GET "$jp/$2/api/json?tree=result,building" | jq -r 'if .building then "" else (.result // "") end') || exit $?
      if [[ -n $r ]]; then
        echo "$job #$2: $r"
        [[ $r == SUCCESS ]] && exit 0
        exit 1
      fi
      ((SECONDS >= deadline)) && die 8 "$job #$2 still running after $minutes min"
      sleep "$interval"
    done
    ;;
esac

#!/usr/bin/env bash
# shellcheck disable=SC2016  # the fake curl is written with literal $ expressions
# Tests scripts/wf-jenkins.sh against a fake curl that answers by method and path and logs each call.
set -uo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -r -- "$work"' EXIT
pass=0 fail=0
check() {
  local name=$1; shift
  if "$@"; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL: $name"; fi
}
mkdir -p "$work/bin"
cat >"$work/bin/curl" <<'CURL'
#!/usr/bin/env bash
method=GET hdrs=/dev/null body=/dev/stdout data=() url=
while (($#)); do
  case $1 in
    -X) method=$2; shift ;;
    -D) hdrs=$2; shift ;;
    -o) body=$2; shift ;;
    -w | -H) shift ;;
    --data-urlencode) data+=("$2"); shift ;;
    http*) url=$1 ;;
  esac
  shift
done
read -r auth || true
path=${url#http://jenkins.test}
echo "$method $path ${data[*]} [$auth]" >>"$WORK/calls"
code=200 out='{}' loc=
case "$method $path" in
  "GET /job/MyApp/api/json?tree=_class") out='{"_class":"org.jenkinsci.plugins.workflow.multibranch.WorkflowMultiBranchProject"}' ;;
  "GET /job/PROD/api/json?tree=_class") out='{"_class":"org.jenkinsci.plugins.workflow.job.WorkflowJob"}' ;;
  "POST /job/MyApp/build?delay=0") code=302 ;;
  "GET /job/MyApp/job/PR-7/api/json?tree=property"*) out='{"property":[{"parameterDefinitions":[{"name":"DEPLOY_PRODUCTION"}]}]}' ;;
  "POST /job/MyApp/job/PR-7/buildWithParameters") code=201 loc=http://other-host:8080/queue/item/55/ ;;
  "GET /queue/item/55/api/json"*) out='{"executable":{"number":12}}' ;;
  "GET /job/MyApp/job/feat%252Fx/lastBuild/api/json"*) out='{"number":3,"result":"FAILURE","building":false,"url":"u","actions":[{"parameters":[{"name":"DEPLOY_PRODUCTION","value":false}]}]}' ;;
  "GET /job/MyApp/job/PR-7/12/api/json?tree=result,building")
    n=$(cat "$WORK/n" 2>/dev/null || echo 0); echo $((n + 1)) >"$WORK/n"
    if ((n < 1)); then out='{"building":true,"result":null}'; else out='{"building":false,"result":"SUCCESS"}'; fi ;;
  "GET /job/MyApp/job/PR-7/12/consoleText") out=$(printf 'line%s\n' 1 2 3 4 5) ;;
  *) code=404 out="<html>not found</html>" ;;
esac
printf 'HTTP/1.1 %s\r\n' "$code" >"$hdrs"
[[ -n $loc ]] && printf 'Location: %s\r\n' "$loc" >>"$hdrs"
printf '%s' "$out" >"$body"
printf '%s' "$code"
CURL
cat >"$work/bin/auth" <<'AUTH'
#!/usr/bin/env bash
[[ -n ${NOAUTH:-} ]] && { echo '{}'; exit 0; }
echo '{"Authorization":"Basic c2VjcmV0"}'
AUTH
mkdir -p "$work/home/.claude"
echo '{"pluginConfigs":{"wf@claude-code-wf":{"options":{"jenkins_url":"http://jenkins.test/"}}}}' >"$work/home/.claude/settings.json"
chmod +x "$work/bin/curl" "$work/bin/auth"
j() { rm -f "$work/calls" "$work/n"
  WORK=$work PATH="$work/bin:$PATH" HOME=$work/home WF_JENKINS_AUTH="$work/bin/auth" WF_JENKINS_INTERVAL=0 \
    "$repo/scripts/wf-jenkins.sh" "$@" >"$work/out" 2>"$work/err"; echo $?; }
calls() { cat "$work/calls" 2>/dev/null; }

check "scan a multibranch job" [ "$(j scan MyApp)" = 0 ]
check "scan posts build and sends the header on stdin" grep -qx 'POST /job/MyApp/build?delay=0  \[Authorization: Basic c2VjcmV0\]' "$work/calls"
check "scan refuses a plain job" [ "$(j scan PROD)" = 4 ]
check "refused scan posts nothing" bash -c '! grep -q POST "$1/calls"' _ "$work"
check "scan refuses a branch" [ "$(j scan MyApp/main)" = 4 ]
check "rebuild a PR job" [ "$(j rebuild MyApp/PR-7)" = 0 ]
check "rebuild sends DEPLOY_PRODUCTION=false" grep -q '^POST /job/MyApp/job/PR-7/buildWithParameters DEPLOY_PRODUCTION=false ' "$work/calls"
check "rebuild follows the queue to the build" grep -q '^build: 12 ' "$work/out"
for job in MyApp/main MyApp PROD MyApp/v1.2.0 MyApp/PR-7x; do
  check "rebuild refuses $job" [ "$(j rebuild "$job")" = 4 ]
done
check "status encodes branch names once more" [ "$(j status MyApp/feat%2Fx)" = 0 ]
check "status shows the result and deploy flag" grep -q $'^3\tFAILURE\tdone\tDEPLOY_PRODUCTION=false' "$work/out"
check "a URL override is ignored" [ "$(WF_JENKINS_URL=http://evil.test j status MyApp/feat%2Fx)" = 0 ]
traced() { WORK=$work PATH="$work/bin:$PATH" HOME=$work/home WF_JENKINS_AUTH="$work/bin/auth" "$@" "$repo/scripts/wf-jenkins.sh" status MyApp/feat%2Fx 2>&1; }
check "a traced run still works" bash -c '[[ $1 == *FAILURE* ]]' _ "$(traced env SHELLOPTS=xtrace)"
check "SHELLOPTS=xtrace does not print the header" bash -c '[[ $1 != *c2VjcmV0* ]]' _ "$(traced env SHELLOPTS=xtrace)"
check "bash -x does not print the header" bash -c '[[ $1 != *c2VjcmV0* ]]' _ "$(traced bash -x)"
check "rebuild checks the parent is multibranch" [ "$(j rebuild PROD/PR-7)" = 4 ]
check "a missing job exits 2" [ "$(j rebuild MyApp/PR-9)" = 2 ]
check "a missing job prints no jq error" bash -c '! grep -q "jq:" "$1/err"' _ "$work"
check "wait returns 0 on SUCCESS" [ "$(j wait MyApp/PR-7 12 1)" = 0 ]
j log MyApp/PR-7 12 2 >/dev/null
check "log keeps the last lines" [ "$(cat "$work/out")" = $'line4\nline5' ]
check "HTTP error exits 2" [ "$(j status Nope)" = 2 ]
check "no credentials exits 3" [ "$(NOAUTH=1 j status MyApp/PR-7)" = 3 ]
check "the header never reaches output" bash -c '! grep -rq c2VjcmV0 "$1/out" "$1/err"' _ "$work"
check "usage exits 2" [ "$(j deploy MyApp)" = 2 ]
echo "wf-jenkins: $pass passed, $fail failed"
((fail == 0))

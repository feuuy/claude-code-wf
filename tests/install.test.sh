#!/usr/bin/env bash
# Exercises installer merges and backups without touching the operator's home.
set -euo pipefail

repo="$(cd "$(dirname -- "$0")/.." && pwd)"
work=$(mktemp -d)
trap 'rm -r -- "$work"' EXIT

# The plugin clone comes from this offline origin: HEAD, published as main.
git clone -q --bare "$repo" "$work/origin.git"
git -C "$work/origin.git" update-ref refs/heads/main "$(git -C "$repo" rev-parse HEAD)"
git -C "$work/origin.git" symbolic-ref HEAD refs/heads/main
clone_of() { echo "$1/.local/share/wf/plugin"; }
marker='<!-- installed by claude-code-wf; edits are overwritten -->'
# copied <config> <home>: CLAUDE.md is a regular file, the marker, then the clone's AGENTS.md.
copied() {
  [[ -f $1/CLAUDE.md && ! -L $1/CLAUDE.md ]] &&
    cmp -s "$1/CLAUDE.md" <(printf '%s\n' "$marker"; cat "$(clone_of "$2")/global/AGENTS.md")
}
mkdir -p "$work/bin"
printf '#!/bin/sh\nexit 1\n' >"$work/bin/npm" && chmod +x "$work/bin/npm"  # keep tests offline
cat >"$work/bin/claude" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
config=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
if [[ -n ${WF_TEST_CLAUDE_LOG:-} ]]; then
  printf '%s\t%s\t%s\n' "$config" "$PWD" "$*" >>"$WF_TEST_CLAUDE_LOG"
fi
case "$*" in
  --version) echo '2.1.295' ;;
  'plugin marketplace list --json')
    jq -c '[to_entries[] | {name: .key, path: .value.source.path}]' "$config/plugins/known_marketplaces.json" 2>/dev/null || echo '[]' ;;
  'plugin marketplace add pbakaus/impeccable')
    known="$config/plugins/known_marketplaces.json"
    mkdir -p "$config/plugins"
    [[ -f $known ]] || echo '{}' >"$known"
    jq '.impeccable = {source: {source: "github", repo: "pbakaus/impeccable"}}' "$known" >"$known.tmp"
    mv "$known.tmp" "$known" ;;
  'plugin install impeccable@impeccable --scope user')
    records="$config/plugins/installed_plugins.json"
    [[ -f $records ]] || echo '{"version":2,"plugins":{}}' >"$records"
    jq '.plugins["impeccable@impeccable"] += [{scope: "user", version: "4.12.0"}]' "$records" >"$records.tmp"
    mv "$records.tmp" "$records" ;;
  'plugin marketplace add '*)
    # Like Claude: a path already known keeps its first name.
    known="$config/plugins/known_marketplaces.json"
    mkdir -p "$config/plugins"
    [[ -f $known ]] || echo '{}' >"$known"
    jq -e --arg path "$4" 'any(.[]; .source.path == $path)' "$known" >/dev/null && exit 0
    name=$(jq -r .name "$4/.claude-plugin/marketplace.json")
    jq --arg name "$name" --arg path "$4" '.[$name] = {source: {source: "directory", path: $path}}' "$known" >"$known.tmp"
    mv "$known.tmp" "$known" ;;
  'plugin list') echo wf@claude-code-wf ;;
  'plugin update wf@claude-code-wf --scope '*)
    [[ -n ${WF_TEST_PLUGIN_REPO:-} ]] || exit 0
    # Model Claude's version gate: an unchanged explicit version keeps its cache.
    head=$(git -C "$WF_TEST_PLUGIN_REPO" rev-parse HEAD)
    version=$(jq -r '.version // empty' "$WF_TEST_PLUGIN_REPO/.claude-plugin/plugin.json")
    [[ -n $version ]] || version=$head
    records="$config/plugins/installed_plugins.json"
    filter='.plugins["wf@claude-code-wf"][] | select(.scope == $scope and (.scope == "user" or .projectPath == $project))'
    installed=$(jq -er --arg scope "$5" --arg project "$PWD" "$filter | .version" "$records")
    [[ $installed != "$version" ]] || exit 0
    cache="$config/plugins/cache/claude-code-wf/wf/$version"
    mkdir -p "$cache"
    cp "$WF_TEST_PLUGIN_REPO/.claude-plugin/plugin.json" "$cache/plugin.json"
    jq --arg scope "$5" --arg project "$PWD" --arg version "$version" --arg cache "$cache" --arg head "$head" \
      "($filter) |= (.version = \$version | .installPath = \$cache | .gitCommitSha = \$head)" \
      "$records" >"$records.tmp"
    mv "$records.tmp" "$records"
    printf 'refreshed %s\n' "$5" >>"$WF_TEST_CLAUDE_LOG"
    ;;
  'plugin install wf@claude-code-wf --scope '*)
    [[ ! -e fail-install ]] || exit 1
    jq -e 'has("claude-code-wf")' "$config/plugins/known_marketplaces.json" >/dev/null || exit 1
    [[ -n ${WF_TEST_PLUGIN_REPO:-} ]] || exit 0
    head=$(git -C "$WF_TEST_PLUGIN_REPO" rev-parse HEAD)
    records="$config/plugins/installed_plugins.json"
    [[ -f $records ]] || echo '{"version":2,"plugins":{}}' >"$records"
    jq --arg scope "$5" --arg project "$PWD" --arg head "$head" \
      '.plugins["wf@claude-code-wf"] += [{scope: $scope, version: $head, gitCommitSha: $head}
        + (if $scope == "user" then {} else {projectPath: $project} end)]' "$records" >"$records.tmp"
    mv "$records.tmp" "$records"
    ;;
esac
exit 0
EOF
chmod +x "$work/bin/claude"

# Timers may reload and enable; nothing may restart the runner.
printf '#!/bin/sh\necho "$*" >>"%s/systemctl-calls"\n' "$work" >"$work/bin/systemctl"
chmod +x "$work/bin/systemctl"

install_for() {
  local -a claude_env=() mode=(--full)
  [[ -z ${installer_plugin_only:-} ]] || mode=()
  [[ -z ${installer_claude_config_dir:-} ]] || claude_env+=("CLAUDE_CONFIG_DIR=$installer_claude_config_dir")
  [[ -z ${installer_plugin_log:-} ]] || claude_env+=("WF_TEST_CLAUDE_LOG=$installer_plugin_log" "WF_TEST_PLUGIN_REPO=$repo")
  env -u CLAUDE_CONFIG_DIR -u WF_TEST_CLAUDE_LOG -u WF_TEST_PLUGIN_REPO "${claude_env[@]}" WF_PLUGIN_ORIGIN="$work/origin.git" \
    HOME="$1" XDG_CONFIG_HOME="$1/.config" XDG_DATA_HOME="$1/.local/share" \
    XDG_STATE_HOME="$1/.local/state" XDG_CACHE_HOME="$1/.cache" \
    PATH="$work/bin:$PATH" bash "$repo/install.sh" "${mode[@]}" "${@:2}"
}

for scenario in fresh existing; do
  target="$work/$scenario"
  if [[ $scenario == existing ]]; then
    mkdir -p "$target/.claude"
    printf '%s\n' '{"keep":true}' >"$target/.claude/settings.json"
  fi

  before=$(find "$target" -printf '%P %y %l\n' | sort 2>/dev/null || true)
  install_for "$target" --dry-run >"$work/dry-output"
  [[ $before == "$(find "$target" -printf '%P %y %l\n' | sort 2>/dev/null || true)" ]]
  grep -Fq "would create $target/.local/share/wf/tars (mode 700)" "$work/dry-output"
  grep -Fq "would create $target/.local/share/wf/tars/projects (mode 700)" "$work/dry-output"
  for cmd in wf-shots wf-rules wf-detect wf-wait wf-jenkins wf-labels wf-notify; do
    grep -Fq "would link $target/.local/bin/$cmd -> $(clone_of "$target")/scripts/$cmd.sh" "$work/dry-output"
  done
  grep -Fq 'would add marketplace pbakaus/impeccable' "$work/dry-output"
  grep -Fq 'would install impeccable@impeccable (scope: user)' "$work/dry-output"

  install_for "$target" --yes >"$work/first-output"
  [[ $(stat -c %a "$target/.local/share/wf/tars") == 700 ]]
  [[ $(stat -c %a "$target/.local/share/wf/tars/projects") == 700 ]]
  for cmd in wf-shots wf-rules wf-detect wf-wait wf-jenkins wf-labels wf-notify; do
    [[ $(readlink "$target/.local/bin/$cmd") == "$(clone_of "$target")/scripts/$cmd.sh" ]]
  done
  jq -e '.autoMemoryEnabled == true and .autoMemoryDirectory == "~/.local/share/wf/tars" and .autoCompactEnabled == false' \
    "$target/.claude/settings.json" >/dev/null
  copied "$target/.claude" "$target"
  [[ $(git -C "$(clone_of "$target")" rev-parse HEAD) == "$(git -C "$repo" rev-parse HEAD)" ]]
  grep -Fxq "ExecStart=$(clone_of "$target")/scripts/wf-plugin-sync.sh" "$target/.config/systemd/user/wf-plugin-sync.service"
  jq -e '.impeccable.source.repo == "pbakaus/impeccable"' "$target/.claude/plugins/known_marketplaces.json" >/dev/null
  jq -e '.plugins["impeccable@impeccable"] | length == 1 and .[0].scope == "user"' "$target/.claude/plugins/installed_plugins.json" >/dev/null
  jq -e '.permissions.allow | length > 0' "$target/.claude/settings.json" >/dev/null
  if [[ $scenario == existing ]]; then
    jq -e '.keep' "$target/.claude/settings.json" >/dev/null
    cmp -s "$target/.claude/"settings.json.bak.* <(printf '%s\n' '{"keep":true}')
  fi

  before=$(find "$target" -type f -exec sha256sum {} + | sort)
  install_for "$target" --yes >"$work/second-output"
  [[ $before == "$(find "$target" -type f -exec sha256sum {} + | sort)" ]]
  install_for "$target" --dry-run >"$work/dry-output"
  [[ $before == "$(find "$target" -type f -exec sha256sum {} + | sort)" ]]
  grep -Fq "$target/.local/bin/wf-shots already linked" "$work/second-output"
  grep -Fq 'marketplace impeccable already added' "$work/second-output"
  grep -Fq 'plugin impeccable@impeccable already installed' "$work/second-output"
  [[ $(stat -c %a "$target/.local/share/wf/tars") == 700 ]]
  echo "installer: $scenario dry-run, install, backups, preservation and rerun passed"
done

# Without --yes and without a terminal, the prompt fails clearly before settings change.
if install_for "$work/no-tty" </dev/null >"$work/no-tty-output" 2>&1; then
  echo 'installer: prompted without a terminal' >&2
  exit 1
fi
grep -Fq 'no terminal to confirm changes' "$work/no-tty-output"
grep -Fq 'rerun with --yes' "$work/no-tty-output"
[[ ! -e $work/no-tty/.claude/settings.json ]]
echo 'installer: no terminal without --yes fails clearly'

target="$work/plugin-config-dir"
install_for "$target" --yes >"$work/plugin-output"
mkdir -p "$target/project with spaces" "$target/.claude-alt/plugins" "$target/.claude/plugins"
head=$(git -C "$repo" rev-parse HEAD)
jq -e 'has("version") | not' "$repo/.claude-plugin/plugin.json" >/dev/null
jq -e '.plugins[] | select(.name == "wf") | has("version") | not' "$repo/.claude-plugin/marketplace.json" >/dev/null
for config in "$target/.claude" "$target/.claude-alt"; do
  jq -n --arg project "$target/project with spaces" --arg cache "$config/plugins/cache/claude-code-wf/wf/0.7.1" \
    '{version: 2, plugins: {"wf@claude-code-wf": [
      {scope: "user", version: "0.7.1", gitCommitSha: "2920701", installPath: $cache},
      {scope: "project", projectPath: $project, version: "0.7.1", gitCommitSha: "2920701", installPath: $cache}
    ], "other@marketplace": [{scope: "user", version: "keep"}]}}' >"$config/plugins/installed_plugins.json"
done
# A retired workflow rule is removed; the user's own rule stays.
retired=$(jq -r '.retiredAutoModeAllow[0]' "$repo/settings.permissions.json")
retired_ask=$(jq -r '.retiredAsk[0]' "$repo/settings.permissions.json")
auto_n=$(jq '.autoMode.allow | length' "$repo/settings.permissions.json")
alt_seed=$(jq -cn --arg r "$retired" --arg a "$retired_ask" '{keep: true, attribution: {commit: "wf-canary-value"}, env: {KEEP_ME: "1"}, permissions: {ask: ["user ask", $a]}, autoMode: {allow: ["user rule", $r]}}')
printf '%s\n' "$alt_seed" >"$target/.claude-alt/settings.json"
pushd "$target" >/dev/null
for config in "$target/.claude" "$target/.claude-alt"; do
  installer_claude_config_dir=${config##*/}
  installer_plugin_log="$work/plugin-commands"
  : >"$installer_plugin_log"
  before=$(find "$target" -type f -exec sha256sum {} + | sort)
  install_for "$target" --dry-run >"$work/plugin-output" 2>&1
  ! grep -Fq wf-canary-value "$work/plugin-output" || exit 1
  [[ $config != "$target/.claude-alt" ]] ||
    grep -q "settings.json: +[0-9]* allow rules.*+$auto_n autoMode rules, -1 retired autoMode rules, -1 retired ask rules, attribution updated, env updated, memory/compaction settings updated (values hidden)\$" "$work/plugin-output"
  [[ $before == "$(find "$target" -type f -exec sha256sum {} + | sort)" ]]
  grep -Fq "would refresh installed plugin wf from $(clone_of "$target") (scope: user," "$work/plugin-output"
  grep -Fq "would refresh installed plugin wf from $(clone_of "$target") (scope: project, directory: $target/project with spaces)" "$work/plugin-output"
  ! grep -q 'plugin update\|plugin install\|marketplace update' "$installer_plugin_log" || exit 1
  if [[ $config == "$target/.claude" ]]; then
    other_config="$target/.claude-alt"
  else
    other_config="$target/.claude"
  fi
  other_before=$(find "$other_config" -type f -exec sha256sum {} + | sort)
  install_for "$target" --yes >"$work/plugin-output" 2>&1
  ! grep -Fq wf-canary-value "$work/plugin-output" || exit 1
  [[ $other_before == "$(find "$other_config" -type f -exec sha256sum {} + | sort)" ]]
  copied "$config" "$target"
  jq -e '.permissions.allow | length > 0' "$config/settings.json" >/dev/null
  jq -e --arg r "$repo" '.permissions.allow | index(["Bash(\($r)/install.sh --yes)"]) and index(["Bash(env -u CLAUDE_CONFIG_DIR \($r)/install.sh --yes)"]) and index(["Bash(gh pr *)"]) and index(["Bash(wf-jenkins scan:*)"]) and index(["Bash(wf-jenkins rebuild:*)"]) and index(["Bash(wf-notify*)"]) and (map(select(startswith("Bash(git -C "))) | length) == 0' "$config/settings.json" >/dev/null
  jq -e '.permissions.deny | index(["Bash(git -C * push * main)"])' "$config/settings.json" >/dev/null
  install_for "$target" --yes >"$work/rerun-output" 2>&1
  grep -Fq "$config/settings.json already up to date" "$work/rerun-output"
  if [[ $config == "$target/.claude-alt" ]]; then
    jq -e '.keep and .attribution.commit == ""' "$config/settings.json" >/dev/null
    jq -e '.["env"] == {KEEP_ME: "1", ENABLE_CLAUDEAI_MCP_SERVERS: "false"}' "$config/settings.json" >/dev/null
    jq -e '.autoMode.allow[0] == "$defaults" and .autoMode.allow[1] == "user rule" and (.autoMode.allow | length) == ($n + 1)' --argjson n "$auto_n" "$config/settings.json" >/dev/null
    jq -e '.permissions.ask == ["user ask"]' "$config/settings.json" >/dev/null
    jq -e --arg r "$retired" '.autoMode.allow | index([$r]) | not' "$config/settings.json" >/dev/null
    cmp -s "$config/"settings.json.bak.* <(printf '%s\n' "$alt_seed")
  fi
  jq -e --arg head "$head" '.plugins["wf@claude-code-wf"] | all(.version == $head and .gitCommitSha == $head)' \
    "$config/plugins/installed_plugins.json" >/dev/null
  jq -e '.plugins["other@marketplace"][0].version == "keep"' "$config/plugins/installed_plugins.json" >/dev/null
  cmp -s "$repo/.claude-plugin/plugin.json" "$config/plugins/cache/claude-code-wf/wf/$head/plugin.json"
  [[ $(grep -c '^refreshed ' "$installer_plugin_log") == 2 ]]
  # Every Claude invocation, including validation, receives the selected config.
  awk -F '\t' -v config="$config" '$1 != "refreshed user" && $1 != "refreshed project" && $1 != config {exit 1}' "$installer_plugin_log"
  grep -Fxq "$(printf '%s\t%s\t%s' "$config" "$target/project with spaces" 'plugin update wf@claude-code-wf --scope project')" "$installer_plugin_log"
  before=$(find "$target" -type f -exec sha256sum {} + | sort)
  : >"$installer_plugin_log"
  install_for "$target" --yes >"$work/plugin-output"
  [[ $before == "$(find "$target" -type f -exec sha256sum {} + | sort)" ]]
  ! grep -q '^refreshed ' "$installer_plugin_log" || exit 1
  echo "installer: $config stale scopes refreshed; config targeting, dry-run and rerun passed"
done
installer_claude_config_dir=''
for config in "$target/.claude" "$target/.claude-alt"; do
  rm -- "$config/CLAUDE.md"
  jq '(.plugins["wf@claude-code-wf"][]) |= (.version = "0.7.1" | .gitCommitSha = "2920701")' \
    "$config/plugins/installed_plugins.json" >"$work/stale-plugins.json"
  cp "$work/stale-plugins.json" "$config/plugins/installed_plugins.json"
done
# A bad record in another account must not matter: the default run never reads it.
printf '%s\n' '{"plugins":{"wf@claude-code-wf":[{"scope":"project"}]}}' >"$target/.claude-alt/plugins/installed_plugins.json"
other_before=$(find "$target/.claude-alt" -printf '%P %y %l\n' | sort)
other_contents=$(find "$target/.claude-alt" -type f -exec sha256sum {} + | sort)
: >"$installer_plugin_log"
install_for "$target" --yes >"$work/plugin-output"
copied "$target/.claude" "$target"
jq -e --arg head "$head" '.plugins["wf@claude-code-wf"] | all(.version == $head and .gitCommitSha == $head)' \
  "$target/.claude/plugins/installed_plugins.json" >/dev/null
[[ $(grep -c '^refreshed ' "$installer_plugin_log") == 2 ]]
[[ $other_before == "$(find "$target/.claude-alt" -printf '%P %y %l\n' | sort)" ]]
[[ $other_contents == "$(find "$target/.claude-alt" -type f -exec sha256sum {} + | sort)" ]]
! grep -Fq '.claude-alt' "$work/plugin-output" "$installer_plugin_log" || exit 1
echo 'installer: default run refreshes only ~/.claude; other Claude config directories untouched'
popd >/dev/null
installer_claude_config_dir=''
installer_plugin_log=''

# The old claude-workflow marketplace id migrates to claude-code-wf, secrets kept.
target="$work/legacy"
config="$target/.claude"
mkdir -p "$config/plugins/cache/claude-workflow/wf/old" "$config/plugins/data/wf-claude-workflow" "$target/proj"
jq -n '{keep: true, enabledPlugins: {"wf@claude-workflow": true, "other@x": false},
  extraKnownMarketplaces: {"claude-workflow": {source: {source: "directory", path: "/old"}}, x: {}},
  pluginConfigs: {"wf@claude-workflow": {options: {jenkins_url: "http://j"}}}}' >"$config/settings.json"
jq -n --arg project "$target/proj" '{version: 2, plugins: {"wf@claude-workflow": [
  {scope: "user", version: "old"}, {scope: "project", projectPath: $project, version: "old"}],
  "other@x": [{scope: "user"}]}}' >"$config/plugins/installed_plugins.json"
jq -n --arg repo "$repo" '{"claude-workflow": {source: {source: "directory", path: $repo}}, x: {source: {}}}' >"$config/plugins/known_marketplaces.json"
jq -n '{pluginSecrets: {"wf@claude-workflow": {jenkins_auth: "wf-secret-canary"}}, other: 1}' >"$config/.credentials.json"
chmod 600 "$config/.credentials.json"
installer_plugin_log="$work/legacy-commands"
: >"$installer_plugin_log"
before=$(find "$target" -type f -exec sha256sum {} + | sort)
install_for "$target" --dry-run >"$work/legacy-output" 2>&1
[[ $before == "$(find "$target" -type f -exec sha256sum {} + | sort)" ]]
grep -Fq 'would migrate wf@claude-workflow to wf@claude-code-wf (installed_plugins secrets cache data)' "$work/legacy-output"
grep -Fq 'would remove marketplace claude-workflow' "$work/legacy-output"
grep -Fq "would install wf@claude-code-wf (scope: project, directory: $target/proj)" "$work/legacy-output"
# A failed scope install keeps the old records so a rerun retries it.
mkdir -p "$target/proj/.claude"
echo '{"enabledPlugins":{"wf@claude-workflow":true}}' >"$target/proj/.claude/settings.json"
touch "$target/proj/fail-install"
if install_for "$target" --yes >"$work/legacy-output" 2>&1; then
  echo 'installer: ignored a failed scope install' >&2
  exit 1
fi
jq -e '.plugins["wf@claude-workflow"] | length == 2' "$config/plugins/installed_plugins.json" >/dev/null
jq -e '.plugins["wf@claude-code-wf"] | map(.scope) == ["user"]' "$config/plugins/installed_plugins.json" >/dev/null
rm -- "$target/proj/fail-install"
install_for "$target" --yes >"$work/legacy-output" 2>&1
! grep -Fq wf-secret-canary "$work/legacy-output" "$installer_plugin_log" || exit 1
! grep -rlF claude-workflow --exclude='*.bak.*' "$config" || exit 1
[[ ! -e $config/plugins/cache/claude-workflow && -d $config/plugins/data/wf-claude-code-wf ]]
jq -e '.keep and .enabledPlugins == {"other@x": false, "wf@claude-code-wf": true}
  and .extraKnownMarketplaces == {x: {}} and .pluginConfigs["wf@claude-code-wf"].options.jenkins_url == "http://j"' \
  "$config/settings.json" >/dev/null
jq -e '.other == 1 and .pluginSecrets == {"wf@claude-code-wf": {jenkins_auth: "wf-secret-canary"}}' "$config/.credentials.json" >/dev/null
[[ $(stat -c %a "$config/.credentials.json" 2>/dev/null || stat -f %Lp "$config/.credentials.json") == 600 ]]
jq -e '.["other@x"] and (.["wf@claude-code-wf"] | map(.scope) == ["user", "project"])' \
  <(jq .plugins "$config/plugins/installed_plugins.json") >/dev/null
jq -e --arg clone "$(clone_of "$target")" 'del(.impeccable) | keys == ["claude-code-wf", "x"] and .["claude-code-wf"].source.path == $clone' "$config/plugins/known_marketplaces.json" >/dev/null
grep -Fxq "$(printf '%s\t%s\t%s' "$config" "$target/proj" 'plugin install wf@claude-code-wf --scope project')" "$installer_plugin_log"
[[ $(grep -c 'plugin install wf@claude-code-wf --scope user' "$installer_plugin_log") == 1 ]]
grep -Fq "note: remove wf@claude-workflow from $target/proj/.claude/settings.json" "$work/legacy-output"
before=$(find "$target" -type f -exec sha256sum {} + | sort)
: >"$installer_plugin_log"
install_for "$target" --yes >"$work/legacy-output" 2>&1
[[ $before == "$(find "$target" -type f -exec sha256sum {} + | sort)" ]]
! grep -Eq 'plugin install|^refreshed ' "$installer_plugin_log" || exit 1
! grep -Fq migrate "$work/legacy-output" || exit 1
installer_plugin_log=''
echo 'installer: old claude-workflow records migrated to claude-code-wf; secrets kept; rerun no-op'

target="$work/invalid-plugin-record"
mkdir -p "$target/.claude/plugins"
printf '%s\n' '{"plugins":{"wf@claude-code-wf":[{"scope":"project"}]}}' >"$target/.claude/plugins/installed_plugins.json"
before=$(find "$target" -printf '%P %y %l\n' | sort)
contents_before=$(find "$target" -type f -exec sha256sum {} + | sort)
if install_for "$target" --yes >"$work/invalid-output" 2>&1; then
  echo 'installer: accepted a bad plugin record' >&2
  exit 1
fi
grep -Fq "$target/.claude/plugins/installed_plugins.json has an unsupported scope or lacks projectPath" "$work/invalid-output"
[[ $before == "$(find "$target" -printf '%P %y %l\n' | sort)" ]]
[[ $contents_before == "$(find "$target" -type f -exec sha256sum {} + | sort)" ]]
echo 'installer: invalid plugin record rejected before any config writes'

# Runner drop-ins: opt-in, credential-free output, backups, no systemctl calls.
dropins() { echo "$1/.config/systemd/user/claude-runner.service.d"; }
target="$work/dropins-skip"
install_for "$target" --yes >"$work/dropin-output"
[[ ! -e $(dropins "$target") ]]
grep -Fq 'runner drop-ins skipped: pass --runner-dropins' "$work/dropin-output"

target="$work/dropins-full"
d=$(dropins "$target")
mkdir -p "$d"
printf '%s\n' '[Service]' 'Environment="HTTPS_PROXY=http://testuser:testpass@127.0.0.1:1"' >"$d/capacity.conf"
chmod 640 "$d/capacity.conf"
before=$(find "$target" -printf '%P %y %l\n' | sort)
install_for "$target" --yes --runner-dropins --dry-run >"$work/dropin-output" 2>&1
[[ $before == "$(find "$target" -printf '%P %y %l\n' | sort)" ]]
grep -Fq 'would install' "$work/dropin-output"
! grep -Fq testpass "$work/dropin-output" || exit 1
install_for "$target" --yes --runner-dropins >"$work/dropin-output" 2>&1
! grep -Fq testpass "$work/dropin-output" || exit 1
grep -Fq 'restart needed: run systemctl --user daemon-reload' "$work/dropin-output"
[[ $(stat -c %a "$d/capacity.conf") == 600 ]]
grep -Fq -e "--base-dir $target/claude-runner --capacity 6" "$d/capacity.conf"
grep -Fq -e "--exec-path $target/.local/bin/wf-runner-claude" "$d/capacity.conf"
wrapper="$target/.local/bin/wf-runner-claude"
[[ -d $target/.local/state/claude-runner && $(stat -c %a "$wrapper") == 755 ]]
! grep -Fq __HOME__ "$wrapper" || exit 1
# Pointing claude at the wrapper itself must not loop.
ln -sf "$wrapper" "$target/.local/bin/claude"
! "$wrapper" --version 2>"$work/wrapper-err" || exit 1
grep -Fq 'refusing to loop' "$work/wrapper-err"
rm "$target/.local/bin/claude"
bak=("$d"/capacity.conf.bak.*)
[[ ${#bak[@]} == 1 && $(stat -c %a "${bak[0]}") == 600 ]]
install_for "$target" --yes --runner-dropins >"$work/dropin-output" 2>&1
grep -Fq 'already up to date' "$work/dropin-output"
! grep -Fq 'restart needed' "$work/dropin-output" || exit 1

! grep -q 'restart\|claude-runner' "$work/systemctl-calls" || exit 1
echo 'installer: runner drop-ins opt-in, redacted, backed up, never restarted'

# Legacy state of the removed stall checks goes; current state stays.
target="$work/legacy-state"
s="$target/.local/state/wf"
mkdir -p "$s/leads" "$s/touched" "$s/lead"
touch "$s/resume-state.tsv" "$s/stall-ok.tsv" "$s/stall-projects.tsv" "$s/stall-state.tsv" \
  "$s/tars-session" "$s/previews.tsv" "$s/lead/x.sent"
before=$(find "$s" -printf '%P %y %l\n' | sort)
install_for "$target" --yes --dry-run >"$work/legacy-output" 2>&1
[[ $before == "$(find "$s" -printf '%P %y %l\n' | sort)" ]]
grep -Fq "would remove legacy state $s/touched" "$work/legacy-output"
install_for "$target" --yes >"$work/legacy-output" 2>&1
for name in leads touched resume-state.tsv stall-ok.tsv stall-projects.tsv stall-state.tsv; do
  [[ ! -e $s/$name ]]
done
[[ -f $s/tars-session && -f $s/previews.tsv && -f $s/lead/x.sent ]]
install_for "$target" --yes >"$work/legacy-output" 2>&1
grep -Fq 'legacy state' "$work/legacy-output" && exit 1
echo 'installer: legacy state removed, current state kept'

# A marketplace on a checkout path moves to the clone; records, options and old links carry over.
target="$work/switch"
config="$target/.claude"
c=$(clone_of "$target")
mkdir -p "$config/plugins" "$target/.local/bin"
jq -n --arg repo "$repo" '{"claude-code-wf": {source: {source: "directory", path: $repo}}}' >"$config/plugins/known_marketplaces.json"
jq -n '{version: 2, plugins: {"wf@claude-code-wf": [{scope: "user", version: "old"}]}}' >"$config/plugins/installed_plugins.json"
jq -n '{pluginConfigs: {"wf@claude-code-wf": {options: {jenkins_url: "http://j/"}}}}' >"$config/settings.json"
ln -s "$repo/global/AGENTS.md" "$config/CLAUDE.md"
ln -s "$repo/scripts/wf-wait.sh" "$target/.local/bin/wf-wait"
installer_plugin_log="$work/switch-commands"
: >"$installer_plugin_log"
install_for "$target" --dry-run >"$work/switch-output" 2>&1
grep -Fq "would point marketplace claude-code-wf at $c (now $repo)" "$work/switch-output"
install_for "$target" --yes >"$work/switch-output" 2>&1
grep -Fq "Jenkins URL trailing slash removed" "$work/switch-output"
jq -e --arg c "$c" '.["claude-code-wf"].source.path == $c' "$config/plugins/known_marketplaces.json" >/dev/null
! grep -q 'marketplace remove' "$installer_plugin_log" || exit 1
grep -q 'plugin update wf@claude-code-wf --scope user' "$installer_plugin_log"
jq -e '.pluginConfigs["wf@claude-code-wf"].options.jenkins_url == "http://j"' "$config/settings.json" >/dev/null
copied "$config" "$target"
[[ $(readlink "$target/.local/bin/wf-wait") == "$c/scripts/wf-wait.sh" ]]
install_for "$target" --yes >"$work/switch-output" 2>&1
grep -Fq "marketplace already added from $c" "$work/switch-output"
installer_plugin_log=''
echo 'installer: marketplace, instructions symlink and command links move from the checkout to the clone'

# A marked copy is replaced; any other CLAUDE.md stops the install untouched.
printf '%s\n' "$marker" 'stale text' >"$config/CLAUDE.md"
install_for "$target" --yes >"$work/switch-output" 2>&1
copied "$config" "$target"
printf 'my own notes\n' >"$config/CLAUDE.md"
if install_for "$target" --yes >"$work/switch-output" 2>&1; then
  echo 'installer: overwrote a CLAUDE.md it did not install' >&2
  exit 1
fi
grep -Fq "$config/CLAUDE.md exists and was not installed by claude-code-wf" "$work/switch-output"
[[ $(<"$config/CLAUDE.md") == 'my own notes' ]]
echo 'installer: marked copy replaced, foreign CLAUDE.md kept and install stopped'

# A dry run with no clone yet still reports the foreign CLAUDE.md.
rm -rf -- "$(clone_of "$target")"
if install_for "$target" --dry-run >"$work/switch-output" 2>&1; then
  echo 'installer: dry run without a clone missed a foreign CLAUDE.md' >&2
  exit 1
fi
grep -Fq "$config/CLAUDE.md exists and was not installed by claude-code-wf" "$work/switch-output"
[[ ! -e $(clone_of "$target") ]]
echo 'installer: dry run without a clone stops on a foreign CLAUDE.md'

# The default install is plugin-only: marketplace plus plugin, nothing else.
target="$work/plugin-only"
mkdir -p "$target"
installer_plugin_only=1 install_for "$target" --yes >"$work/plugin-only-output" 2>&1
[[ ! -e $target/.claude/CLAUDE.md && ! -e $target/.claude/settings.json ]]
[[ ! -e $(clone_of "$target") && ! -e $target/.local/bin/wf-notify ]]
jq -e 'has("claude-code-wf")' "$target/.claude/plugins/known_marketplaces.json" >/dev/null
grep -Fq 'were left alone' "$work/plugin-only-output"
echo 'installer: plugin-only default leaves CLAUDE.md, settings.json and timers alone'

#!/usr/bin/env bash
# Installs the wf workflow for the current user. Idempotent.
#   ./install.sh            plugin only: add this checkout as a marketplace and install wf;
#                           ~/.claude/CLAUDE.md, settings.json, timers and runner files stay untouched
#   ./install.sh --full     the full setup: plugin clone, CLAUDE.md, permissions, timers, Impeccable
#   ./install.sh --yes      no prompt (required without a terminal)
#   ./install.sh --dry-run  show changes only
#   ./install.sh --runner-dropins  with --full, also offer the claude-runner systemd drop-ins
# Requires Claude Code and the hook tools.
set -euo pipefail

repo="$(cd "$(dirname -- "$0")" && pwd)"
# Targets ~/.claude, or the directory CLAUDE_CONFIG_DIR names.
claude_dir=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
[[ $claude_dir == /* ]] || claude_dir="$PWD/$claude_dir"
export CLAUDE_CONFIG_DIR="$claude_dir"
# Leads load the plugin, the wf-* commands and the instructions from this clean
# clone of origin, never from the checkout running the installer.
clone=$HOME/.local/share/wf/plugin
min_version=2.1.295
market=claude-code-wf plugin=wf@claude-code-wf
# Marketplace name before the rename; its records migrate to the new id.
old_market=claude-workflow old_plugin=wf@claude-workflow
imp_repo=pbakaus/impeccable imp_market=impeccable imp_plugin=impeccable@impeccable
yes=0 dry=0 dropins=0 full=0
for arg in "$@"; do
  case $arg in
    --full) full=1 ;;
    --yes) yes=1 ;;
    --dry-run) dry=1 ;;
    --runner-dropins) dropins=1 ;;
    *) echo "unknown option: $arg" >&2; exit 1 ;;
  esac
done

say() { echo "wf: $*"; }
die() { echo "wf: $*" >&2; exit 1; }

confirm() {
  local answer
  if ((!yes)); then
    [[ -t 0 ]] || die "no terminal to confirm changes to $1: rerun with --yes"
    read -rp "wf: apply these changes to $1? [y/N] " answer
    [[ $answer == [yY] ]] || die "aborted"
  fi
}

# 1. Prerequisites. The hooks fail closed, so install nothing without them.
missing=()
for bin in claude jq git gh pnpm node gitleaks; do
  command -v "$bin" >/dev/null || missing+=("$bin")
done
((${#missing[@]} == 0)) || die "missing: ${missing[*]}. Install them and rerun."

version=$(claude --version | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+' | head -n1)
[[ $(printf '%s\n%s\n' "$min_version" "$version" | sort -V | head -n1) == "$min_version" ]] ||
  die "Claude Code $version is older than $min_version (needed for hook onFailure)."

# Plugin-only install (the default): nothing outside Claude Code's plugin records changes.
if ((!full)); then
  if claude plugin marketplace list --json 2>/dev/null | jq -e --arg m "$market" 'any(.[]; .name == $m)' >/dev/null; then
    say "marketplace $market already added"
  elif ((dry)); then
    say "would add marketplace $market from $repo"
  else
    claude plugin marketplace add "$repo"
  fi
  if ((dry)); then
    say "would install $plugin"
  else
    claude plugin install "$plugin"
  fi
  say "plugin installed. CLAUDE.md, settings.json, timers and runner files were left alone; rerun with --full for the full setup."
  exit 0
fi

# Validate the plugin records before any config is written.
say "wf installer. Claude config: $claude_dir"
installed='[]' legacy='[]'
if [[ -f $claude_dir/plugins/installed_plugins.json ]]; then
  installed=$(jq -c --arg id "$plugin" '.plugins[$id] // []' "$claude_dir/plugins/installed_plugins.json")
  legacy=$(jq -c --arg id "$old_plugin" '.plugins[$id] // []' "$claude_dir/plugins/installed_plugins.json")
fi
bad=$(jq -rs 'add | .[] | select((.scope | IN("user", "project", "local") | not) or ((.scope == "project" or .scope == "local") and ((.projectPath | type) != "string" or .projectPath == ""))) | .scope // "missing"' <<<"$installed$legacy")
[[ -z $bad ]] || die "wf plugin record in $claude_dir/plugins/installed_plugins.json has an unsupported scope or lacks projectPath (scope: ${bad//$'\n'/, }); fix or reinstall it."

# 2. The plugin clone and the instructions copy. A new clone takes origin/main;
# an existing one only fast-forwards. wf-plugin-sync.sh validates the plugin,
# then writes ~/.claude/CLAUDE.md as a marked copy of global/AGENTS.md.
ensure_clone() {
  local origin
  if [[ ! -d $clone/.git ]]; then
    [[ ! -e $clone ]] || die "$clone exists and is not a git clone; remove it and rerun."
    origin=${WF_PLUGIN_ORIGIN:-$(git -C "$repo" remote get-url origin)} || die "no origin remote in $repo"
    if ((dry)); then
      "$repo/scripts/wf-plugin-sync.sh" --check-target || die "the install would stop here; fix the error above and rerun."
      say "would clone $origin (main) into $clone and copy its global/AGENTS.md to $claude_dir/CLAUDE.md"
      return
    fi
    mkdir -p -- "$(dirname -- "$clone")"
    git clone -q --branch main -- "$origin" "$clone" || die "cannot clone $origin into $clone"
    say "cloned $origin into $clone"
  fi
  local args=(--no-plugin)
  ((!dry)) || args+=(--dry-run)
  "$repo/scripts/wf-plugin-sync.sh" "${args[@]}" || die "plugin clone $clone not synced; fix the error above and rerun."
}
ensure_clone

link() {
  local src=$1 target=$2 resolved=''
  [[ ! -L $target ]] || resolved=$(readlink -m "$target")
  if [[ $resolved == "$src" ]]; then
    say "$target already linked"
    return
  fi
  # Links into the clone or into this checkout (the old install) are ours.
  if [[ -L $target && ( $resolved == "$repo/"* || $resolved == "$clone/"* ) ]]; then
    if ((dry)); then
      say "would replace $target -> $src"
      return
    fi
    rm "$target"
  elif [[ -e $target || -L $target ]]; then
    die "$target exists and is not ours. Merge it into $src, remove it, and rerun."
  fi
  if ((dry)); then
    say "would link $target -> $src"
  else
    mkdir -p "$(dirname -- "$target")"
    ln -s "$src" "$target"
    say "linked $target"
  fi
}

install_claude_config() (
  set -e  # the caller turns errexit off to report an incomplete install
  local settings="$claude_dir/settings.json"

  # 3. Permissions and attribution, merged into settings.json.
  current='{}'
  [[ -f $settings ]] && current=$(cat "$settings")
  # The old marketplace's enable flag and plugin options move to the new id.
  merged=$(jq --slurpfile p "$repo/settings.permissions.json" --arg repo "$repo" --arg old "$old_plugin" --arg new "$plugin" --arg om "$old_market" '
    def union(a; b): (a // []) + ((b // []) - (a // []));
    def rekey(k): if (.[k] // {}) | has($old) then .[k][$new] //= .[k][$old] | del(.[k][$old]) else . end;
    rekey("enabledPlugins") | rekey("pluginConfigs")
    | if (.extraKnownMarketplaces // {}) | has($om) then del(.extraKnownMarketplaces[$om]) else . end
    | .permissions.allow = union(.permissions.allow; $p[0].permissions.allow
        + ["Bash(\($repo)/install.sh --yes)", "Bash(env -u CLAUDE_CONFIG_DIR \($repo)/install.sh --yes)"])
    | .autoMode.allow = ["$defaults"] + (union(.autoMode.allow; $p[0].autoMode.allow) - ["$defaults"] - ($p[0].retiredAutoModeAllow // []))
    | .permissions.deny = union(.permissions.deny; $p[0].permissions.deny)
    | .permissions.ask = union(.permissions.ask; $p[0].permissions.ask) - ($p[0].retiredAsk // [])
    | if (.pluginConfigs[$new].options.jenkins_url? | type) == "string"
      then .pluginConfigs[$new].options.jenkins_url |= sub("/+$"; "") else . end
    | .attribution = ((.attribution // {}) + $p[0].attribution)
    | .["env"] = ((.["env"] // {}) + $p[0]["env"])
    | . + ($p[0] | {autoMemoryEnabled, autoMemoryDirectory, autoCompactEnabled})
  ' <<<"$current")

  if [[ "$(jq -S . <<<"$current")" == "$(jq -S . <<<"$merged")" ]]; then
    say "$settings already up to date"
  else
    # Settings can hold tokens; report only what the workflow adds, never values.
    say "$settings: $(jq -rs '.[0] as $c | .[1] as $m
      | [("allow", "deny", "ask") as $k
        | (($m.permissions[$k] // []) - ($c.permissions[$k] // []) | length) as $n
        | select($n > 0) | "+\($n) \($k) rules"]
      + ((($m.autoMode.allow // []) - ($c.autoMode.allow // []) | length) as $n | if $n > 0 then ["+\($n) autoMode rules"] else [] end)
      + ((($c.autoMode.allow // []) - ($m.autoMode.allow // []) | length) as $n | if $n > 0 then ["-\($n) retired autoMode rules"] else [] end)
      + ((($c.permissions.ask // []) - ($m.permissions.ask // []) | length) as $n | if $n > 0 then ["-\($n) retired ask rules"] else [] end)
      + (if $c.pluginConfigs[$new].options.jenkins_url? != $m.pluginConfigs[$new].options.jenkins_url?
           and $c.pluginConfigs[$new] != null then ["Jenkins URL trailing slash removed"] else [] end)
      + (if $c.attribution != $m.attribution then ["attribution updated"] else [] end)
      + (if $c["env"] != $m["env"] then ["env updated"] else [] end)
      + (if $c.autoMemoryEnabled != $m.autoMemoryEnabled or $c.autoMemoryDirectory != $m.autoMemoryDirectory
           or $c.autoCompactEnabled != $m.autoCompactEnabled then ["memory/compaction settings updated"] else [] end)
      + (if $c.enabledPlugins != $m.enabledPlugins or (($c.pluginConfigs // {}) | keys) != (($m.pluginConfigs // {}) | keys)
           or $c.extraKnownMarketplaces != $m.extraKnownMarketplaces then ["old marketplace entries moved"] else [] end)
      | if length > 0 then join(", ") else "other changes" end' --arg new "$plugin" <<<"$current$merged") (values hidden)"
    if ((dry)); then
      say "would update $settings"
    else
      confirm "$settings"
      [[ -f $settings ]] && cp "$settings" "$settings.bak.$(date +%Y%m%d%H%M%S)"
      tmp=$(mktemp)
      jq . <<<"$merged" >"$tmp" && mv "$tmp" "$settings"
      say "updated $settings (backup kept)"
    fi
  fi

  # 4. Plugin. The CLI matches marketplaces by path and keeps the first name,
  # so the old entry must go before the add. Adding the clone under the name a
  # checkout path holds repoints that entry and keeps the plugin's options,
  # secrets and data; 'marketplace remove' would delete them.
  if jq -e --arg m "$old_market" 'has($m)' "$claude_dir/plugins/known_marketplaces.json" >/dev/null 2>&1; then
    if ((dry)); then
      say "would remove marketplace $old_market"
    else
      # shellcheck disable=SC2016  # jq program
      json_edit "$claude_dir/plugins/known_marketplaces.json" --arg m "$old_market" 'del(.[$m])'
      say "removed marketplace $old_market"
    fi
  fi
  local market_path
  market_path=$({ claude plugin marketplace list --json 2>/dev/null || echo '[]'; } | jq -r --arg m "$market" '.[] | select(.name == $m) | .path // ""')
  if [[ $market_path == "$clone" ]]; then
    say "marketplace already added from $clone"
  elif ((dry)); then
    say "would point marketplace $market at $clone${market_path:+ (now $market_path)}"
  else
    claude plugin marketplace add "$clone"
    market_path=$(claude plugin marketplace list --json | jq -r --arg m "$market" '.[] | select(.name == $m) | .path // ""')
    [[ $market_path == "$clone" ]] || die "marketplace $market still points at '$market_path', not $clone"
  fi

  if [[ $installed != '[]' ]]; then
    if ((dry)); then
      say "would update marketplace $market"
    else
      claude plugin marketplace update "$market" >/dev/null
    fi
    # Updates affect one scope in the current project, not every install record.
    while IFS= read -r entry; do
      scope=$(jq -er .scope <<<"$entry")
      plugin_project="$PWD"
      if [[ $scope == project || $scope == local ]]; then
        plugin_project=$(jq -er .projectPath <<<"$entry")
      fi
      if ((dry)); then
        say "would refresh installed plugin wf from $clone (scope: $scope, directory: $plugin_project)"
      else
        (cd -- "$plugin_project" && claude plugin update "$plugin" --scope "$scope") >/dev/null
        say "plugin wf refreshed from $clone (scope: $scope, directory: $plugin_project)"
      fi
    done < <(jq -c '.[]' <<<"$installed")
  elif [[ $legacy == '[]' ]]; then
    if ((dry)); then
      say "would install $plugin"
    else
      claude plugin install "$plugin"
    fi
  fi

  # Install the new id in every scope the old id had and the new one lacks.
  # Old records stay until all succeed, so a rerun retries the rest; the old
  # marketplace is already gone, so only that rerun restores a working plugin.
  while IFS= read -r entry; do
    scope=$(jq -er .scope <<<"$entry")
    plugin_project="$PWD"
    [[ $scope == user ]] || plugin_project=$(jq -er .projectPath <<<"$entry")
    if ((dry)); then
      say "would install $plugin (scope: $scope, directory: $plugin_project)"
    else
      (cd -- "$plugin_project" && claude plugin install "$plugin" --scope "$scope")
    fi
    file="$plugin_project/.claude/settings.json"
    [[ $scope != local ]] || file="$plugin_project/.claude/settings.local.json"
    if [[ $scope != user ]] && grep -Fqs "$old_plugin" "$file"; then
      say "note: remove $old_plugin from $file"
    fi
  done < <(jq -c --argjson have "$installed" \
    '.[] | select(. as $o | $have | any(.scope == $o.scope and .projectPath == $o.projectPath) | not)' <<<"$legacy")

  # Impeccable design plugin, user scope. The CLI has no version flag, so the
  # 4.12.0 pin is the marketplace's current release; a rerun never updates it.
  if claude plugin marketplace list --json 2>/dev/null | jq -e --arg m "$imp_market" 'any(.[]; .name == $m)' >/dev/null; then
    say "marketplace $imp_market already added"
  elif ((dry)); then
    say "would add marketplace $imp_repo"
  else
    claude plugin marketplace add "$imp_repo"
  fi
  if jq -e --arg id "$imp_plugin" 'any(.plugins[$id][]?; .scope == "user")' "$claude_dir/plugins/installed_plugins.json" >/dev/null 2>&1; then
    say "plugin $imp_plugin already installed"
  elif ((dry)); then
    say "would install $imp_plugin (scope: user)"
  else
    claude plugin install "$imp_plugin" --scope user
  fi
  migrate_legacy
)

# Rewrites a JSON file in place, keeping its mode; prints nothing it reads.
json_edit() {
  local file=$1 tmp
  shift
  [[ -f $file ]] || return 0
  tmp=$(mktemp "$file.XXXXXX")
  chmod --reference="$file" "$tmp" 2>/dev/null || chmod "$(stat -f %Lp "$file")" "$tmp"
  jq "$@" "$file" >"$tmp" || { rm -f -- "$tmp"; return 1; }
  mv -- "$tmp" "$file"
}

# Removes the remaining traces of the old marketplace id from Claude's plugin registries.
# Plugin secrets move to the new id. Safe to rerun.
# shellcheck disable=SC2016  # the single-quoted arguments are jq programs
migrate_legacy() {
  local plugins="$claude_dir/plugins" creds="$claude_dir/.credentials.json" found=()
  jq -e --arg id "$old_plugin" '.plugins | has($id)' "$plugins/installed_plugins.json" >/dev/null 2>&1 && found+=(installed_plugins)
  jq -e --arg id "$old_plugin" '.pluginSecrets // {} | has($id)' "$creds" >/dev/null 2>&1 && found+=(secrets)
  [[ -e $plugins/cache/$old_market ]] && found+=(cache)
  [[ -e $plugins/data/wf-$old_market ]] && found+=(data)
  ((${#found[@]})) || return 0
  if ((dry)); then
    say "would migrate $old_plugin to $plugin (${found[*]})"
    return
  fi
  json_edit "$plugins/installed_plugins.json" --arg id "$old_plugin" 'del(.plugins[$id])'
  [[ " ${found[*]} " != *" secrets "* ]] || json_edit "$creds" --arg old "$old_plugin" --arg new "$plugin" \
    '.pluginSecrets[$new] //= .pluginSecrets[$old] | del(.pluginSecrets[$old])'
  rm -rf -- "${plugins:?}/cache/$old_market"
  if [[ -e $plugins/data/wf-$old_market && ! -e $plugins/data/wf-$market ]]; then
    mv -- "$plugins/data/wf-$old_market" "$plugins/data/wf-$market"
  else
    rm -rf -- "${plugins:?}/data/wf-$old_market"
  fi
  say "migrated $old_plugin to $plugin (${found[*]})"
}

# TARS's state folder (its auto memory) and the wf-* commands (wf-shots, wf-wait, wf-notify and the rest) are user-level, outside the Claude config.
install_tars_files() {
  local mem="$HOME/.local/share/wf/tars"
  if ((dry)); then
    local d
    for d in "$mem" "$mem/projects"; do
      if [[ ! -d $d ]]; then
        say "would create $d (mode 700)"
      elif [[ $(stat -c %a "$d" 2>/dev/null || stat -f %Lp "$d") != 700 ]]; then
        say "would set mode 700 on $d"
      else
        say "$d already private"
      fi
    done
  else
    mkdir -p "$mem/projects"
    chmod 700 "$mem" "$mem/projects"
    say "TARS state folder $mem ready"
  fi
  local cmd
  for cmd in wf-shots wf-rules wf-detect wf-wait wf-jenkins wf-labels wf-notify; do
    link "$clone/scripts/$cmd.sh" "$HOME/.local/bin/$cmd"
  done
  remove_legacy_state
}

# State files of the removed stall checks and Lead board; nothing reads them now.
remove_legacy_state() {
  local state="$HOME/.local/state/wf" name
  for name in leads resume-state.tsv stall-ok.tsv stall-projects.tsv stall-state.tsv touched; do
    [[ -e $state/$name || -L $state/$name ]] || continue
    if ((dry)); then
      say "would remove legacy state $state/$name"
    else
      rm -r -- "${state:?}/$name"
      say "removed legacy state $state/$name"
    fi
  done
}

# Optional systemd user drop-ins for claude-runner.service, rendered from systemd/runner/*.conf.example.
# The proxy userinfo is a credential: carried over from the installed file, never printed.
# The runner's --exec-path wrapper, which starts every session in auto permission mode,
# and the log folder its --log-file names. capacity.conf needs both, so drop-ins are skipped without them.
install_runner_wrapper() {
  local wrapper="$HOME/.local/bin/wf-runner-claude" rendered tmp
  rendered=$(<"$repo/systemd/runner/claude-auto.sh")
  rendered=${rendered//__HOME__/"$HOME"}
  if [[ -f $wrapper && ! -L $wrapper && $(<"$wrapper") == "$rendered" ]]; then
    ((dry)) || mkdir -p "$HOME/.local/state/claude-runner"
    say "$wrapper already up to date"
    return 0
  fi
  if [[ -e $wrapper || -L $wrapper ]] && ! grep -Fq 'wf-runner-claude' "$wrapper" 2>/dev/null; then
    say "runner drop-ins skipped: $wrapper exists and is not ours"
    return 1
  fi
  if ((dry)); then
    say "would install $wrapper and create $HOME/.local/state/claude-runner"
    return 0
  fi
  mkdir -p "$HOME/.local/state/claude-runner" "$HOME/.local/bin"
  tmp=$(mktemp "$HOME/.local/bin/.wf-runner-claude.XXXXXX")
  printf '%s\n' "$rendered" >"$tmp"
  chmod 755 "$tmp"
  mv -- "$tmp" "$wrapper"
  say "installed $wrapper"
}

install_runner_dropins() {
  local dir="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/claude-runner.service.d"
  local answer name tpl target rendered tmp old installed_any=0
  if ! command -v systemctl >/dev/null; then
    say "runner drop-ins skipped: systemctl not found"
    return
  fi
  if ((!dropins)); then
    if ((yes)); then
      say "runner drop-ins skipped: pass --runner-dropins"
      return
    elif [[ ! -t 0 ]]; then
      say "runner drop-ins skipped: no terminal to ask; pass --runner-dropins"
      return
    fi
    read -rp "wf: install runner drop-ins? [y/N] " answer
    [[ $answer == [yY] ]] || { say "runner drop-ins skipped"; return; }
  fi
  install_runner_wrapper || return 0
  local templates=(capacity)
  for name in "${templates[@]}"; do
    tpl="$repo/systemd/runner/$name.conf.example"
    target="$dir/$name.conf"
    rendered=$(<"$tpl")
    rendered=${rendered//__HOME__/"$HOME"}
    rendered+=$'\n'
    if [[ -f $target ]] && [[ $(<"$target")$'\n' == "$rendered" ]]; then
      say "$target already up to date"
      continue
    fi
    # Redact before diffing so the userinfo never reaches the output.
    old=/dev/null
    [[ ! -f $target ]] || old=$target
    diff -u --label "$target" --label "$name.conf (new)" \
      <(sed 's#//[^/@]*@#//<userinfo>@#g' "$old") \
      <(printf '%s' "$rendered" | sed 's#//[^/@]*@#//<userinfo>@#g') || true
    if ((dry)); then
      say "would install $target"
      continue
    fi
    if ((!yes)); then
      [[ -t 0 ]] || { say "$name.conf skipped: no terminal to confirm"; continue; }
      read -rp "wf: write $target? [y/N] " answer
      [[ $answer == [yY] ]] || { say "$name.conf skipped"; continue; }
    fi
    mkdir -p "$dir"
    if [[ -f $target ]]; then
      cp -p "$target" "$target.bak.$(date +%Y%m%d%H%M%S)"
      chmod 600 "$target".bak.*
    fi
    tmp=$(mktemp "$dir/.$name.conf.XXXXXX")
    chmod 600 "$tmp"
    printf '%s' "$rendered" >"$tmp"
    mv -- "$tmp" "$target"
    if [[ $old == /dev/null ]]; then
      say "installed $target"
    else
      say "installed $target (backup kept)"
    fi
    installed_any=1
  done
  ((!installed_any)) || say "restart needed: run systemctl --user daemon-reload && systemctl --user restart claude-runner (not done by the installer)"
}

# Outside an || list, so the subshell's own set -e stops it at the first failure.
set +e
install_claude_config
status=$?
set -e
((status == 0)) || die "Claude config $claude_dir: installation incomplete (settings may already be updated); fix the error above and rerun."

# The daily wf-clean and hourly wf-plugin-sync timers, run from the clone.
install_timers() {
  if ! command -v systemctl >/dev/null; then
    say "timers skipped: systemctl not found"
  elif [[ $claude_dir != "$HOME/.claude" ]]; then
    # The timer refreshes ~/.claude only.
    say "timers skipped: they serve ~/.claude, not $claude_dir"
  elif ((dry)); then
    say "would install the wf-clean and wf-plugin-sync user timers from $clone"
  else
    if "$clone/scripts/install-clean-timer.sh"; then
      say "wf-clean and wf-plugin-sync timers enabled"
    else
      say "warning: timers not installed; rerun $clone/scripts/install-clean-timer.sh"
    fi
  fi
}

install_tars_files
install_timers
install_runner_dropins

if ((dry)); then
  say "would install pinned Modern Web Guidance"
else
  "$repo/scripts/web-guidance.sh" install || say "warning: Modern Web Guidance not installed; rerun scripts/web-guidance.sh install"
fi

say "wf installed. Set MCP credentials: see Install in the README."

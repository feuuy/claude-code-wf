#!/usr/bin/env bash
# Fast-forwards the wf plugin clone to origin/main, refreshes the plugin from
# it and recopies the global instructions to ~/.claude/CLAUDE.md.
# Refuses a dirty clone, a clone off main, or local commits origin/main lacks.
# Usage: wf-plugin-sync.sh [--no-plugin] [--dry-run] [--check-target]
#   --no-plugin     skip the marketplace and plugin update (install.sh does its own)
#   --dry-run       fetch nothing, write nothing; report what would change
#   --check-target  only check that ~/.claude/CLAUDE.md may be replaced
set -euo pipefail

clone=$HOME/.local/share/wf/plugin
claude_dir=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
marker='<!-- installed by claude-code-wf; edits are overwritten -->'
market=claude-code-wf plugin=wf@claude-code-wf
no_plugin=0 dry=0 check_only=0
for arg in "$@"; do
  case $arg in
    --no-plugin) no_plugin=1 ;;
    --dry-run) dry=1 ;;
    --check-target) check_only=1 ;;
    *) echo "usage: wf-plugin-sync.sh [--no-plugin] [--dry-run] [--check-target]" >&2; exit 2 ;;
  esac
done

say() { echo "wf-plugin-sync: $*"; }
die() { echo "wf-plugin-sync: $*" >&2; exit 1; }
g() { git -C "$clone" --no-optional-locks "$@"; }

# Replaces only a marked copy or a symlink to a checkout's global/AGENTS.md
# or legacy global/CLAUDE.md (the old install); any other file stops here.
target=$claude_dir/CLAUDE.md
check_target() {
  if [[ -L $target ]]; then
    [[ $(readlink -- "$target") == */global/AGENTS.md || $(readlink -- "$target") == */global/CLAUDE.md ]] ||
      die "$target links elsewhere ($(readlink -- "$target")); remove it and rerun"
  elif [[ -f $target ]]; then
    [[ $(head -n1 -- "$target") == "$marker" ]] ||
      die "$target exists and was not installed by claude-code-wf; merge it into global/AGENTS.md, remove it and rerun"
  elif [[ -e $target ]]; then
    die "$target is not a regular file; remove it and rerun"
  fi
}
if ((check_only)); then
  check_target
  exit 0
fi

[[ -d $clone/.git ]] || die "no clone at $clone; run install.sh"
if ((!dry)); then
  exec 9>"$clone/.git/wf-plugin-sync.lock"
  flock -w 120 9 || die "another sync holds $clone/.git/wf-plugin-sync.lock"
fi

[[ $(g symbolic-ref -q --short HEAD || true) == main ]] || die "$clone is not on main; check it out and rerun"
[[ -z $(g status --porcelain) ]] || die "$clone has local changes; the clone must stay clean (git -C $clone status)"

if ((dry)); then
  say "would fast-forward $clone to origin/main"
else
  g fetch -q origin main
  head=$(g rev-parse HEAD) upstream=$(g rev-parse origin/main)
  if [[ $head == "$upstream" ]]; then
    say "$clone already at origin/main (${head:0:12})"
  else
    g merge-base --is-ancestor HEAD origin/main ||
      die "$clone has commits origin/main lacks; it must only fast-forward (git -C $clone log origin/main..HEAD)"
    g merge -q --ff-only origin/main
    say "fast-forwarded $clone to ${upstream:0:12}"
  fi
  claude plugin validate "$clone" >/dev/null || die "plugin validation failed: run 'claude plugin validate $clone'"
fi

if ((!no_plugin)); then
  if ((dry)); then
    say "would update marketplace $market and plugin $plugin"
  else
    claude plugin marketplace update "$market" >/dev/null
    claude plugin update "$plugin" >/dev/null
    say "plugin $plugin updated"
  fi
fi

# The instructions copy.
want="$marker"$'\n'"$(<"$clone/global/AGENTS.md")"$'\n'
if [[ ! -L $target && -f $target && $(<"$target")$'\n' == "$want" ]]; then
  say "$target already up to date"
  exit 0
fi
check_target
if ((dry)); then
  say "would copy $clone/global/AGENTS.md to $target"
  exit 0
fi
mkdir -p -- "$claude_dir"
tmp=$(mktemp "$claude_dir/.CLAUDE.md.XXXXXX")
chmod 644 "$tmp"
printf '%s' "$want" >"$tmp"
mv -f -- "$tmp" "$target"
say "copied $clone/global/AGENTS.md to $target"

# TARS state folder

`~/.local/share/wf/tars/` (mode 700, created by `install.sh`) is TARS's auto memory directory (`autoMemoryDirectory`). There is one permanent TARS session and no successor; this folder is what it keeps across compression and runner restarts. It is a user-level setting, so interactive sessions on this host load it too; if they write here, they use the files and layout below. Private facts live here; durable workflow rules go to the repo by PR, never here. One fact in one file: update in place, no duplicates, no handover files (Lead handoffs live in `~/.cache/wf/handover/`).

```
~/.local/share/wf/tars/
  MEMORY.md         index, loaded at session start
  preferences.md    operator preferences
  decisions.md      decisions log
  host.md           runner, context tooling, previews, accounts, gotchas
  projects/<name>.md  one per project
```

## MEMORY.md

Short index, under 40 lines: one line per file with what it holds, then one line per active project: path and a short label (phase and next step live in the project file). Keep it current; it is the only file that loads by itself.

```
# TARS state
- preferences.md: operator preferences
- decisions.md: decisions log (newest last)
- host.md: runner, context tooling, previews, accounts, gotchas
## Projects
- projects/myapp.md: MyApp web app
```

## projects/<name>.md

```
# <Project>
Goal: <one line>
Repo: <absolute path>  Plan: <path or link>
Phase: scope | plan | slice <n>/<total> | done
Sessions: <session id> <title> <state>
Branches/worktrees: <list>
Previews and logins: <url, port, unit; never passwords>
Artifacts: <doc path> -> <url>
Open decisions: <what, for whom, since>
Paused: <state to resume from, or none>
Notes: <progress and FYI for the operator, never reported; newest last>
Unsent reports: <wf-notify exit 3: status, first line, spooled or rejected, date; or none>
Cost so far: <$ at list prices, date>
```

## preferences.md

One line per preference: what the operator wants, where it applies, date learned. Example: `Design: dark-first marketing sites (2026-11-20)`.

## decisions.md

Append-only log, newest last: `<date> <project> <decision> (<operator | TARS>)`. Reserved decisions name the operator's words.

## host.md

Runner and context-tooling setup, preview ports and units, which accounts exist (names only, never secrets), and gotchas with their fix. Sections: Runner, Context, Previews, Accounts, Gotchas.

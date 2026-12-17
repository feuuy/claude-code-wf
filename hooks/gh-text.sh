# shellcheck shell=bash
# Style check for text the workflow writes to GitHub (skills/standards/references/github-writing.md).
# Sourced by git-guard.sh, not executed.
#
# gh_text_check <pr|issue|release|commit> <title> <body>
#   Prints one "<rule>: <message>" line per finding; returns 1 when there is any.
#   An empty title or body is not checked (an edit may change only one of them).
#   A last line starting "Size:" or "Refs:" is a footer and is ignored.

gh_text_check() {
  local kind=$1 title=$2 body=$3 found=0 footer last
  local id='[SFH][0-9]{1,3}[a-z]?'
  say() { printf '%s: %s\n' "$1" "$2"; found=1; }

  if [[ -n $title ]]; then
    # A slice ID leads the title ("S12: ...", "F2 follow-ups ...") or trails it in parentheses ("(S10)").
    # Technical names like S3, H1 or F5 inside a title are fine.
    if grep -Eq "[Ss]lice +${id}([^A-Za-z0-9]|\$)|^${id}(:|,| -| (carried|follow-?ups?|gaps?)([^A-Za-z]|\$))|\\(S[0-9]{1,3}[a-z]?(, *S[0-9]{1,3}[a-z]?)*\\)\$" <<<"$title"; then
      say title-slice-id "the title carries a slice or plan ID; say what the change does for people"
    fi
    if grep -Eiq 'carried (gaps?|past|over)|follow-?ups? from (the )?(review|slice|qa)|checks and deviations|deviations (carried|from the plan)|wf-status:' <<<"$title"; then
      say title-process-words "the title uses process words (carried gaps, deviations, follow-ups from review, status text); name the problem or the change"
    fi
    ((${#title} <= 80)) || say title-length "the title is ${#title} characters; keep it to 72, 80 at most"
  fi

  [[ -n $body ]] || return $((found))
  # Drop the footer line; it may hold the size or an internal reference.
  last=$(grep -v '^[[:space:]]*$' <<<"$body" | tail -n 1 || true)
  if [[ $last =~ ^(Size|Refs?):\  ]]; then
    footer=$last
    body=${body%"$footer"*}
  fi
  grep -Eiq 'wf-status:' <<<"$body" && say wf-status "a WF-STATUS block belongs in the session, not on GitHub"
  if grep -Eiq '(^|[^a-z])carried (gaps?|past|over)|deviations\.md|^#{1,6} *deviations|deviation rows?|deviations? [0-9]+ ?(–|-|to) ?[0-9]+' <<<"$body"; then
    say process-section "internal 'deviations' or 'carried gaps' wording; describe the behaviour or open an ordinary issue"
  fi
  if grep -Eiq "opus review|reviewed by opus|review rounds?|(review|qa|fix) round [0-9]|round [0-9] (review|qa)|qa round|product qa|verdict\.md|scores\.tsv|(^|[^A-Za-z0-9])UI-[0-9]{1,2}([^0-9]|\$)" <<<"$body"; then
    say review-log "reviewer or QA round log; say what was tested, not how often it was reviewed"
  fi
  if grep -Eq "[Ss]lice +${id}([^A-Za-z0-9]|\$)|(^|[^A-Za-z0-9])${id} of docs/" <<<"$body"; then
    say slice-id "slice, plan or spec reference in the body; put an internal reference only in a last 'Refs:' line"
  fi
  # A path inside backticks describes the workflow, it does not hand the reader a file.
  # shellcheck disable=SC2001,SC2016  # the backticks are literal
  if sed 's/`[^`]*`//g' <<<"$body" | grep -Eq '(^|[^A-Za-z0-9_.-])(/tmp/|~/\.cache/|/home/[a-z]+/)'; then
    say local-path "local scratch path in the body; readers cannot open it"
  fi
  # Dumps and size limits apply to pull requests; issues and release notes may quote logs and traces.
  [[ $kind == pr ]] || return $((found))
  if awk '/^[[:space:]]*```/ { if (open && n > 15) bad = 1; open = !open; n = 0; next } open { n++ } END { exit !bad }' <<<"$body"; then
    say check-dump "fenced block over 15 lines; summarise what was run and the result"
  fi
  if (($(grep -Ec '^[[:space:]]*(✓|✔|✗|PASS|FAIL|ok)[[:space:]]' <<<"$body" || true) >= 5)); then
    say check-dump "list of pass/fail lines; summarise what was run and the result"
  fi
  if (($(wc -l <<<"$body") > 100 || ${#body} > 5000)); then
    say body-length "the body is over 100 lines or 5,000 characters; keep what a reviewer needs"
  fi
  return $((found))
}

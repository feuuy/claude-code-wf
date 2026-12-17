#!/usr/bin/env bash
# Tests scripts/wf-rules.sh and scripts/wf-detect.sh (with a stub npx) on small fixtures.
set -uo pipefail
scripts=$(cd "$(dirname "$0")/.." && pwd)/scripts
work=$(mktemp -d)
trap 'rm -r -- "$work"' EXIT
pass=0 fail=0
check() {
  local name=$1; shift
  if "$@"; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL: $name"; fi
}
lacks() { ! grep -q -- "$1" <<<"$2"; }

p=$work/bad
mkdir -p "$p/app" "$p/components/ui" "$p/docs/design/a" "$p/public"
cat >"$p/app/page.tsx" <<'TSX'
import { motion, useScroll, useTransform } from 'motion/react'
export default function Page() {
  const { scrollYProgress } = useScroll()
  const y = useTransform(scrollYProgress, [0, 1], [0, 80])
  return <main>
    <link href="https://fonts.googleapis.com/css2?family=Inter" rel="stylesheet" />
    <img src="https://images.example.com/a.jpg" alt="" />
    <motion.section initial={{ opacity: 0 }} whileInView={{ opacity: 1 }} style={{ y }} />
    <motion.div exit={{ opacity: 0 }} />
    <svg viewBox="0 0 10 10"><path d="M0 0L10 10" /></svg>
    {/* wf-rules-ok: chart axis from the chart library */}
    <svg viewBox="0 0 1 1" />
  </main>
}
TSX
echo '<svg viewBox="0 0 24 24"></svg>' >"$p/components/ui/icon.tsx"
cat >"$p/docs/design/a/still.html" <<'HTML'
<html><body><!-- wf-rules-ok: icon icons/lucide/arrow.svg -->
<svg viewBox="0 0 24 24"></svg>
<svg><path d="M10 80 C 40 10, 65 10, 95 80"/></svg></body></html>
HTML
echo '# A' >"$p/docs/design/a/README.md"
echo '## Visuals' >>"$p/docs/design/a/README.md"
echo '- peep-1.svg: Open Peeps, CC0' >>"$p/docs/design/a/README.md"
touch "$p/public/peep-1.svg" "$p/public/hero.webp" "$p/public/favicon.ico"

out=$("$scripts/wf-rules.sh" "$p"); rc=$?
check "findings exit 2" test "$rc" -eq 2
for rule in font-cdn remote-image hidden-at-rest inline-svg reduced-motion; do
  check "reports $rule" grep -q "^app/page.tsx:[0-9]*: $rule:" <<<"$out"
done
check "one inline-svg in page (waiver honoured)" test "$(grep -c '^app/page.tsx:[0-9]*: inline-svg:' <<<"$out")" -eq 1
check "exit= opacity not reported" test "$(grep -c ': hidden-at-rest:' <<<"$out")" -eq 1
check "allowlisted svg not reported" lacks '^components/ui/\|^docs/design/a/still.html:2:' "$out"
check "unwaived still svg reported" grep -q '^docs/design/a/still.html:3: inline-svg:' <<<"$out"
check "uncredited asset reported" grep -q '^public/hero.webp:1: asset-credit:' <<<"$out"
check "credited asset not reported" lacks peep-1 "$out"

g=$work/good
mkdir -p "$g/app"
cat >"$g/app/page.tsx" <<'TSX'
import { motion, useReducedMotion, useScroll } from 'motion/react'
export default function Page() {
  const reduce = useReducedMotion()
  const { scrollYProgress } = useScroll()
  return <motion.section initial={{ y: 24 }} whileInView={{ y: 0 }} className="opacity-90" />
}
TSX
out=$("$scripts/wf-rules.sh" "$g"); rc=$?
check "clean exit 0" test "$rc" -eq 0
check "clean prints nothing" test -z "$out"
"$scripts/wf-rules.sh" "$work/missing" 2>/dev/null; check "missing dir exit 1" test $? -eq 1

# wf-detect with a stub npx that logs its arguments and exits with $STUB_RC.
mkdir -p "$work/bin"
cat >"$work/bin/npx" <<STUB
#!/usr/bin/env bash
echo "\$*" >>"$work/npx.log"
exit "\${STUB_RC:-0}"
STUB
chmod +x "$work/bin/npx"
(cd "$g" && PATH="$work/bin:$PATH" IMPECCABLE_BROWSER=/bin/true "$scripts/wf-detect.sh" --url http://127.0.0.1:3000/ / pricing >/dev/null); rc=$?
check "detect clean exit 0" test "$rc" -eq 0
check "detect scans source" grep -q 'detect --no-advisory app$' "$work/npx.log"
check "detect scans 2 routes x 2 viewports" test "$(grep -c -- '--viewport' "$work/npx.log")" -eq 4
check "detect route url" grep -q -- '--viewport 390x844 http://127.0.0.1:3000/pricing' "$work/npx.log"
(cd "$g" && PATH="$work/bin:$PATH" STUB_RC=2 "$scripts/wf-detect.sh" >/dev/null); rc=$?
check "detect findings exit 2" test "$rc" -eq 2
(cd "$g" && PATH="$work/bin:$PATH" STUB_RC=1 "$scripts/wf-detect.sh" >/dev/null); rc=$?
check "detect scan failure exit 1" test "$rc" -eq 1
(cd "$g" && PATH="$work/bin:$PATH" STUB_RC=127 "$scripts/wf-detect.sh" >/dev/null); rc=$?
check "detect other error exit 1" test "$rc" -eq 1

echo "wf-rules: $pass passed, $fail failed"
((fail == 0))

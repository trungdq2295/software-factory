#!/usr/bin/env bash
# Runs each agent adapter against a fake npx and checks the result.json it writes.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin" "$tmp/repo"
# The fake answers --model m2 with FAKE_OUT2/FAKE_EXIT2 when set, and with FAKE_TOUCH
# set it changes a file first, like an agent that edited code and then failed.
cat > "$tmp/bin/npx" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$FAKE_ARGS"
if [[ " $* " == *" --model m2 "* ]] && [ -n "${FAKE_OUT2:-}" ]; then
  printf '%s' "$FAKE_OUT2"
  exit "$FAKE_EXIT2"
fi
[ -n "${FAKE_TOUCH:-}" ] && echo changed > touched.txt
printf '%s' "$FAKE_OUT"
exit "$FAKE_EXIT"
FAKE
chmod +x "$tmp/bin/npx"
echo "do the thing" > "$tmp/prompt.md"
git -C "$tmp/repo" init -q
fail=0

check() {
  local name=$1 agent=$2 out=$3 code=$4 want=$5
  (cd "$tmp/repo" && FAKE_OUT=$out FAKE_EXIT=$code FAKE_ARGS="$tmp/args" PATH="$tmp/bin:$PATH" MODEL=${M:-m1} \
    "$here/$agent.sh" "$tmp/prompt.md" "$tmp/result.json" >/dev/null 2>&1)
  got=$(jq -c . "$tmp/result.json" 2>/dev/null || echo "no result.json")
  if [ "$got" != "$want" ]; then
    echo "FAIL $name: got $got, want $want"
    fail=1
  else
    echo "ok   $name"
  fi
  if ! grep -q -- '--model m1' "$tmp/args" 2>/dev/null; then
    echo "FAIL $name: MODEL not passed as --model"
    fail=1
  fi
}

reset() {
  : > "$tmp/args"
  : > "$tmp/result.json"
  rm -f "$tmp/repo/touched.txt"
}

gemini_ok='{"type":"init","model":"m1"}
{"type":"message","role":"user","content":"do the thing"}
{"type":"tool_use","tool_name":"read_file","parameters":{"path":"README.md"}}
{"type":"message","role":"assistant","content":"do","delta":true}
{"type":"message","role":"assistant","content":"ne","delta":true}
{"type":"result","status":"success","stats":{}}'
gemini_err='{"type":"init"}
{"type":"result","status":"error","error":{"message":"503 high demand"}}'

check "claude success" claude '{"type":"system","subtype":"init","model":"m1"}
{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Read","input":{"file_path":"README.md"}}]}}
{"type":"result","subtype":"success","is_error":false,"result":"done","num_turns":4,"total_cost_usd":0.08}' 0 \
  '{"ok":true,"summary":"done","turns":4,"cost_usd":0.08}'; reset
check "claude error result" claude '{"type":"system","subtype":"init","model":"m1"}
{"type":"result","subtype":"error_max_budget_usd","is_error":true,"result":"budget","num_turns":9,"total_cost_usd":2}' 1 \
  '{"ok":false,"summary":"budget","turns":9,"cost_usd":2}'; reset
check "claude crash" claude 'not json' 1 \
  '{"ok":false,"summary":"agent exited 1 without a JSON result","turns":null,"cost_usd":null}'; reset
check "gemini success" gemini "$gemini_ok" 0 \
  '{"ok":true,"summary":"done","turns":null,"cost_usd":null}'; reset
check "gemini error result" gemini "$gemini_err" 1 \
  '{"ok":false,"summary":"","turns":null,"cost_usd":null}'; reset
check "gemini error" gemini '' 144 \
  '{"ok":false,"summary":"agent exited 144 without a JSON result","turns":null,"cost_usd":null}'; reset

FAKE_OUT2=$gemini_ok FAKE_EXIT2=0 M=m1,m2 check "gemini falls back to m2" gemini "$gemini_err" 1 \
  '{"ok":true,"summary":"done","turns":null,"cost_usd":null}'
grep -q -- '--model m2' "$tmp/args" || { echo "FAIL gemini falls back to m2: m2 never ran"; fail=1; }
reset

FAKE_TOUCH=1 FAKE_OUT2=$gemini_ok FAKE_EXIT2=0 M=m1,m2 check "gemini no fallback after edits" gemini "$gemini_err" 1 \
  '{"ok":false,"summary":"","turns":null,"cost_usd":null}'
if grep -q -- '--model m2' "$tmp/args"; then echo "FAIL gemini no fallback after edits: m2 ran"; fail=1; fi
reset

exit $fail

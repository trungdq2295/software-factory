#!/usr/bin/env bash
# Runs each agent adapter against a fake npx and checks the result.json it writes.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
cat > "$tmp/bin/npx" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$*" > "$FAKE_ARGS"
printf '%s' "$FAKE_OUT"
exit "$FAKE_EXIT"
FAKE
chmod +x "$tmp/bin/npx"
echo "do the thing" > "$tmp/prompt.md"
fail=0

check() {
  local name=$1 agent=$2 out=$3 code=$4 want=$5
  FAKE_OUT=$out FAKE_EXIT=$code FAKE_ARGS="$tmp/args" PATH="$tmp/bin:$PATH" MODEL=m1 \
    "$here/$agent.sh" "$tmp/prompt.md" "$tmp/result.json" >/dev/null 2>&1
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
  : > "$tmp/args"
  : > "$tmp/result.json"
}

check "claude success" claude '{"is_error":false,"result":"done","num_turns":4,"total_cost_usd":0.08}' 0 \
  '{"ok":true,"summary":"done","turns":4,"cost_usd":0.08}'
check "claude error result" claude '{"is_error":true,"result":"budget","num_turns":9,"total_cost_usd":2}' 1 \
  '{"ok":false,"summary":"budget","turns":9,"cost_usd":2}'
check "claude crash" claude 'not json' 1 \
  '{"ok":false,"summary":"agent exited 1 without a JSON result","turns":null,"cost_usd":null}'
check "gemini success" gemini '{"response":"done","stats":{}}' 0 \
  '{"ok":true,"summary":"done","turns":null,"cost_usd":null}'
check "gemini error" gemini '' 144 \
  '{"ok":false,"summary":"agent exited 144 without a JSON result","turns":null,"cost_usd":null}'

exit $fail

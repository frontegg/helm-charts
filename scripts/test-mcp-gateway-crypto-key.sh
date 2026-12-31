#!/usr/bin/env bash
# Render tests for env.cryptoKey in charts/mcp-gateway. Needs helm.
set -uo pipefail

chart="$(cd "$(dirname "$0")/.." && pwd)/charts/mcp-gateway"
key="0123456789abcdef0123456789abcdef"
multibyte_key="éééééééééééééééé"
failures=0

report() { # report <ok|not ok> <name>
  echo "$1 - $2"
  [ "$1" = "ok" ] || failures=$((failures + 1))
}

# rejects <name> <expected message> <helm args...>
rejects() {
  local name="$1" message="$2" output
  shift 2
  if output="$(helm template test "$chart" "$@" 2>&1)" || ! grep -qF -- "$message" <<<"$output"; then
    report "not ok" "$name"
  else
    report "ok" "$name"
  fi
}

# renders <name> <expected CRYPTO_KEY value, empty for none> <helm args...>
# Both containers must get the value exactly once.
renders() {
  local name="$1" value="$2" expected="" output actual
  shift 2
  [ -z "$value" ] || expected="$(printf 'value: "%s"\nvalue: "%s"' "$value" "$value")"
  if ! output="$(helm template test "$chart" "$@" 2>&1)"; then
    report "not ok" "$name"
    return
  fi
  actual="$(grep -A1 'name: CRYPTO_KEY' <<<"$output" | grep 'value:' | sed 's/^ *//')"
  if [ "$actual" = "$expected" ]; then report "ok" "$name"; else report "not ok" "$name"; fi
}

secret=(--set existingSecret=my-mcp-secrets)

rejects "no key" "env.cryptoKey is required"
rejects "31 bytes" "must be exactly 32 bytes, but it has 31" --set-string "env.cryptoKey=${key:1}"
rejects "64 bytes" "must be exactly 32 bytes, but it has 64" --set-string "env.cryptoKey=$key$key"
rejects "wrong length with a Secret" "must be exactly 32 bytes" "${secret[@]}" --set-string env.cryptoKey=short
rejects "false with a Secret" "env.cryptoKey must be a string" "${secret[@]}" --set env.cryptoKey=false
rejects "0 with a Secret" "env.cryptoKey must be a string" "${secret[@]}" --set env.cryptoKey=0
rejects "a second name next to a valid key" "env.crypto_key sets CRYPTO_KEY too" \
  --set-string "env.cryptoKey=$key" --set-string env.crypto_key=bad
rejects "another name with a Secret" "env.CRYPTO_KEY sets CRYPTO_KEY too" "${secret[@]}" --set-string "env.CRYPTO_KEY=$key"

renders "a valid key" "$key" --set-string "env.cryptoKey=$key"
renders "a valid multibyte key" "$multibyte_key" --set-string "env.cryptoKey=$multibyte_key"
renders "a valid key next to a Secret" "$key" "${secret[@]}" --set-string "env.cryptoKey=$key"
renders "a valid key next to an empty second name" "$key" --set-string "env.cryptoKey=$key" --set-string env.CRYPTO_KEY=
renders "a Secret without an inline key" "" "${secret[@]}"
renders "a Secret with an empty inline key" "" "${secret[@]}" --set-string env.cryptoKey=

[ "$failures" -eq 0 ] || { echo "$failures failed"; exit 1; }

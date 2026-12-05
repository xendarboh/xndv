#!/bin/bash
#
# Verify the image's Claude plugin seed. CLAUDE_CONFIG_DIR lives under the
# ~/.local/share volume, so plugins are seeded at build time into a read-only
# dir (CLAUDE_CODE_PLUGIN_SEED_DIR) instead, and enabled by the managed settings'
# enabledPlugins. This checks that every plugin enabled there is in the seed.
# Asserts and exits non-zero on failure. Starts no claude session.
# Usage: ./test/claude-plugins.sh

managed="${CLAUDE_MANAGED_SETTINGS:-/etc/claude-code/managed-settings.json}"
seed="${CLAUDE_CODE_PLUGIN_SEED_DIR:-}"

pass=0
fail=0
check() {
  local label="$1" expected="$2" actual="$3"
  if [[ "$actual" == "$expected" ]]; then
    echo "ok   $label"
    pass=$((pass + 1))
  else
    echo "FAIL $label"
    echo "       expected: $expected"
    echo "       actual:   $actual"
    fail=$((fail + 1))
  fi
}

check "managed settings parse" "yes" "$(jq -e . "$managed" >/dev/null 2>&1 && echo yes || echo no)"
check "CLAUDE_CODE_PLUGIN_SEED_DIR is a dir" "yes" "$([[ -n "$seed" && -d "$seed" ]] && echo yes || echo no)"
check "seed is root-owned (read-only for the user)" "root" "$(stat -c %U "$seed" 2>/dev/null)"
check "seed records its marketplaces" "yes" "$([[ -s "$seed/known_marketplaces.json" ]] && echo yes || echo no)"

ids=$(jq -r '.enabledPlugins // {} | to_entries[] | select(.value) | .key' "$managed" 2>/dev/null)
check "managed settings enable at least one plugin" "yes" "$([[ -n "$ids" ]] && echo yes || echo no)"

for id in $ids; do
  name="${id%@*}"
  marketplace="${id#*@}"
  dir="$seed/cache/$marketplace/$name"
  check "$id is seeded" "yes" "$(compgen -G "$dir/*/" >/dev/null && echo yes || echo no)"
done

# Not a failure: a marketplace the user registered themselves takes precedence over
# the seed's copy, so plugins they also installed load from their own cache.
user_markets="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/known_marketplaces.json"
if [[ -f "$user_markets" && -n "$seed" ]]; then
  jq -r --arg seed "$seed" \
    'to_entries[] | select(.value.installLocation | startswith($seed) | not) | .key' "$user_markets" \
    | while read -r name; do
      echo "note marketplace '$name' is registered in CLAUDE_CONFIG_DIR, not from the seed"
    done
fi

echo "$pass passed, $fail failed"
[[ "$fail" -eq 0 ]]

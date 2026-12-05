#!/bin/bash
#
# Verify every Claude *-lsp plugin enabled in the managed settings maps to a Mason
# package in x-nvim-deps, and that the package is in the list x-nvim-deps resolves
# (and the Mason registry knows). Reports (does not fail on) whether each is installed.
# Asserts and exits non-zero on failure. Installs nothing; needs LazyVim plugins present.
# Usage: ./test/nvim-deps.sh

root_dir=$(readlink -f "$(dirname "$0")/..")
export CLAUDE_MANAGED_SETTINGS="${CLAUDE_MANAGED_SETTINGS:-${root_dir}/conf.system/etc/claude-code/managed-settings.json}"
deps="${root_dir}/bin/x-nvim-deps"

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

lsps=$("$deps" --claude-lsps)
check "managed settings enable at least one *-lsp plugin" "yes" "$([[ -n "$lsps" ]] && echo yes || echo no)"

resolved=$("$deps" --list)
check "x-nvim-deps --list resolves packages" "yes" "$([[ -n "$resolved" ]] && echo yes || echo no)"
check "no unknown mason packages" "" "$(awk -F'\t' '$2 == "unknown" { printf "%s ", $1 }' <<<"$resolved")"

while read -r plugin pkg; do
  check "$plugin maps to a mason package" "yes" "$([[ "$pkg" != "-" ]] && echo yes || echo no)"
  [[ "$pkg" == "-" ]] && continue
  state=$(awk -F'\t' -v p="$pkg" '$1 == p { print $2 }' <<<"$resolved")
  check "$plugin: $pkg is in the resolved mason list" "yes" "$([[ -n "$state" ]] && echo yes || echo no)"
  [[ "$state" == "missing" ]] && echo "note $pkg is not installed yet (run x-nvim-deps)"
done <<<"$lsps"

echo "$pass passed, $fail failed"
[[ "$fail" -eq 0 ]]

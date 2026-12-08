#!/bin/bash
#
# Verify bin/x-mcp-office. It installs Nelson per user only when missing or older
# than the image's .oxt, merges the `nelson` server into .mcp.json without touching
# other servers, links the office skill once per resolved skills dir, and is a
# no-op on re-run. Runs against a fake unopkg, a throwaway .oxt and projects under
# a temporary directory. Asserts and exits non-zero on failure. Starts no xndv
# container and installs nothing.
# Usage: ./test/mcp-office.sh

root=$(readlink -f "$(dirname "$0")/..")

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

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

# fake image: the .oxt, the script pointed at it, and a unopkg that records state
mkdir -p "$tmp/bin" "$tmp/opt"
touch "$tmp/opt/nelson-0.15.2.oxt"
ln -s nelson-0.15.2.oxt "$tmp/opt/nelson.oxt"
sed "s|^OXT=.*|OXT=$tmp/opt/nelson.oxt|" "$root/bin/x-mcp-office" >"$tmp/bin/x-mcp-office"
chmod +x "$tmp/bin/x-mcp-office"
cat >"$tmp/bin/unopkg" <<EOF
#!/bin/bash
case "\$1" in
list) [[ -f "$tmp/installed" ]] || exit 1
  printf 'All deployed user extensions:\n\nIdentifier: org.quazardous.nelson\n  URL: x\n  Version: %s\n' "\$(cat "$tmp/installed")" ;;
add) echo 0.15.2 >"$tmp/installed"; echo add >>"$tmp/adds" ;;
esac
EOF
chmod +x "$tmp/bin/unopkg"
export PATH="$tmp/bin:$PATH" XNDV_DIR="$root"
skill="$root/.agents/skills/xndv-office"
adds() { [[ -f "$tmp/adds" ]] && wc -l <"$tmp/adds" | tr -d ' ' || echo 0; }

# fresh project with an existing server
p="$tmp/p1"
mkdir -p "$p" && echo '{"mcpServers":{"vault":{"type":"http","url":"u"}}}' >"$p/.mcp.json"
(cd "$p" && x-mcp-office >/dev/null 2>&1)
check "fresh: exit 0" "0" "$?"
check "fresh: installs nelson" "1" "$(adds)"
check "fresh: keeps other servers" "u" "$(jq -r .mcpServers.vault.url "$p/.mcp.json")"
check "fresh: adds nelson" "http://127.0.0.1:8766/mcp" "$(jq -r .mcpServers.nelson.url "$p/.mcp.json")"
check "fresh: links .agents" "$skill" "$(readlink "$p/.agents/skills/xndv-office")"
check "fresh: .claude/skills links .agents/skills" "../.agents/skills" "$(readlink "$p/.claude/skills")"
check "fresh: skill reachable via .claude" "$skill" "$(readlink "$p/.claude/skills/xndv-office")"

# re-run changes nothing
before=$(cat "$p/.mcp.json")
(cd "$p" && x-mcp-office >/dev/null 2>&1)
check "re-run: no reinstall" "1" "$(adds)"
check "re-run: .mcp.json unchanged" "$before" "$(cat "$p/.mcp.json")"

# older install upgrades; newer install is left alone
echo 0.14.0 >"$tmp/installed"
(cd "$p" && x-mcp-office >/dev/null 2>&1)
check "older: upgrades" "2" "$(adds)"
echo 0.16.0 >"$tmp/installed"
(cd "$p" && x-mcp-office >/dev/null 2>&1)
check "newer: left alone" "2" "$(adds)"

# .claude/skills already resolving to .agents/skills: linked once, no .mcp.json yet
p="$tmp/p2"
mkdir -p "$p/.agents/skills" "$p/.claude"
ln -s ../.agents/skills "$p/.claude/skills"
(cd "$p" && x-mcp-office >/dev/null 2>&1)
check "shared dir: linked" "$skill" "$(readlink "$p/.agents/skills/xndv-office")"
check "shared dir: .claude still a link" "../.agents/skills" "$(readlink "$p/.claude/skills")"
check "no .mcp.json: created" "http" "$(jq -r .mcpServers.nelson.type "$p/.mcp.json")"

# an existing real .claude/skills dir is kept and gets its own link
p="$tmp/p4"
mkdir -p "$p/.claude/skills"
(cd "$p" && x-mcp-office >/dev/null 2>&1)
check "real .claude dir: kept" "" "$(readlink "$p/.claude/skills")"
check "real .claude dir: linked" "$skill" "$(readlink "$p/.claude/skills/xndv-office")"

# a real office dir is never clobbered
p="$tmp/p3"
mkdir -p "$p/.agents/skills/xndv-office"
out=$(cd "$p" && x-mcp-office 2>&1)
check "real dir: left alone" "" "$(readlink "$p/.agents/skills/xndv-office")"
check "real dir: warns" "1" "$(grep -c 'not a link' <<<"$out")"

# unknown argument
(cd "$p" && x-mcp-office --bogus >/dev/null 2>&1)
check "bad arg: exit 1" "1" "$?"

echo "${pass} passed, ${fail} failed"
[[ $fail -eq 0 ]]

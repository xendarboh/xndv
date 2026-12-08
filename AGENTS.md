# AGENTS.md

Instructions for AI coding agents working in this repository.

## Project Overview

xndv is a dockerized terminal-based vim-centric development environment. It's "overpowered dotfiles" packaged as Docker images using x11docker for security-focused containerization.

## Build Commands (Human Operator Only)

**AI agents must NOT run `make`** — builds are slow and typically unavailable in agent environments.

## Testing

Most scripts in `test/` are manual verification — they print, a human judges.
The checks below assert and exit non-zero on failure, so they can be run unattended:

```sh
./test/entry-shell.sh      # Bash-to-Fish entry transition (asserts; throwaway containers)
./test/mounts.sh           # mounts.conf resolution (asserts; throwaway paths only)
./test/hostname.sh         # container hostname contract (asserts; starts no xndv container)
./test/enter-agent.sh      # Host-side Herdr agent identity (asserts; starts no xndv container)
./test/fish-completions.sh # Cached fish completions (asserts; throwaway cache, fake tool)
./test/skill-usage.sh      # x-skill-usage lookup and parsing (asserts; throwaway skills)
./test/mcp-office.sh       # x-mcp-office install/merge/link idempotence (asserts; fake unopkg)
./test/claude-plugins.sh   # Claude plugin seed matches managed enabledPlugins (asserts; starts no session)
./test/nvim-deps.sh        # Claude *-lsp plugins map to resolved Mason packages (asserts; installs nothing)
./test/truecolor.sh        # Terminal truecolor support
./test/glyphs.sh           # Font glyph rendering
./test/italics.sh          # Italic text rendering
./test/ai-gateway.sh       # Verify AI Gateway connectivity
```

## Code Style

### General Rules

- **Indentation**: 2 spaces (Bash, Lua, Dockerfile), 4 spaces (Fish)
- **Line endings**: Unix (LF)
- **Trailing whitespace**: Remove
- **Vim modelines**: Use at file end when helpful (e.g., `# vim: ft=sh`)

### Shell Scripts (Bash)

```bash
#!/usr/bin/env bash               # Use /usr/bin/env bash
name="${1:-default}"              # Quote variables, provide defaults
[ -f "$file" ] && source "$file"  # Guard file sources

local_var="value"                 # snake_case for local variables
ENVIRONMENT_VAR="value"           # SCREAMING_SNAKE_CASE for exports

my_function() {                   # snake_case function names
  local result=""                 # Use 'local' for function variables
  echo "$result"
}

# Chain commands with backslash continuation
command1 \
  && command2 \
  && command3
```

### Fish Shell

```fish
# 4-space indent
function my_function
    set local_var "value"
    echo $local_var
end

abbr s 'git status'   # Use abbr for interactive shortcuts

# vim:sw=4:ts=4:et:
```

### Lua (Neovim/LazyVim)

Follows StyLua: 2-space indent, 120 column width (`conf/.config/nvim-lazyvim/stylua.toml`)

```lua
return {
  {
    "plugin/name",
    opts = {
      setting = "value",
    },
  },
}
```

Plugin structure: `lua/config/` for core settings, `lua/plugins/` for one file per plugin.

### Dockerfile

```dockerfile
ARG VERSION_TOOL                # ARGs usually directly proceed their usage

# Chain RUN + cleanup in same layer, notice the indentation for readability
RUN apt update \
  && apt install --no-install-recommends -y -q \
    package1 \
    package2 \
  && rm -rf /var/lib/apt/lists/*

# Conditional install pattern
ARG INSTALL_FEATURE=0
RUN \
  if [ "${INSTALL_FEATURE}" = "1" ]; then \
    # installation commands \
  ; fi
```

### Makefile

```makefile
SHELL := /bin/bash

.PHONY: target
target: ## Description for help output
  command
```

## Naming Conventions

| Context               | Convention           | Example                        |
| --------------------- | -------------------- | ------------------------------ |
| Environment variables | SCREAMING_SNAKE_CASE | `XNDV_DIR`, `IMAGE_BASE`       |
| Local shell variables | snake_case           | `name`, `arg_set`              |
| Shell functions       | snake_case           | `dirmap()`, `my_function()`    |
| Makefile targets      | kebab-case           | `build-tty`, `rebuild`         |
| Docker ARGs           | SCREAMING_SNAKE_CASE | `INSTALL_LLVM`, `VERSION_NODE` |
| Lua variables         | snake_case           | `local_var`                    |

## Key Directories

```
conf/                      # Built-in dotfiles (stowed during build)
  .bash_xndv               # Main bash config
  .bash_aliases            # Shell aliases
  .config/nvim-lazyvim/    # Neovim LazyVim distribution
  .config/fish/            # Fish shell config
  .config/tinted-theming/  # Tinty colorscheme config
  .tmux.conf               # Tmux configuration

conf.local/                # User dotfiles (gitignored, stowed during runtime)
  xndv/bash.sh             # Custom env vars (GH_TOKEN, etc.)

setup.d/                   # Optional runtime setup scripts
test/                      # Manual verification scripts
```

## Important Notes

1. **GNU Stow**: Configs use stow for symlinks. Files in `conf/` become `~/.file`.
2. **Shell behavior**: Bash auto-drops into Fish (see `.bash_xndv` lines 101-104).
3. **x11docker**: The `./xndv` launcher uses `--user=RETAIN` to preserve host UID.
4. **No package.json**: Build system is Make + Docker Compose.
5. **No `make` for agents**: AI agents must not run build commands.

## Common Tasks

### Add a new tool to the Docker image

Adding or removing a tool: invoke `/xndv-tool` (`.agents/skills/xndv-tool/`).

### Enable a Claude Code plugin

1. Add it to `enabledPlugins` in `conf.system/etc/claude-code/managed-settings.json`
2. For a `*-lsp` plugin, also add plugin → Mason package to `claude_lsp_package` in `bin/x-nvim-deps`
   (the single map; `x-nvim-deps` installs it and `--check` drives the missing-LSP shell hint)
3. Run `./test/claude-plugins.sh` and `./test/nvim-deps.sh`

### Update tool versions

Refreshing the `VERSION_*` pins: `/xndv-tool` § Pinned versions (`.agents/skills/xndv-tool/`).

### Modify shell config

1. Edit files in `conf/` (`.bash_xndv`, `.bash_aliases`, `config.fish`)
2. Changes take effect on next container start (stowed at runtime)

### Add a skill

Skills live in `.agents/skills/<name>/SKILL.md` (`.claude/skills` links there). Name a skill
that ships to other projects `xndv-<topic>`, so it never collides with a project's own.

Every skill carries `metadata.usage`: its `--help`, printed by `x-skill-usage <name>`. Keep it
to about six lines:

- **Takes commands** — lead with one invocation line per command (`/<name> <cmd> <args>  <what>`).
- **Takes none** — lead with `<name> — <what it covers>`, then indented `<topic>  <how>` lines
  naming its entry points.

```yaml
metadata:
  usage: |
    /xndv-tool add <tool name | tool URL> [--opt-in]
    /xndv-tool rm <tool name>
```

### Add a new script

Scripts live in different directories depending on their purpose. Match the conventions of the target directory exactly.

#### Directory Conventions

| Directory   | Purpose                                             | Extension | Naming            | Added to PATH via         |
| ----------- | --------------------------------------------------- | --------- | ----------------- | ------------------------- |
| `bin/`      | Container-internal utilities                        | none      | `x-kebab-case`    | `${XNDV_DIR}/bin`         |
| `bin.host/` | Host-side utilities (run on host, not in container) | none      | `x-kebab-case`    | manual                    |
| `bin.sys/`  | Sysbox-mode wrappers (override system binaries)     | none      | exact binary name | placed before system PATH |
| `setup.d/`  | Optional on-demand setup scripts                    | `.sh`     | `kebab-case.sh`   | run manually              |
| `test/`     | Manual terminal/environment verification            | `.sh`     | `kebab-case.sh`   | run with `./test/`        |

#### Shebang

- `bin/`, `bin.host/`, root launcher: `#!/usr/bin/env bash` (portability for host execution)
- `bin.sys/`, `setup.d/`, `test/`: `#!/bin/bash` (container context, known path)

#### Error Handling

- **`bin/` scripts**: Always include `set -euo pipefail` near the top — these are production utilities
- **`setup.d/` scripts**: No strict requirement; use `set -e` or `#!/bin/bash -ex` when appropriate
- **`test/` scripts**: Typically none — they're diagnostic and partial failure is acceptable
- **`bin.sys/` wrappers**: No `set -euo pipefail` — they must propagate exit codes from wrapped binaries

#### Argument Handling

Use a `while [[ $# -gt 0 ]]; do case "$1" in` loop for named flags (not `getopts`):

```bash
while [[ $# -gt 0 ]]; do
  case "$1" in
  --flag)
    FLAG="${2:-}"
    shift 2
    ;;
  -h | --help)
    usage
    exit 0
    ;;
  *)
    POSITIONAL+="${POSITIONAL:+ }$1"
    shift
    ;;
  esac
done
```

For simple positional-only scripts, validate inline:

```bash
test -z "$1" && echo "USAGE: $0 <arg>" && exit 1
```

#### Usage / Help

Longer scripts define a `usage()` function using a heredoc:

```bash
usage() {
  cat <<EOF
Usage: $(basename "$0") [--flag VALUE] [arg]
  --flag VALUE    Description of flag
EOF
}
```

Emit usage to `stderr` on bad input (`usage >&2`); emit normally for `-h`/`--help`.

#### Output Style

- Diagnostic messages and errors: `echo "[xndv] message" >&2` or `echo "[xndv] ERROR: message" >&2`
- Interactive output (TTY check): `[[ -t 0 && -t 1 ]] && echo "..."` before prompting
- Colored output (sparingly): ANSI escapes via `echo -e "\033[1;32mText\033[0m"` for visibility

#### Executable Bit

All scripts must be executable:

```sh
chmod +x <script>
```

Verify with `ls -la` — all scripts in this repo have `-rwxr-xr-x` or `-rwxr--r--` permissions.

#### Naming Conventions

- `bin/` and `bin.host/`: prefix with `x-` + kebab-case (e.g., `x-git-commit`, `x-fix-gpg-hang`)
  - exception: `bin/xndv` is a symlink to `../bin.host/xndv`, exposing the launcher's container-aware
    `enter` on the container PATH (`bin.host/` is excluded from the image, so it resolves via the mounted repo)
- `bin.sys/`: exact name of the binary being wrapped (e.g., `docker`, `brave-browser`)
- `setup.d/` and `test/`: kebab-case with `.sh` (e.g., `whisperx.sh`, `test-fonts.sh`)
- Root scripts: no extension (e.g., `xndv`)

#### Sourcing `.env`

Scripts that need project config load `.env` relative to their own location:

```bash
root_dir=$(readlink -f "$(dirname "$0")/..")
env_file="$root_dir/.env"
[[ -f "$env_file" ]] || { echo "ERROR: .env not found" >&2; exit 1; }
set -a
# shellcheck disable=SC1090
source <(sed 's/=\(.*\)/="\1"/' "$env_file")
set +a
```

#### Temporary Files

Use `mktemp` with a `trap` for cleanup:

```bash
tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
```

#### README.md

Add `bin/` scripts to the **Built-in Scripts** section in `README.md`. Add `setup.d/` scripts to the **Runtime Scripts** section. Follow the existing bullet format:

```markdown
- [x-script-name](bin/x-script-name): One-line description of what it does
```

### Add a Neovim plugin

1. Create `conf/.config/nvim-lazyvim/lua/plugins/<plugin-name>.lua`
2. Follow existing plugin patterns (return table with plugin spec)
3. Update `README.md` if it's a notable addition

### Theming

Colorschemes are managed by [tinty](https://github.com/tinted-theming/tinty), providing unified theming across kitty, tmux, and Neovim.

**Key files:**

- `conf/.config/tinted-theming/tinty/config.toml` — tinty item configs (shell, tmux, kitty)
- `conf/.config/nvim-lazyvim/lua/plugins/colorscheme.lua` — Neovim theme sync with native plugin fallback
- `.env-example` `OPTIONS_THEME` — build-time default theme

**How it works:**

1. `tinty apply <scheme>` propagates colors to all configured apps via hooks
2. Neovim listens for `TintedColorsPost` event (via tinted-nvim plugin) and applies native plugins (gruvbox.nvim, tokyonight.nvim) when available
3. Neovim falls back to tinty-provided generic theme when no native plugin matches

**Preferred schemes** (have native Neovim plugins): `base24-gruvbox-dark-hard`, `base24-tokyo-night-dark`

#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ./bootstrap.sh --profile personal [--repo-dir DIR] [--apply]
       ./bootstrap.sh --profile corporate --repo-dir APPROVED_CORPORATE_DIR [--corporate-targets-reviewed] [--apply]

Without --apply, this script only previews. It never installs AI harnesses.
The selected repository must contain .portable-environment.yaml and skills/.
EOF
}

PROFILE=""
REPO_DIR=""
APPLY=0

CORPORATE_TARGETS_REVIEWED=0
while (($#)); do
  case "$1" in
    --profile) [[ $# -ge 2 ]] || { usage >&2; exit 64; }; PROFILE="$2"; shift 2 ;;
    --repo-dir) [[ $# -ge 2 ]] || { usage >&2; exit 64; }; REPO_DIR="$2"; shift 2 ;;
    --apply) APPLY=1; shift ;;
    --corporate-targets-reviewed) CORPORATE_TARGETS_REVIEWED=1; shift ;;
    --dry-run) APPLY=0; shift ;;
    --help|-h) usage; exit 0 ;;
    *) printf 'Unknown option: %s\n' "$1" >&2; usage >&2; exit 64 ;;
  esac
done

if [[ -z "$PROFILE" ]]; then
  if [[ -t 0 && -r /dev/tty ]]; then
    printf 'Choose profile (personal/corporate): ' > /dev/tty
    IFS= read -r PROFILE < /dev/tty
  else
    echo 'Profile is required in non-interactive mode; pass --profile personal or --profile corporate.' >&2
    exit 64
  fi
fi
case "$PROFILE" in personal|corporate) ;; *) echo 'Profile must be personal or corporate.' >&2; exit 64 ;; esac

SCRIPT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
if [[ -n "$REPO_DIR" ]]; then
  [[ -d "$REPO_DIR" ]] || { printf 'Repository directory not found: %s\n' "$REPO_DIR" >&2; exit 2; }
  ROOT="$(cd -- "$REPO_DIR" && pwd -P)"
else
  ROOT="$SCRIPT_ROOT"
fi
MANIFEST="$ROOT/.portable-environment.yaml"
[[ -f "$MANIFEST" && -d "$ROOT/skills" ]] || { echo 'The selected directory is not a Skillshare portable resource repository.' >&2; exit 2; }
grep -Eq "^repository_profile:[[:space:]]+$PROFILE([[:space:]#]|$)" "$MANIFEST" || {
  printf 'Repository profile does not match --profile %s; refusing cross-profile use.\n' "$PROFILE" >&2
  exit 3
}

if [[ "$PROFILE" == corporate ]]; then
  if ((APPLY)) && ((CORPORATE_TARGETS_REVIEWED == 0)); then
    echo 'Corporate apply requires an explicit review of dedicated harness account/config directories and target paths; pass --corporate-targets-reviewed only after that review.' >&2
    exit 3
  fi
  if ((APPLY)) && ! grep -Eq '^corporate_target_isolation:[[:space:]]+verified$' "$MANIFEST"; then
    echo 'Corporate apply requires corporate_target_isolation: verified in the approved corporate manifest.' >&2
    exit 3
  fi
elif ((CORPORATE_TARGETS_REVIEWED)); then
  echo '--corporate-targets-reviewed is valid only with --profile corporate.' >&2
  exit 64
fi

OS="$(uname -s 2>/dev/null || echo unknown)"
case "$OS" in
  Linux) PLATFORM=linux ;;
  Darwin) PLATFORM=macOS ;;
  MINGW*|MSYS*|CYGWIN*) echo 'Use bootstrap.ps1 in Windows PowerShell, not Git Bash.' >&2; exit 2 ;;
  *) printf 'Unsupported shell platform: %s\n' "$OS" >&2; exit 2 ;;
esac

printf 'Platform: %s (%s)\n' "$PLATFORM" "$(uname -m 2>/dev/null || echo unknown)"
PACKAGE_MANAGERS=()
for pm in apt-get dnf pacman zypper apk brew nix uv pipx; do
  command -v "$pm" >/dev/null 2>&1 && PACKAGE_MANAGERS+=("$pm")
done
printf 'Package managers: '
if ((${#PACKAGE_MANAGERS[@]})); then printf '%s\n' "${PACKAGE_MANAGERS[*]}"; else echo 'none detected'; fi

HARNESS_COMMANDS=(omp opencode codex claude gemini pi cursor aiderdesk aider-desk amp copilot dsh kiro-cli grok minimax-code zcode agy cline goose hermes qwen droid windsurf warp)
HARNESS_FOUND=()
TARGETS=()
CODEX_FOUND=0
add_target() {
  local candidate="$1"
  [[ " ${TARGETS[*]} " == *" $candidate "* ]] || TARGETS+=("$candidate")
}
target_selected() {
  [[ " ${TARGETS[*]} " == *" $1 "* ]]
}
for mapping in omp:omp opencode:opencode codex:universal claude:claude gemini:gemini pi:pi cursor:cursor aiderdesk:aiderdesk aider-desk:aiderdesk amp:amp copilot:copilot dsh:deepseek-harness kiro-cli:kiro grok:grok minimax-code:minimax-code zcode:zcode agy:antigravity-cli cline:cline goose:goose hermes:hermes qwen:qwen droid:droid windsurf:windsurf warp:warp; do
  command_name="${mapping%%:*}"
  target_name="${mapping#*:}"
  if command -v "$command_name" >/dev/null 2>&1; then
    HARNESS_FOUND+=("$command_name")
    add_target "$target_name"
    if [[ "$command_name" == codex ]]; then CODEX_FOUND=1; fi
  fi
done
# Detect desktop installs from native config markers, not from a bare skills/ folder.
[[ -f "$HOME/.claude/settings.json" ]] && add_target claude
[[ -f "$HOME/.gemini/settings.json" ]] && add_target gemini
[[ -f "$HOME/.gemini/config/mcp_config.json" || -d "$HOME/.gemini/config/plugins" ]] && add_target antigravity
[[ -d "$HOME/.gemini/antigravity-cli/bin" ]] && add_target antigravity-cli
[[ -f "$HOME/.copilot/config.json" || -f "$HOME/.copilot/mcp-config.json" ]] && add_target copilot
[[ -f "$HOME/.cursor/argv.json" || -d "$HOME/.cursor/extensions" ]] && add_target cursor
[[ -d "$HOME/.kiro/agents" || -d "$HOME/.kiro/settings" || -d "$HOME/.kiro/steering" ]] && add_target kiro
[[ -d "$HOME/.minimax/agents" || -d "$HOME/.minimax/bin" ]] && add_target minimax-code
[[ -d "$HOME/.zcode/v2" || -d "$HOME/.zcode/bin" ]] && add_target zcode
[[ -f "$HOME/.grok/config.toml" ]] && add_target grok
CODEX_HOME="${CODEX_HOME:-$HOME/.codex}"
[[ -f "$CODEX_HOME/config.toml" ]] && CODEX_FOUND=1
if ((CODEX_FOUND)) || ((${#TARGETS[@]})); then add_target universal; fi
printf 'Harnesses found on PATH: '
if ((${#HARNESS_FOUND[@]})); then printf '%s\n' "${HARNESS_FOUND[*]}"; else echo 'none from the checked CLI names'; fi
printf 'Skillshare targets selected: '
if ((${#TARGETS[@]})); then printf '%s\n' "${TARGETS[*]}"; else echo 'none'; fi

# MCP receiving clients: detected per machine, so a new harness is picked up without
# touching the portable source. Clients that cannot hold an environment reference
# block the whole MCP sync, so they are never selected; a client whose MCP file is a
# symlink is skipped because Skillshare only manages regular files.
MCP_TARGETS=()
MCP_SKIPPED=()
mcp_client() {
  local id="$1" file="$2" dir="$3"
  [[ " ${MCP_TARGETS[*]} " == *" $id "* ]] && return 0
  if [[ -L "$file" ]]; then
    MCP_SKIPPED+=("$id (symlinked MCP file: $file)")
    return 0
  fi
  if [[ -f "$file" || -d "$dir" ]]; then
    MCP_TARGETS+=("$id")
  fi
}
target_selected omp && mcp_client omp "$HOME/.omp/agent/mcp.json" "$HOME/.omp/agent"
target_selected opencode && mcp_client opencode "${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/opencode.json" "$HOME/.config/opencode"
((CODEX_FOUND)) && mcp_client codex "${CODEX_HOME:-$HOME/.codex}/config.toml" "${CODEX_HOME:-$HOME/.codex}"
target_selected claude && mcp_client claude "${CLAUDE_CONFIG_DIR:-$HOME/.claude}.json" "$HOME/.claude"
target_selected gemini && mcp_client gemini "$HOME/.gemini/settings.json" "$HOME/.gemini"
target_selected cursor && mcp_client cursor "$HOME/.cursor/mcp.json" "$HOME/.cursor"
target_selected copilot && mcp_client copilot "$HOME/.copilot/mcp-config.json" "$HOME/.copilot"
target_selected kiro && mcp_client kiro "$HOME/.kiro/settings/mcp.json" "$HOME/.kiro"
target_selected grok && mcp_client grok "${GROK_HOME:-$HOME/.grok}/config.toml" "$HOME/.grok"
target_selected amp && mcp_client amp "$HOME/.config/amp/settings.json" "$HOME/.config/amp"
target_selected cline && mcp_client cline "$HOME/.cline/data/settings/cline_mcp_settings.json" "$HOME/.cline"
target_selected hermes && mcp_client hermes "$HOME/.hermes/config.yaml" "$HOME/.hermes"
target_selected windsurf && mcp_client windsurf "$HOME/.codeium/windsurf/mcp_config.json" "$HOME/.codeium/windsurf"
{ command -v code >/dev/null 2>&1 || [[ -f "$HOME/.config/Code/User/mcp.json" ]]; } && mcp_client vscode "$HOME/.config/Code/User/mcp.json" "$HOME/.config/Code"
printf 'MCP receiving clients: '
if ((${#MCP_TARGETS[@]})); then printf '%s\n' "${MCP_TARGETS[*]}"; else echo 'none detected'; fi
for skipped in "${MCP_SKIPPED[@]:-}"; do
  [[ -n "$skipped" ]] && printf 'MCP client skipped: %s\n' "$skipped"
done

command -v git >/dev/null 2>&1 || { echo 'Missing dependency: git. Install it using an approved package manager, then rerun.' >&2; exit 4; }
CONFIG_FILE="$ROOT/config.yaml"
if [[ -n "${SKILLSHARE_CONFIG:-}" && "$SKILLSHARE_CONFIG" != "$CONFIG_FILE" ]]; then
  if [[ "$PROFILE" != corporate ]]; then
    printf 'SKILLSHARE_CONFIG already selects another config; refusing to override it: %s\n' "$SKILLSHARE_CONFIG" >&2
    exit 3
  fi
  echo 'Corporate profile uses its separate repository config; the existing Skillshare config is left untouched.'
fi
if [[ -n "${XDG_CONFIG_HOME:-}" ]]; then
  DEFAULT_CONFIG="$XDG_CONFIG_HOME/skillshare/config.yaml"
else
  DEFAULT_CONFIG="$HOME/.config/skillshare/config.yaml"
fi
if [[ -f "$DEFAULT_CONFIG" && "$DEFAULT_CONFIG" != "$CONFIG_FILE" ]]; then
  if [[ "$PROFILE" != corporate ]]; then
    printf 'Existing Skillshare config detected at %s. Inspect it first; bootstrap will not create a second manager for the same targets.\n' "$DEFAULT_CONFIG" >&2
    exit 3
  fi
  echo 'Existing default Skillshare config will remain untouched; corporate mode will not auto-discover its targets.'
fi
if [[ -f "$CONFIG_FILE" && ! -f "$ROOT/.bootstrap-profile" ]]; then
  echo 'Unmarked config.yaml already exists in this repository. It is preserved; inspect it and reconcile with Skillshare before bootstrapping.' >&2
  exit 3
fi
if [[ -f "$ROOT/.bootstrap-profile" ]]; then
  EXPECTED_MARKER="$PROFILE|$ROOT"
  [[ "$(cat "$ROOT/.bootstrap-profile")" == "$EXPECTED_MARKER" ]] || {
    echo 'Existing bootstrap marker belongs to another profile or repository path; refusing to reuse it.' >&2
    exit 3
  }
fi

DATA_BASE="${XDG_DATA_HOME:-$HOME/.local/share}/ai-environment/$PROFILE"
STATE_BASE="${XDG_STATE_HOME:-$HOME/.local/state}/ai-environment/$PROFILE"
CACHE_BASE="${XDG_CACHE_HOME:-$HOME/.cache}/ai-environment/$PROFILE"
export SKILLSHARE_CONFIG="$CONFIG_FILE"
export XDG_DATA_HOME="$DATA_BASE"
export XDG_STATE_HOME="$STATE_BASE"
export XDG_CACHE_HOME="$CACHE_BASE"

find_skillshare() {
  if command -v skillshare >/dev/null 2>&1; then command -v skillshare
  elif [[ -x "$HOME/.local/bin/skillshare" ]]; then printf '%s\n' "$HOME/.local/bin/skillshare"
  else return 1
  fi
}
if ! SKILLSHARE_BIN="$(find_skillshare)"; then
  if ((APPLY)); then
    command -v curl >/dev/null 2>&1 || { echo 'Missing dependency: curl, required by Skillshare official installer.' >&2; exit 4; }
    echo 'Installing Skillshare with the official macOS/Linux installer (current release; no AI harnesses will be installed).'
    curl -fsSL https://raw.githubusercontent.com/runkids/skillshare/main/install.sh | INSTALL_DIR="$HOME/.local/bin" sh
    export PATH="$HOME/.local/bin:$PATH"
    SKILLSHARE_BIN="$(find_skillshare)" || { echo 'Skillshare installer completed but binary is unavailable in PATH.' >&2; exit 5; }
  else
    echo 'Skillshare is not installed. Preview only; --apply will run the official installer:'
    echo '  curl -fsSL https://raw.githubusercontent.com/runkids/skillshare/main/install.sh | INSTALL_DIR="$HOME/.local/bin" sh'
    echo 'No files or harness settings were changed.'
    exit 0
  fi
fi

run_ss() {
  "$SKILLSHARE_BIN" "$@"
}
printf 'Skillshare: %s\n' "$(run_ss version 2>&1 | tail -n 1)"
printf 'Profile: %s\nRepository: %s\n' "$PROFILE" "$ROOT"

run_terminal_plugins() {
  local manifest="$ROOT/terminal-plugins.yaml"
  [[ -f "$manifest" ]] || return 0
  local script="$ROOT/scripts/terminal-plugins.sh"
  [[ -x "$script" ]] || { echo 'WARNING: terminal-plugins.yaml is present but scripts/terminal-plugins.sh is missing or not executable; terminal plugins were not installed.' >&2; return 0; }
  if [[ "$PROFILE" != personal ]]; then
    echo 'Terminal plugins: corporate profile leaves Tern/Herdr plugin installation to explicit review; nothing installed.'
    return 0
  fi
  if ((APPLY)); then
    "$script" --apply || echo 'Terminal plugin install reported a problem; inspect the output before retrying.' >&2
  else
    "$script"
  fi
}

run_terminal_plugins

configure_mcp_source() {
  local rel="mcp.yaml"
  if [[ ! -f "$ROOT/$rel" ]]; then
    echo 'No portable MCP source in this repository; MCP connections are left to each harness.'
    return 0
  fi
  if ((${#MCP_TARGETS[@]} == 0)); then
    echo 'No MCP receiving client detected; the portable MCP source stays in the repository only.'
    return 0
  fi
  if ((APPLY)); then
    if ! awk '/^sources:/{f=1;next} f&&/^[^[:space:]]/{exit} f&&/^[[:space:]]+mcp:/{found=1} END{exit(found?0:1)}' "$CONFIG_FILE"; then
      if grep -q '^sources:' "$CONFIG_FILE"; then
        awk -v rel="$rel" '/^sources:$/{print; print "  mcp: " rel; next} {print}' "$CONFIG_FILE" > "$CONFIG_FILE.tmp" && mv "$CONFIG_FILE.tmp" "$CONFIG_FILE"
      else
        printf 'sources:\n  mcp: %s\n' "$rel" > "$CONFIG_FILE.tmp" && cat "$CONFIG_FILE" >> "$CONFIG_FILE.tmp" && mv "$CONFIG_FILE.tmp" "$CONFIG_FILE"
      fi
    fi
    awk '/^mcp:$/{skip=1; next} skip && /^[^[:space:]]/{skip=0} !skip{print}' "$CONFIG_FILE" > "$CONFIG_FILE.tmp" && mv "$CONFIG_FILE.tmp" "$CONFIG_FILE"
    { printf '\nmcp:\n  targets:\n'; for target in "${MCP_TARGETS[@]}"; do printf '    - %s\n' "$target"; done; } >> "$CONFIG_FILE"
    printf 'Portable MCP source configured for: %s\n' "${MCP_TARGETS[*]}"
  else
    printf 'Would use the portable MCP source (%s) for: %s\n' "$rel" "${MCP_TARGETS[*]}"
  fi
}

if [[ ! -f "$CONFIG_FILE" ]]; then
  INIT_ARGS=(init --source "$ROOT/skills" --git-root root --mode merge --no-copy --no-skill --no-targets -g)
  if ((APPLY)); then
    echo 'Initializing an isolated profile config without importing or syncing existing target resources.'
    run_ss "${INIT_ARGS[@]}"
    mkdir -p "$STATE_BASE"
    printf '%s' "$PROFILE|$ROOT" > "$ROOT/.bootstrap-profile"
    run_ss extras source "$ROOT/extras"
    configure_mcp_source
  else
    echo 'Skillshare init preview (no targets, no import, no sync):'
    run_ss "${INIT_ARGS[@]}" --dry-run
    configure_mcp_source
    if [[ "$PROFILE" == personal ]]; then
      echo 'Next: discover targets, review the sync preview, then apply with --apply.'
    else
      echo 'Corporate profile is source-only until approved account-specific Skillshare targets are configured; default harness targets are not discovered.'
    fi
    exit 0
  fi
fi
configure_mcp_source

install_chrome_shim() {
  local pair src dest
  for pair in \
    "chrome-devtools-mcp.sh:skillshare-chrome-devtools-mcp" \
    "cdp-ws-endpoint.sh:skillshare-cdp-ws-endpoint" \
    "playwright-mcp.sh:skillshare-playwright-mcp" \
    "browser-relay-connect.sh:skillshare-browser-relay-connect" \
    "browser-relay-repair.sh:skillshare-browser-relay-repair" \
    "browser-relay-doctor.sh:skillshare-browser-relay-doctor"; do
    src="$ROOT/scripts/${pair%%:*}"
    [[ -f "$src" ]] || continue
    dest="$HOME/.local/bin/${pair##*:}"
    if ((APPLY)); then
      mkdir -p "$HOME/.local/bin"
      install -m 0755 "$src" "$dest"
      printf 'Installed the Chrome control shim: %s\n' "$dest"
    else
      printf 'Would install the Chrome control shim: %s\n' "$dest"
    fi
  done
  # Pre-install the browser MCP servers so the shims exec node directly; npx at
  # runtime breaks under OpenCode's command sandbox (ENOSYS on npm cache writes).
  # Best-effort: the shims fall back to npx when the prefix is absent.
  local prefix="$HOME/.local/share/browser-mcps"
  if ((APPLY)); then
    if [[ ! -f "$prefix/lib/node_modules/@playwright/mcp/cli.js" ]] && command -v npm >/dev/null 2>&1; then
      if npm i -g --prefix "$prefix" @playwright/mcp@0.0.87 chrome-devtools-mcp@1.8.0 >/dev/null 2>&1; then
        printf 'Installed the browser MCP prefix: %s\n' "$prefix"
      else
        printf 'WARNING: could not install the browser MCP prefix (shims fall back to npx): %s\n' "$prefix"
      fi
    fi
  else
    printf 'Would install the browser MCP prefix if missing: %s\n' "$prefix"
  fi
}

# The Flatpak Chrome relay repair (sandbox-visible omp launcher + host-PID
# endpoint republish) is safe to repeat, so a 30s user timer keeps it repaired
# after omp updates or native-host restarts.
install_browser_relay_watchdog() {
  local script="$ROOT/scripts/browser-relay-repair.sh"
  [[ -f "$script" ]] || return 0
  local has_omp=0 has_relay=0
  command -v omp >/dev/null 2>&1 && has_omp=1
  [[ -x "$HOME/.local/share/tern/omp/bin/omp" ]] && has_omp=1
  if [[ -d "$HOME/.omp/browser-relay" ]]; then
    has_relay=1
  elif command -v flatpak >/dev/null 2>&1 && flatpak info com.google.Chrome >/dev/null 2>&1; then
    has_relay=1
  fi
  if ((has_omp == 0 || has_relay == 0)); then
    printf 'Skipping browser relay repair timer (omp or Flatpak Chrome not installed).\n'
    return 0
  fi
  if ! command -v systemctl >/dev/null 2>&1 || ! systemctl --user show-environment >/dev/null 2>&1; then
    return 0
  fi
  if ((APPLY)); then
    if "$script" --install-timer >/dev/null; then
      printf 'Installed the browser relay repair timer (omp-browser-relay-repair.timer, every 30s).\n'
    else
      printf 'WARNING: could not install the browser relay repair timer.\n' >&2
    fi
  else
    printf 'Would install the browser relay repair timer (omp-browser-relay-repair.timer, every 30s).\n'
  fi
}

# The portable MCP source launches `npx` and `uvx` by name. omp resolves a bare MCP
# command name under ~/.local/bin, so a tool that lives only in /usr/bin would fail
# to start there. Link the real binary into ~/.local/bin when it is missing.
ensure_mcp_commands() {
  local name resolved target
  for name in npx uvx; do
    target="$HOME/.local/bin/$name"
    [[ -x "$target" ]] && continue
    resolved="$(command -v "$name" 2>/dev/null || true)"
    [[ -n "$resolved" && "$resolved" != "$target" ]] || continue
    if ((APPLY)); then
      mkdir -p "$HOME/.local/bin"
      ln -sfn "$resolved" "$target"
      printf 'Linked %s -> %s for MCP command resolution\n' "$target" "$resolved"
    else
      printf 'Would link %s -> %s for MCP command resolution\n' "$target" "$resolved"
    fi
  done
}

if [[ "$PROFILE" == personal ]]; then
  install_chrome_shim
  install_browser_relay_watchdog
  ensure_mcp_commands
  if ((${#TARGETS[@]})); then
    TARGET_SELECTION="$(IFS=,; printf '%s' "${TARGETS[*]}")"
    if ((APPLY)); then
      echo "Adding only selected installed harness targets: $TARGET_SELECTION"
      run_ss init --discover --select "$TARGET_SELECTION" -g
    else
      echo "Previewing selected harness targets only: $TARGET_SELECTION"
      run_ss init --discover --select "$TARGET_SELECTION" --dry-run -g
    fi
  else
    echo 'No supported installed harnesses detected; no targets will be added.'
  fi
  if ((${#MCP_TARGETS[@]})); then
    if ((APPLY)); then
      echo 'Writing the portable MCP connections into the detected clients.'
      run_ss sync mcp -g || echo 'MCP sync reported a problem; run skillshare sync mcp --dry-run to review it.'
    else
      echo 'Previewing the portable MCP connections:'
      run_ss sync mcp --dry-run -g || true
    fi
  fi
else
  echo 'Corporate profile: automatic target discovery is disabled. Only explicitly configured and reviewed harness-account targets can receive resources.'
fi

if [[ "$PROFILE" == personal ]] && target_selected omp; then
  EXTRA_NAME=omp-personal-agents
  EXTRA_LIST="$(run_ss extras list --no-tui -g 2>&1 || true)"
  if ! grep -Eq "^${EXTRA_NAME}[[:space:]]" <<<"$EXTRA_LIST"; then
    OMP_ROOT="${PI_CODING_AGENT_DIR:-$HOME/.omp/agent}"
    OMP_AGENTS="$OMP_ROOT/agents"
    if ((APPLY)); then
      run_ss extras init "$EXTRA_NAME" --source "$ROOT/extras/omp-agents" --target "$OMP_AGENTS" \
        --include minimax-reviewer.md --include luna-reviewer.md --include deepseek-reviewer.md --include deepseek-minimax-reviewer.md --include deepseek-opendesign-reviewer.md --include muse-reviewer.md --include astra-reviewer.md --include kimi-reviewer.md --include prompt-refiner.md --no-tui -g
    else
      printf 'Would register selected OMP agents through Skillshare extras at the OMP agent directory (M4 remains opt-in).\n'
    fi
  fi
  OMP_ROOT="${PI_CODING_AGENT_DIR:-$HOME/.omp/agent}"
  HARDEN_OMP="$ROOT/scripts/harden-omp-agent.sh"
  if [[ -d "$OMP_ROOT" && -x "$HARDEN_OMP" ]]; then
    if ((APPLY)); then
      "$HARDEN_OMP" --apply
    else
      "$HARDEN_OMP"
    fi
  fi
fi

register_instruction_extra() {
  local name="$1" target_file="$2"
  shift 2
  local targets=("$@")
  ((${#targets[@]})) || return 0
  local existing
  existing="$(run_ss extras list --no-tui -g 2>/dev/null || true)"
  if grep -Eq "^${name}[[:space:]]" <<<"$existing"; then
    for target in "${targets[@]}"; do
      local display="$target"
      [[ "$target" == "$HOME/"* ]] && display="~/${target#"$HOME"/}"
      if ! grep -Fq "$display" <<<"$existing"; then
        if ((APPLY)); then
          run_ss extras "$name" --add-target "$target" --as "$target_file" --mode append -g
        else
          printf 'Would add append-only steering target: %s/%s\n' "$display" "$target_file"
        fi
      fi
    done
  elif ((APPLY)); then
    local args=(extras init "$name" --source "$ROOT/extras/shared-steering" --file AGENTS.md --as "$target_file" --mode append --no-tui -g)
    for target in "${targets[@]}"; do args+=(--target "$target"); done
    run_ss "${args[@]}"
  else
    printf 'Would register append-only shared steering extra %s for %d target(s).\n' "$name" "${#targets[@]}"
  fi
}

if [[ "$PROFILE" == personal ]]; then
  AGENT_INSTRUCTION_DIRS=()
  target_selected omp && AGENT_INSTRUCTION_DIRS+=("${PI_CODING_AGENT_DIR:-$HOME/.omp/agent}")
  target_selected opencode && AGENT_INSTRUCTION_DIRS+=("${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}")
  target_selected grok && AGENT_INSTRUCTION_DIRS+=("${GROK_HOME:-$HOME/.grok}")
  target_selected kiro && AGENT_INSTRUCTION_DIRS+=("$HOME/.kiro/steering")
  if ((CODEX_FOUND)); then AGENT_INSTRUCTION_DIRS+=("${CODEX_HOME:-$HOME/.codex}"); fi
  if command -v cline >/dev/null 2>&1 || command -v warp >/dev/null 2>&1; then AGENT_INSTRUCTION_DIRS+=("$HOME/.agents"); fi
  register_instruction_extra shared-steering-agents AGENTS.md "${AGENT_INSTRUCTION_DIRS[@]}"

  GEMINI_INSTRUCTION_DIRS=()
  if target_selected gemini || target_selected antigravity || target_selected antigravity-cli; then GEMINI_INSTRUCTION_DIRS+=("$HOME/.gemini"); fi
  register_instruction_extra shared-steering-gemini GEMINI.md "${GEMINI_INSTRUCTION_DIRS[@]}"

  COPILOT_INSTRUCTION_DIRS=()
  target_selected copilot && COPILOT_INSTRUCTION_DIRS+=("$HOME/.copilot")
  register_instruction_extra shared-steering-copilot copilot-instructions.md "${COPILOT_INSTRUCTION_DIRS[@]}"

  CLAUDE_INSTRUCTION_DIRS=()
  target_selected claude && CLAUDE_INSTRUCTION_DIRS+=("${CLAUDE_CONFIG_DIR:-$HOME/.claude}")
  register_instruction_extra shared-steering-claude CLAUDE.md "${CLAUDE_INSTRUCTION_DIRS[@]}"
fi

if ((APPLY)); then
  echo 'Previewing managed Skillshare resources. Conflicts are not forced or overwritten:'
  if ! run_ss sync --all --dry-run --json -g; then
    echo 'Sync preview failed or reported conflicts; nothing was applied by this script after the preview.' >&2
    exit 6
  fi
  run_ss sync --all -g
  if ! run_ss sync plugins --dry-run --json -g; then
    echo 'Plugin preview reported a problem; plugin sync was skipped.' >&2
  else
    run_ss sync plugins -g || echo 'Plugin sync reported an error; inspect the output before retrying.' >&2
  fi
else
  echo 'Previewing managed Skillshare resources only:'
  run_ss sync --all --dry-run --json -g
  run_ss sync plugins --dry-run --json -g || true
  echo 'No target files were changed. Re-run with --apply after reviewing this plan.'
  exit 0
fi

for check in 'doctor --json -g' 'status --json -g' 'mcp check --json --no-dns -g' 'plugin list --json -g'; do
  echo "Health check: skillshare $check"
  # shellcheck disable=SC2086
  run_ss $check || echo "Health check returned a warning/error: $check" >&2
done

if [[ "$PROFILE" == corporate ]]; then
  echo 'Corporate bootstrap used only explicit reviewed targets; native auth, session history, and memory remain isolated in each harness.'
else
  echo 'Bootstrap complete. Authentication and native memory remain in each harness; no harness was installed.'
fi

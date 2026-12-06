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

HARNESS_COMMANDS=(omp opencode codex claude gemini pi cursor aider amp copilot dsh kiro-cli)
HARNESS_FOUND=()
for h in "${HARNESS_COMMANDS[@]}"; do
  command -v "$h" >/dev/null 2>&1 && HARNESS_FOUND+=("$h")
done
printf 'Harnesses found on PATH: '
if ((${#HARNESS_FOUND[@]})); then printf '%s\n' "${HARNESS_FOUND[*]}"; else echo 'none from the checked CLI names (Skillshare will also run its own discovery)'; fi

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

if [[ ! -f "$CONFIG_FILE" ]]; then
  INIT_ARGS=(init --source "$ROOT/skills" --git-root root --mode merge --no-copy --no-skill --no-targets -g)
  if ((APPLY)); then
    echo 'Initializing an isolated profile config without importing or syncing existing target resources.'
    run_ss "${INIT_ARGS[@]}"
    mkdir -p "$STATE_BASE"
    printf '%s' "$PROFILE|$ROOT" > "$ROOT/.bootstrap-profile"
    run_ss extras source "$ROOT/extras"
  else
    echo 'Skillshare init preview (no targets, no import, no sync):'
    run_ss "${INIT_ARGS[@]}" --dry-run
    if [[ "$PROFILE" == personal ]]; then
      echo 'Next: discover targets, review the sync preview, then apply with --apply.'
    else
      echo 'Corporate profile is source-only until approved account-specific Skillshare targets are configured; default harness targets are not discovered.'
    fi
    exit 0
  fi
fi

if [[ "$PROFILE" == personal ]]; then
  if ((APPLY)); then
    echo 'Discovering supported installed harnesses; this updates Skillshare target configuration only.'
    run_ss init --discover -g
  else
    echo 'Previewing Skillshare target discovery:'
    run_ss init --discover --dry-run -g
  fi
else
  echo 'Corporate profile: automatic target discovery is disabled. Only explicitly configured and reviewed harness-account targets can receive resources.'
fi

if [[ "$PROFILE" == personal ]] && command -v omp >/dev/null 2>&1; then
  EXTRA_NAME=omp-personal-agents
  EXTRA_LIST="$(run_ss extras list --no-tui -g 2>&1 || true)"
  if ! grep -Eq "^${EXTRA_NAME}[[:space:]]" <<<"$EXTRA_LIST"; then
    OMP_ROOT="${PI_CODING_AGENT_DIR:-$HOME/.omp/agent}"
    OMP_AGENTS="$OMP_ROOT/agents"
    if ((APPLY)); then
      run_ss extras init "$EXTRA_NAME" --source "$ROOT/extras/omp-agents" --target "$OMP_AGENTS" \
        --include minimax-reviewer.md --include luna-reviewer.md --include deepseek-reviewer.md --no-tui -g
    else
      printf 'Would register selected OMP agents through Skillshare extras at the OMP agent directory (M4 remains opt-in).\n'
    fi
  fi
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

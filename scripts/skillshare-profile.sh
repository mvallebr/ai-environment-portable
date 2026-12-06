#!/usr/bin/env bash
set -euo pipefail

usage() { echo 'Usage: skillshare-profile.sh --profile personal|corporate [--repo-dir DIR] -- <skillshare args...>' >&2; exit 64; }
PROFILE=""
REPO_DIR=""
while (($#)); do
  case "$1" in
    --profile) [[ $# -ge 2 ]] || usage; PROFILE="$2"; shift 2 ;;
    --repo-dir) [[ $# -ge 2 ]] || usage; REPO_DIR="$2"; shift 2 ;;
    --) shift; break ;;
    *) usage ;;
  esac
done
[[ "$PROFILE" == personal || "$PROFILE" == corporate ]] || usage
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
if [[ -n "$REPO_DIR" ]]; then ROOT="$(cd -- "$REPO_DIR" && pwd -P)"; fi
[[ -f "$ROOT/.portable-environment.yaml" ]] || { echo 'Portable profile repository not found.' >&2; exit 2; }
grep -Eq "^repository_profile:[[:space:]]+$PROFILE([[:space:]#]|$)" "$ROOT/.portable-environment.yaml" || { echo 'Profile/repository mismatch.' >&2; exit 3; }
if [[ "$PROFILE" == corporate ]] && ! grep -Eq '^corporate_target_isolation:[[:space:]]+verified$' "$ROOT/.portable-environment.yaml"; then
  echo 'Corporate Skillshare commands require corporate_target_isolation: verified after reviewing isolated native targets.' >&2
  exit 3
fi
[[ -f "$ROOT/config.yaml" ]] || { echo 'Profile has not been bootstrapped; run bootstrap.sh first.' >&2; exit 2; }
export SKILLSHARE_CONFIG="$ROOT/config.yaml"
# Local credentials the harnesses use, so checks and syncs see the same environment.
[[ -r "$HOME/.config/skillshare/mcp.env" ]] && . "$HOME/.config/skillshare/mcp.env"
[[ -r "$HOME/.shared_env.sh" ]] && . "$HOME/.shared_env.sh"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/ai-environment/$PROFILE"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}/ai-environment/$PROFILE"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}/ai-environment/$PROFILE"
command -v skillshare >/dev/null 2>&1 || [[ -x "$HOME/.local/bin/skillshare" ]] || { echo 'Skillshare CLI is not installed.' >&2; exit 4; }
if command -v skillshare >/dev/null 2>&1; then exec skillshare "$@"; else exec "$HOME/.local/bin/skillshare" "$@"; fi

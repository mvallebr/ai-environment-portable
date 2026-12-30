#!/usr/bin/env bash
# Ensure OMP's trusted config tree has no group/world write bits.
# tern-delegate refuses trusted OMP files (config.yml, models.yml) that are
# group- or world-writable. Preview by default; pass --apply to change modes.
set -euo pipefail

APPLY=0
while (($#)); do
  case "$1" in
    --apply) APPLY=1; shift ;;
    --dry-run) APPLY=0; shift ;;
    --help|-h)
      cat <<'EOF'
Usage: scripts/harden-omp-agent.sh [--apply]
Removes group/world write bits from every file and directory under the OMP
agent directory (default ~/.omp/agent, or $PI_CODING_AGENT_DIR). Without
--apply it only lists what would change. The OMP models.yml/config.yml loader
used by tern-delegate rejects trusted files with group/other write bits.
EOF
      exit 0 ;;
    *) printf 'Unknown option: %s\n' "$1" >&2; exit 64 ;;
  esac
done

OMP_ROOT="${PI_CODING_AGENT_DIR:-$HOME/.omp/agent}"
if [[ ! -d "$OMP_ROOT" ]]; then
  echo "OMP agent directory not found: $OMP_ROOT (nothing to harden)"
  exit 0
fi

mapfile -d '' BAD < <(find "$OMP_ROOT" -mindepth 0 \( -type f -o -type d \) -perm /022 -print0)
if ((${#BAD[@]} == 0)); then
  echo "OMP trusted tree has no group/world-writable paths: $OMP_ROOT"
  exit 0
fi

if ((APPLY)); then
  find "$OMP_ROOT" \( -type f -o -type d \) -perm /022 -exec chmod go-w {} +
  echo "Removed group/world write bits from ${#BAD[@]} path(s) under $OMP_ROOT"
else
  printf 'Would remove group/world write bits (chmod go-w) from %d path(s) under %s, e.g.:\n' "${#BAD[@]}" "$OMP_ROOT"
  printf '  %s\n' "${BAD[@]:0:10}"
  echo 'Re-run with --apply to change modes.'
fi

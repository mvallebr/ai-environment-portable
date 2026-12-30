#!/usr/bin/env bash
# Apply the local tern-delegate patch that lets its OMP driver accept model
# routes from OMP's own catalog (built-in providers such as openai-codex and
# opencode-go), not only routes declared in ~/.omp/agent/models.yml.
# Preview by default; pass --apply to modify the installed plugin.
set -euo pipefail

APPLY=0
while (($#)); do
  case "$1" in
    --apply) APPLY=1; shift ;;
    --dry-run) APPLY=0; shift ;;
    --help|-h)
      cat <<'EOF'
Usage: scripts/tern-delegate-patch.sh [--apply]
Applies extras/tern-delegate/patches/0001-omp-native-model-catalog.patch to the
installed tern-delegate plugin (default path from `tern plugin dir`, or
$TERN_DELEGATE_PLUGIN_DIR). Without --apply it only reports what it would do.
The patch is idempotent: an already patched plugin is left untouched, and a
dry-run refuses a patch that no longer applies to the installed plugin.
EOF
      exit 0 ;;
    *) printf 'Unknown option: %s\n' "$1" >&2; exit 64 ;;
  esac
done

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
PATCH="$ROOT/extras/tern-delegate/patches/0001-omp-native-model-catalog.patch"
[[ -f "$PATCH" ]] || { echo "Missing tern-delegate patch: $PATCH" >&2; exit 2; }

if [[ -n "${TERN_DELEGATE_PLUGIN_DIR:-}" ]]; then
  PLUGIN_DIR="$TERN_DELEGATE_PLUGIN_DIR"
else
  plugin_root=""
  if command -v tern >/dev/null 2>&1; then
    plugin_root="$(tern plugin dir 2>/dev/null || true)"
  fi
  [[ -n "$plugin_root" ]] || plugin_root="$HOME/.config/tern/plugins"
  PLUGIN_DIR="$plugin_root/tern-delegate"
fi

if [[ ! -d "$PLUGIN_DIR/py/drivers" ]]; then
  echo "tern-delegate plugin not installed at $PLUGIN_DIR; nothing to patch."
  exit 0
fi

omp_py="$PLUGIN_DIR/py/drivers/omp.py"
loader_py="$PLUGIN_DIR/py/config_loader.py"
if grep -Fq 'def native_model_routes(' "$omp_py" && grep -Fq 'def executable_all(' "$loader_py"; then
  echo "tern-delegate OMP native model catalog patch is already applied: $PLUGIN_DIR"
  exit 0
fi
if grep -Fq 'def native_model_routes(' "$omp_py" || grep -Fq 'def executable_all(' "$loader_py"; then
  echo "tern-delegate at $PLUGIN_DIR is partially patched; reinstall the plugin and re-run." >&2
  exit 1
fi

command -v patch >/dev/null 2>&1 || { echo 'Missing dependency: patch.' >&2; exit 4; }
if ! patch -p1 --dry-run --forward --silent -d "$PLUGIN_DIR" < "$PATCH"; then
  echo "Patch does not apply cleanly to $PLUGIN_DIR (plugin changed?); reinstall tern-delegate and review the patch." >&2
  exit 1
fi

if ((APPLY)); then
  patch -p1 --forward --silent --no-backup-if-mismatch -d "$PLUGIN_DIR" < "$PATCH"
  echo "Applied tern-delegate OMP native model catalog patch: $PLUGIN_DIR"
else
  echo "Would apply tern-delegate OMP native model catalog patch: $PLUGIN_DIR"
fi

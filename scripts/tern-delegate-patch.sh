#!/usr/bin/env bash
# Apply the local tern-delegate patches under extras/tern-delegate/patches/.
# 0001 lets the OMP driver accept routes from OMP's own catalog (built-in
# providers such as openai-codex and opencode-go) in addition to models.yml;
# 0002 makes concurrent workers safe across Tern plugin reloads and live
# follow-ups (transient reload retry, stored launch config inheritance,
# unprintable observed model tolerated) and exposes restore state in ping;
# 0003 reports a silently downgraded --notify-parent and adds live tests for
# out-of-order, queued (busy parent) and reload-spanning worker completions.
# 0004 adds `ask` to the restricted OMP worker tool lists (read-only and
# no-subagent), so a worker can put its question in its own Tern pane.
# 0005 waits for a non-empty parent composer draft before delivering
# completion, waiting or fault prompts, so notifications cannot overwrite the
# owner's in-progress input.
#
# Tern watches the plugins folder and reloads every plugin on any change
# (changes are batched over 300ms). This script validates patches and tests in
# a staging copy outside the watched folder, installs every changed file in one
# short batch (one reload), and waits for the bridge to settle. Preview by
# default; pass --apply to modify the installed plugin.
set -euo pipefail

APPLY=0
while (($#)); do
  case "$1" in
    --apply) APPLY=1; shift ;;
    --dry-run) APPLY=0; shift ;;
    --help|-h)
      cat <<'EOF'
Usage: scripts/tern-delegate-patch.sh [--apply]
Applies every extras/tern-delegate/patches/*.patch to the installed
tern-delegate plugin (default path from `tern plugin dir`, or
$TERN_DELEGATE_PLUGIN_DIR), in filename order. Without --apply it only reports
what it would do. On --apply the patches are staged and tested in a temporary
copy; changed files are then written in one batch so Tern reloads the plugin
once, and the script waits for the bridge to respond again. Idempotent: an
already patched plugin is left untouched, and a patch that no longer applies
leaves the installed plugin untouched.
EOF
      exit 0 ;;
    *) printf 'Unknown option: %s\n' "$1" >&2; exit 64 ;;
  esac
done

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
PATCH_DIR="$ROOT/extras/tern-delegate/patches"
mapfile -t PATCHES < <(find "$PATCH_DIR" -maxdepth 1 -type f -name '*.patch' 2>/dev/null | LC_ALL=C sort)
if ((${#PATCHES[@]} == 0)); then
  echo "No tern-delegate patches in $PATCH_DIR; nothing to patch."
  exit 0
fi

# Applied-state markers: a later patch can shift the context of an earlier one,
# so reverse dry-run alone is not enough. Format: <patch basename>|<file>|<literal>.
MARKERS=(
  "0001-omp-native-model-catalog.patch|py/drivers/omp.py|def native_model_routes("
  "0002-concurrent-workers.patch|bin/tern-delegate|TRANSIENT_RETRY_SECONDS ="
  "0003-concurrent-notifications.patch|bin/tern-delegate|will NOT notify the parent pane"
  "0004-omp-worker-ask.patch|py/drivers/omp.py|READ_TOOLS = \"read,grep,glob,ask\""
  "0005-parent-draft-guard.patch|window.luau|local function defer_parent_prompt"
)
marker_for() {
  local name="$1" entry
  for entry in "${MARKERS[@]}"; do
    if [[ "${entry%%|*}" == "$name" ]]; then
      entry="${entry#*|}"
      printf '%s\n%s\n' "${entry%%|*}" "${entry#*|}"
      return 0
    fi
  done
  return 1
}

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

NEEDS=()
for patch_file in "${PATCHES[@]}"; do
  name="$(basename "$patch_file")"
  if marker="$(marker_for "$name")"; then
    rel="${marker%%$'\n'*}"
    text="${marker#*$'\n'}"
    if [[ -f "$PLUGIN_DIR/$rel" ]] && grep -Fq -- "$text" "$PLUGIN_DIR/$rel"; then
      echo "Already applied: $name"
      if ((${#NEEDS[@]} > 0)); then
        echo "tern-delegate at $PLUGIN_DIR is partially patched (a later patch is applied without an earlier one); reinstall the plugin and re-run." >&2
        exit 1
      fi
      continue
    fi
  elif patch -p1 --dry-run --reverse --silent --forward -d "$PLUGIN_DIR" < "$patch_file" >/dev/null 2>&1; then
    echo "Already applied: $name"
    if ((${#NEEDS[@]} > 0)); then
      echo "tern-delegate at $PLUGIN_DIR is partially patched; reinstall the plugin and re-run." >&2
      exit 1
    fi
    continue
  fi
  NEEDS+=("$patch_file")
done

if ((${#NEEDS[@]} == 0)); then
  echo "All tern-delegate local patches are already applied: $PLUGIN_DIR"
  exit 0
fi

command -v patch >/dev/null 2>&1 || { echo 'Missing dependency: patch.' >&2; exit 4; }

had_bridge=0
if [[ -z "${TERN_DELEGATE_PLUGIN_DIR:-}" ]] && command -v tern-delegate >/dev/null 2>&1 \
    && timeout 3 tern-delegate ping >/dev/null 2>&1; then
  had_bridge=1
fi

staging="$(mktemp -d "${TMPDIR:-/tmp}/tern-delegate-patch.XXXXXX")"
trap 'rm -rf "$staging"' EXIT
cp -a "$PLUGIN_DIR/." "$staging/"
# The installed package can carry runtime bytecode caches. The plugin tests
# assert a clean package, so strip them from the staging copy only.
find "$staging" -type d -name '__pycache__' -prune -exec rm -rf {} +

CHANGED=()
for patch_file in "${NEEDS[@]}"; do
  if ! patch -p1 --dry-run --forward --silent -d "$staging" < "$patch_file" >/dev/null 2>&1; then
    echo "Patch $(basename "$patch_file") does not apply cleanly to $PLUGIN_DIR (plugin changed?); reinstall tern-delegate and review the patch." >&2
    exit 1
  fi
  patch -p1 --forward --silent --no-backup-if-mismatch -d "$staging" < "$patch_file"
  while IFS= read -r rel; do
    [[ -n "$rel" ]] && CHANGED+=("$rel")
  done < <(sed -n 's|^+++ b/||p' "$patch_file" | sed 's/[[:space:]].*$//' | LC_ALL=C sort -u)
done
mapfile -t CHANGED < <(printf '%s\n' "${CHANGED[@]}" | LC_ALL=C sort -u)
for rel in "${CHANGED[@]}"; do
  if [[ "$rel" == /* || "$rel" == *..* ]]; then
    echo "Invalid path in tern-delegate patch: $rel" >&2
    exit 1
  fi
  if [[ ! -f "$staging/$rel" ]]; then
    echo "Patched file missing from staging: $rel" >&2
    exit 1
  fi
done

join_by() {
  local sep="$1" out="" item
  shift
  for item in "$@"; do out+="${out:+$sep}$item"; done
  printf '%s' "$out"
}
names=()
for patch_file in "${NEEDS[@]}"; do names+=("$(basename "$patch_file")"); done
patched_names="$(join_by ', ' "${names[@]}")"

if ((APPLY)); then
  if command -v python3 >/dev/null 2>&1; then
    if ! test_output="$(cd "$staging" && PYTHONDONTWRITEBYTECODE=1 python3 -B -m unittest discover -s tests -p 'test_*.py' 2>&1)"; then
      printf '%s\n' "$test_output" >&2
      echo "Staged tern-delegate patch tests failed; installed plugin left untouched." >&2
      exit 1
    fi
  fi
  # One short batch keeps Tern's 300ms change debounce to a single reload.
  for rel in "${CHANGED[@]}"; do
    mkdir -p "$PLUGIN_DIR/$(dirname -- "$rel")"
    cp -- "$staging/$rel" "$PLUGIN_DIR/$rel"
  done
  printf 'Applied tern-delegate local patch(es) to %s in one batch: %s\n' "$PLUGIN_DIR" "$patched_names"
  if ((had_bridge)); then
    echo "Waiting for the Tern plugin reload to finish..."
    deadline=$(( $(date +%s) + 25 ))
    while true; do
      ping_out="$(timeout 3 tern-delegate ping --json 2>/dev/null || true)"
      if [[ -n "$ping_out" ]] && ! grep -Fq '"restoring": true' <<<"$ping_out"; then
        break
      fi
      if (( $(date +%s) >= deadline )); then
        echo "Tern plugin bridge did not settle within 25s; workers keep running. Check with: tern-delegate ping" >&2
        exit 1
      fi
      sleep 0.2
    done
    echo "Tern plugin bridge is responding again."
  fi
else
  printf 'Would apply tern-delegate local patch(es) to %s: %s\n' "$PLUGIN_DIR" "$patched_names"
fi

#!/usr/bin/env bash
# Preview or install the terminal plugins declared in terminal-plugins.yaml.
# Tern and Herdr plugins are NOT Skillshare plugins; each terminal's own manager
# installs them. Without --apply this only prints what it would do.
set -euo pipefail

APPLY=0
while (($#)); do
  case "$1" in
    --apply) APPLY=1; shift ;;
    --dry-run) APPLY=0; shift ;;
    --help|-h)
      cat <<'EOF'
Usage: scripts/terminal-plugins.sh [--apply]
Reads terminal-plugins.yaml and installs missing plugins through the manager of
each terminal (tern plugin install, herdr plugin install). Without --apply it
only previews. Already installed plugin ids are skipped; existing plugins are
never updated or forced.
EOF
      exit 0 ;;
    *) printf 'Unknown option: %s\n' "$1" >&2; exit 64 ;;
  esac
done

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
MANIFEST="$ROOT/terminal-plugins.yaml"
[[ -f "$MANIFEST" ]] || { echo 'No terminal-plugins.yaml in this repository; nothing to do.'; exit 0; }

# The manifest is a deliberately small YAML subset:
#   tool:
#     - id: NAME
#       source: SOURCE
#       ref: REF        (optional)
manifest_rows() {
  awk '
    function flush() {
      if (tool != "" && id != "") print tool "\t" id "\t" source "\t" ref
      id = ""; source = ""; ref = ""
    }
    /^[A-Za-z0-9_-]+:[[:space:]]*$/ { flush(); tool = $0; sub(/:.*/, "", tool); next }
    /^[[:space:]]*-[[:space:]]+id:/ {
      flush()
      id = $0; sub(/^[[:space:]]*-[[:space:]]+id:[[:space:]]*/, "", id)
      next
    }
    /^[[:space:]]+source:/ { source = $0; sub(/^[[:space:]]+source:[[:space:]]*/, "", source); next }
    /^[[:space:]]+ref:/ { ref = $0; sub(/^[[:space:]]+ref:[[:space:]]*/, "", ref); next }
    END { flush() }
  ' "$MANIFEST"
}

FAILURES=0
while IFS=$'\t' read -r tool id source ref; do
  [[ -n "$tool" && -n "$id" && -n "$source" ]] || continue
  case "$tool" in
    tern)
      if ! command -v tern >/dev/null 2>&1; then
        printf 'Skipping Tern plugin %s: tern is not on PATH.\n' "$id"
        continue
      fi
      if tern plugin list --json 2>/dev/null | grep -Eq "\"id\"[[:space:]]*:[[:space:]]*\"${id}\""; then
        printf 'Tern plugin %s is already installed; leaving it as is.\n' "$id"
        continue
      fi
      if ((APPLY)); then
        if ! tern plugin install "$source"; then
          printf 'ERROR: Tern plugin %s failed to install from %s.\n' "$id" "$source" >&2
          FAILURES=$((FAILURES + 1))
        fi
      else
        printf 'Would install Tern plugin %s: tern plugin install %s\n' "$id" "$source"
      fi
      ;;
    herdr)
      if ! command -v herdr >/dev/null 2>&1; then
        printf 'Skipping Herdr plugin %s: herdr is not on PATH.\n' "$id"
        continue
      fi
      if herdr plugin list --json 2>/dev/null | grep -Eq "\"plugin_id\"[[:space:]]*:[[:space:]]*\"${id}\""; then
        printf 'Herdr plugin %s is already installed; leaving it as is.\n' "$id"
        continue
      fi
      args=(plugin install "$source")
      [[ -n "$ref" ]] && args+=(--ref "$ref")
      args+=(-y)
      if ((APPLY)); then
        if ! herdr "${args[@]}"; then
          printf 'ERROR: Herdr plugin %s failed to install from %s.\n' "$id" "$source" >&2
          FAILURES=$((FAILURES + 1))
        fi
      else
        printf 'Would install Herdr plugin %s: herdr %s\n' "$id" "${args[*]}"
      fi
      ;;
    *)
      printf 'Unknown terminal plugin tool in manifest: %s\n' "$tool" >&2
      FAILURES=$((FAILURES + 1))
      ;;
  esac
done < <(manifest_rows)

((FAILURES == 0)) || exit 1

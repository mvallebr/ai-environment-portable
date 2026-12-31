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
Reads terminal-plugins.yaml and installs or links missing plugins through the
manager of each terminal (tern plugin install/link, herdr plugin install).
Without --apply it only previews. Already installed plugin ids are skipped;
existing plugins are never updated or forced. `link: true` entries link a
package directory from this repository instead of copying it.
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
#       link: true      (optional; source is a package directory in this repo)
manifest_rows() {
  awk '
    function flush() {
      if (tool != "" && id != "") print tool "|" id "|" source "|" link "|" ref
      id = ""; source = ""; ref = ""; link = ""
    }
    /^[A-Za-z0-9_-]+:[[:space:]]*$/ { flush(); tool = $0; sub(/:.*/, "", tool); next }
    /^[[:space:]]*-[[:space:]]+id:/ {
      flush()
      id = $0; sub(/^[[:space:]]*-[[:space:]]+id:[[:space:]]*/, "", id)
      next
    }
    /^[[:space:]]+source:/ { source = $0; sub(/^[[:space:]]+source:[[:space:]]*/, "", source); next }
    /^[[:space:]]+ref:/ { ref = $0; sub(/^[[:space:]]+ref:[[:space:]]*/, "", ref); next }
    /^[[:space:]]+link:/ { link = $0; sub(/^[[:space:]]+link:[[:space:]]*/, "", link); next }
    END { flush() }
  ' "$MANIFEST"
}

local_link_path() {
  local source="$1"
  case "$source" in
    /*) printf '%s\n' "$source" ;;
    "~/"*) printf '%s\n' "$HOME/${source:2}" ;;
    *) printf '%s\n' "$ROOT/$source" ;;
  esac
}

FAILURES=0
while IFS='|' read -r tool id source link ref; do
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
      if [[ "$link" == "true" ]]; then
        link_dir=
        link_dir="$(local_link_path "$source")"
        if [[ ! -d "$link_dir" ]]; then
          printf 'ERROR: Tern plugin %s local link target is missing: %s\n' "$id" "$link_dir" >&2
          FAILURES=$((FAILURES + 1))
          continue
        fi
        if ((APPLY)); then
          if ! tern plugin link "$link_dir"; then
            printf 'ERROR: Tern plugin %s failed to link from %s.\n' "$id" "$link_dir" >&2
            FAILURES=$((FAILURES + 1))
          fi
        else
          printf 'Would link Tern plugin %s: tern plugin link %s\n' "$id" "$link_dir"
        fi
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

# Tern installs its managed omp under ~/.local/share/tern/omp/bin/omp and puts
# it on the PATH of Tern shells, but tern-delegate's host resolves the driver
# with shutil.which from the daemon's PATH. Link it into ~/.local/bin so role
# discovery (omp role) works from the Tern daemon without a session restart.
ensure_tern_omp_link() {
  local managed="$HOME/.local/share/tern/omp/bin/omp"
  local link="$HOME/.local/bin/omp"
  if [[ ! -x "$managed" ]]; then
    return 0
  fi
  if [[ -L "$link" ]]; then
    local resolved
    resolved="$(readlink -f "$link" 2>/dev/null || true)"
    if [[ "$resolved" == "$(readlink -f "$managed" 2>/dev/null || true)" ]]; then
      return 0
    fi
    printf 'WARNING: %s is a symlink to %s, not Tern-managed omp; leaving it untouched.\n' "$link" "$resolved" >&2
    return 0
  fi
  if [[ -e "$link" ]]; then
    printf 'Leaving %s as a regular file (not replacing an existing omp).\n' "$link"
    return 0
  fi
  if ((APPLY)); then
    mkdir -p "$HOME/.local/bin"
    ln -sfn "$managed" "$link"
    printf 'Linked %s -> %s for tern-delegate role discovery\n' "$link" "$managed"
  else
    printf 'Would link %s -> %s for tern-delegate role discovery\n' "$link" "$managed"
  fi
}

# Provide a tracked tern-delegate role config on fresh machines. Never replace
# an existing user config; a new file is created 0600 under a 0700 directory.
ensure_tern_delegate_config() {
  local src="$ROOT/extras/tern-delegate/config.toml"
  local dir="$HOME/.config/tern-delegate"
  local dest="$dir/config.toml"
  [[ -f "$src" ]] || return 0
  if [[ -f "$dest" ]]; then
    return 0
  fi
  if ((APPLY)); then
    mkdir -p -m 700 "$dir"
    install -m 600 "$src" "$dest"
    printf 'Installed %s (mode 600)\n' "$dest"
  else
    printf 'Would install %s (mode 600) from extras/tern-delegate/config.toml\n' "$dest"
  fi
}

# Drop-in config.toml is not enough: upstream tern-delegate's OMP driver rejects
# routes that exist only in OMP's built-in catalog (openai-codex, opencode-go,
# ...), its CLI is not reload-safe for concurrent workers, and it can silently
# downgrade --notify-parent. The local patches add those fixes; see
# scripts/tern-delegate-patch.sh.
ensure_tern_delegate_patch() {
  local script="$ROOT/scripts/tern-delegate-patch.sh"
  [[ -x "$script" ]] || return 0
  if ((APPLY)); then
    "$script" --apply || FAILURES=$((FAILURES + 1))
  else
    "$script"
  fi
}

if command -v tern >/dev/null 2>&1; then
  ensure_tern_omp_link
  ensure_tern_delegate_config
  ensure_tern_delegate_patch
fi

((FAILURES == 0)) || exit 1

#!/usr/bin/env bash
set -euo pipefail

KEY_NAME=COROUTER_API_KEY
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
mcp_env="$config_home/skillshare/mcp.env"
environment_file="$config_home/environment.d/99-skillshare-mcp.conf"
dropin_dir="$config_home/systemd/user/herdr.service.d"
dropin_file="$dropin_dir/10-skillshare-env.conf"

die() {
  printf 'Error: %s\n' "$*" >&2
  exit 1
}

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
  cat <<'EOF'
Usage: omp-open-design-setup.sh [--sync-existing]

Prompts for an OpenDesign Router API key without echoing it and stores it in:
  ~/.config/skillshare/mcp.env               (exported shell variable)
  ~/.config/environment.d/99-skillshare-mcp.conf (systemd user services)

When a user-level herdr.service unit exists, also installs
~/.config/systemd/user/herdr.service.d/10-skillshare-env.conf so the service
loads the credential file on start, and runs systemctl --user daemon-reload.

--sync-existing  Re-read COROUTER_API_KEY from mcp.env instead of prompting.
                 Use this to repair the systemd copy or drop-in after an edit.
EOF
  exit 0
fi

if [[ $# -gt 1 || ( $# -eq 1 && "$1" != "--sync-existing" ) ]]; then
  die "unsupported arguments; use --help"
fi

if ! command -v omp >/dev/null 2>&1; then
  die "omp is not on PATH"
fi
if ! omp models open-design 2>/dev/null | grep -q 'kimi-k3.2-flash-eco'; then
  die "OpenDesign models are not configured in OMP (~/.omp/agent/models.yml)"
fi

if [[ "${1:-}" == "--sync-existing" ]]; then
  [[ -r "$mcp_env" ]] || die "credential file not found: $mcp_env"
  raw_key="$(
    awk -v key="$KEY_NAME" '
      $0 ~ "^[[:space:]]*(export[[:space:]]+)?" key "=" { line = $0 }
      END {
        sub("^[[:space:]]*(export[[:space:]]+)?" key "=", "", line)
        print line
      }
    ' "$mcp_env"
  )"
  if [[ ${#raw_key} -ge 2 && ${raw_key:0:1} == "'" && ${raw_key: -1} == "'" ]]; then
    raw_key="${raw_key:1:${#raw_key}-2}"
  elif [[ ${#raw_key} -ge 2 && ${raw_key:0:1} == '"' && ${raw_key: -1} == '"' ]]; then
    raw_key="${raw_key:1:${#raw_key}-2}"
  fi
  api_key="$raw_key"
  unset raw_key
else
  printf 'Paste your OpenDesign Router API key (input hidden): '
  IFS= read -r -s api_key </dev/tty
  printf '\n'
fi

[[ -n "$api_key" ]] || die "no key entered; nothing changed"
if [[ ! "$api_key" =~ ^[A-Za-z0-9._~+/@:=-]+$ ]]; then
  die "the key contains unexpected characters; nothing changed"
fi
export COROUTER_API_KEY="$api_key"

write_var() {
  local file="$1" line="$2" tmp
  mkdir -p "$(dirname "$file")"
  tmp="$(mktemp "$file.XXXXXX")"
  if [[ -f "$file" ]]; then
    awk -v key="$KEY_NAME" '
      BEGIN { re = "^[[:space:]]*(export[[:space:]]+)?" key "=" }
      $0 !~ re { print }
    ' "$file" > "$tmp"
  fi
  printf '%s\n' "$line" >> "$tmp"
  chmod 600 "$tmp"
  mv -f "$tmp" "$file"
}

write_var "$mcp_env" "export ${KEY_NAME}=${api_key}"

umask 077
write_var "$environment_file" "${KEY_NAME}=${api_key}"

if command -v systemctl >/dev/null 2>&1; then
  systemctl --user import-environment "$KEY_NAME" 2>/dev/null || true
  if systemctl --user list-unit-files herdr.service --no-legend 2>/dev/null | grep -q '^herdr\.service'; then
    mkdir -p "$dropin_dir"
    printf '[Service]\nEnvironmentFile=%s\n' "$environment_file" > "$dropin_file"
    chmod 644 "$dropin_file"
    systemctl --user daemon-reload
  fi
fi

printf 'Saved %s in:\n  %s\n  %s\n' "$KEY_NAME" "$mcp_env" "$environment_file"
if [[ -f "$dropin_file" ]]; then
  printf 'Herdr environment drop-in: %s\n' "$dropin_file"
  printf 'Restart herdr.service (or reboot) so new OMP sessions inherit the updated environment.\n'
else
  printf 'Restart affected services or open new harness sessions to inherit the updated environment.\n'
fi
unset api_key

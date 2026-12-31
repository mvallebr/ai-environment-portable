#!/usr/bin/env bash
set -euo pipefail

KEY_NAME=BING_API_KEY
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
mcp_env="$config_home/skillshare/mcp.env"
tmp=""
cleanup() {
  if [[ -n "$tmp" ]]; then
    rm -f "$tmp"
  fi
}
trap cleanup EXIT

die() {
  printf 'Error: %s\n' "$*" >&2
  exit 1
}

usage() {
  cat <<'USAGE'
Usage: set-search-console-bing-key.sh [--check]

Prompts for a Bing Webmaster Tools API key without echoing it and stores only
the local Skillshare credential line:

  ~/.config/skillshare/mcp.env
    export BING_API_KEY=...

The key is never printed, passed as a command-line argument, committed, or
written to the repository. The file is kept at mode 600 and other lines in it
are preserved.

--check  Report whether BING_API_KEY is present and the file mode, without
         printing the value. Exits 0 when present/exported at mode 600.
--help   Show this help.
USAGE
}

case "${1:-}" in
  --help|-h)
    usage
    exit 0
    ;;
  --check)
    if [[ ! -f "$mcp_env" ]]; then
      printf 'BING_API_KEY: absent (%s does not exist)\n' "$mcp_env"
      exit 1
    fi
    mode="$(stat -c '%a' "$mcp_env" 2>/dev/null || printf 'unknown')"
    if grep -Eq '^[[:space:]]*export[[:space:]]+BING_API_KEY=' "$mcp_env"; then
      status=present
      rc=0
    elif grep -Eq '^[[:space:]]*BING_API_KEY=' "$mcp_env"; then
      status='present but not exported'
      rc=1
    else
      status=absent
      rc=1
    fi
    printf 'BING_API_KEY: %s\ncredential file: %s (mode %s)\n' "$status" "$mcp_env" "$mode"
    if [[ "$mode" != "600" ]]; then
      printf 'Error: credential file mode must be 600\n' >&2
      rc=1
    fi
    exit "$rc"
    ;;
  '')
    ;;
  *)
    die "unsupported arguments; use --help"
    ;;
esac

if [[ ! -r /dev/tty ]]; then
  die "an interactive terminal is required; run this in a Tern shell"
fi
printf 'Paste your Bing Webmaster Tools API key (input hidden): ' >&2
IFS= read -r -s api_key </dev/tty || true
printf '\n' >&2
[[ -n "$api_key" ]] || die "no key entered; nothing changed"
if [[ ${#api_key} -gt 4096 || "$api_key" =~ [[:space:][:cntrl:]] ]]; then
  unset api_key
  die "the key contains whitespace/control characters; nothing changed"
fi

mkdir -p "$(dirname "$mcp_env")"
tmp="$(mktemp "${mcp_env}.XXXXXX")"
chmod 600 "$tmp"
if [[ -f "$mcp_env" ]]; then
  awk -v key="$KEY_NAME" '
    BEGIN { re = "^[[:space:]]*(export[[:space:]]+)?" key "=" }
    $0 !~ re { print }
  ' "$mcp_env" > "$tmp"
fi
printf 'export %s=%s\n' "$KEY_NAME" "$api_key" >> "$tmp"
chmod 600 "$tmp"
mv -f "$tmp" "$mcp_env"
tmp=""
unset api_key

printf 'Saved %s in %s (mode 600; value not printed).\n' "$KEY_NAME" "$mcp_env"
printf 'Source it in a new shell (or the Skillshare wrapper will source it):\n  . %q\n' "$mcp_env"
printf 'Then check with: scripts/check-search-console-bing.sh\n'

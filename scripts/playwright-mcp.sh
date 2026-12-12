#!/usr/bin/env bash
# Launch Playwright MCP, attaching to the user's running Chrome when possible.
#
# Attach path: the browser websocket endpoint from DevToolsActivePort (see
# cdp-ws-endpoint.sh). Chrome >= 136 has no HTTP /json/version discovery, so an
# http:// --cdp-endpoint URL fails; a ws:// endpoint connects directly.
# Overrides: PLAYWRIGHT_CDP_ENDPOINT forces an endpoint; PLAYWRIGHT_CDP_ATTACH=0
# disables attach and launches Playwright's own managed browser instead.
#
# Runtime: prefer the pre-installed prefix ($BROWSER_MCP_PREFIX, default
# ~/.local/share/browser-mcps) and exec node directly. npx at runtime breaks
# under OpenCode's command sandbox (ENOSYS on npm cache writes), while a plain
# node exec of already-installed files works there. Falls back to npx when the
# prefix is absent (fine outside sandboxes, e.g. omp).
#
# The MCP definition in mcp.yaml calls this script by name (installed by the
# bootstrap as `skillshare-playwright-mcp`), so the definition stays portable.
# Note: no redirections to /dev/null in this script — OpenCode's sandbox blocks
# them (ENOSYS), and MCP servers may log to stderr freely.
set -euo pipefail

MCP_VERSION="0.0.87"
PREFIX="${BROWSER_MCP_PREFIX:-$HOME/.local/share/browser-mcps}"
ENTRY="$PREFIX/lib/node_modules/@playwright/mcp/cli.js"

resolve_ws_endpoint() {
  # No redirections here: OpenCode's sandbox blocks /dev/null opens (ENOSYS).
  local installed="$HOME/.local/bin/skillshare-cdp-ws-endpoint"
  if [[ -x "$installed" ]]; then
    "$installed" && return 0
  fi
  local sibling
  sibling="$(dirname "${BASH_SOURCE[0]:-$0}")/cdp-ws-endpoint.sh"
  [[ -x "$sibling" ]] && "$sibling" && return 0
  return 1
}

args=()
endpoint="${PLAYWRIGHT_CDP_ENDPOINT:-}"
if [[ -z "$endpoint" && "${PLAYWRIGHT_CDP_ATTACH:-1}" != "0" ]]; then
  endpoint="$(resolve_ws_endpoint || true)"
fi
if [[ -n "$endpoint" ]]; then
  args=(--cdp-endpoint "$endpoint")
fi

if [[ -f "$ENTRY" ]]; then
  exec node "$ENTRY" "${args[@]}" "$@"
fi
exec npx -y "@playwright/mcp@${MCP_VERSION}" "${args[@]}" "$@"

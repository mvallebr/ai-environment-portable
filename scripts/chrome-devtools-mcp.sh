#!/usr/bin/env bash
# Launch chrome-devtools-mcp with a Chrome/Chromium binary that exists on this machine.
#
# The MCP definition in mcp.yaml calls this script by name, so the definition stays
# portable: the repository path is never written into the shared source. The bootstrap
# installs this script as `skillshare-chrome-devtools-mcp` in the user's PATH.
#
# Resolution order: CHROME_PATH, a system Chrome/Chromium, then the Chrome copies
# already downloaded for Puppeteer or Playwright. A flatpak-only machine falls back
# to the downloaded copies, because the flatpak binary cannot be executed directly.
set -euo pipefail

MCP_VERSION="1.8.0"

find_browser() {
  local candidate
  if [[ -n "${CHROME_PATH:-}" && -x "${CHROME_PATH}" ]]; then
    printf '%s\n' "$CHROME_PATH"
    return 0
  fi
  for candidate in google-chrome-stable google-chrome chromium chromium-browser chrome; do
    local found
    found="$(command -v "$candidate" || true)"
    if [[ -n "$found" ]]; then
      printf '%s\n' "$found"
      return 0
    fi
  done
  for candidate in \
    "$HOME"/.cache/puppeteer/chrome/*/chrome-linux64/chrome \
    "$HOME"/.cache/puppeteer/chrome/*/chrome-linux/chrome \
    "$HOME"/.cache/ms-playwright/chromium-*/chrome-linux64/chrome \
    "$HOME"/.cache/ms-playwright/chromium-*/chrome-linux/chrome; do
    [[ -x "$candidate" ]] && { printf '%s\n' "$candidate"; return 0; }
  done
  return 1
}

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

# Attach preference, in order:
# 1. CHROME_BROWSER_URL (explicit http endpoint; note Chrome >= 136 removed HTTP
#    discovery, so this is kept only for older Chromes).
# 2. The running Chrome's websocket endpoint from DevToolsActivePort (see
#    cdp-ws-endpoint.sh) — attaches to the user's real profile. Disable with
#    CHROME_CDP_ATTACH=0.
# 3. Launch a managed Chrome with the resolved binary (previous behavior).
args=()
if [[ -n "${CHROME_BROWSER_URL:-}" ]]; then
  args=(--browserUrl "$CHROME_BROWSER_URL")
elif [[ "${CHROME_CDP_ATTACH:-1}" != "0" ]]; then
  ws_endpoint="$(resolve_ws_endpoint || true)"
  [[ -n "$ws_endpoint" ]] && args=(--wsEndpoint "$ws_endpoint")
fi

if [[ ${#args[@]} -eq 0 ]]; then
  browser_path="$(find_browser || true)"
  if [[ -z "$browser_path" ]]; then
    echo "skillshare-chrome-devtools-mcp: no Chrome or Chromium found." >&2
    echo "Install one (a system package, Puppeteer or Playwright) or set CHROME_PATH." >&2
    exit 4
  fi
  args=(--executablePath "$browser_path")
fi

# Prefer the pre-installed prefix and exec node directly: npx at runtime breaks
# under OpenCode's command sandbox (ENOSYS on npm cache writes). Falls back to
# npx when the prefix is absent (fine outside sandboxes, e.g. omp).
PREFIX="${BROWSER_MCP_PREFIX:-$HOME/.local/share/browser-mcps}"
ENTRY="$PREFIX/lib/node_modules/chrome-devtools-mcp/build/src/bin/chrome-devtools-mcp.js"
if [[ -f "$ENTRY" ]]; then
  exec node "$ENTRY" "${args[@]}" "$@"
fi
exec npx -y "chrome-devtools-mcp@${MCP_VERSION}" "${args[@]}" "$@"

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
    if command -v "$candidate" >/dev/null 2>&1; then
      command -v "$candidate"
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

browser_path="$(find_browser || true)"
if [[ -z "$browser_path" ]]; then
  echo "skillshare-chrome-devtools-mcp: no Chrome or Chromium found." >&2
  echo "Install one (a system package, Puppeteer or Playwright) or set CHROME_PATH." >&2
  exit 4
fi

args=(--executablePath "$browser_path")
if [[ -n "${CHROME_BROWSER_URL:-}" ]]; then
  # Attach to a running Chrome instead of launching one.
  args=(--browserUrl "$CHROME_BROWSER_URL")
fi

exec npx -y "chrome-devtools-mcp@${MCP_VERSION}" "${args[@]}" "$@"

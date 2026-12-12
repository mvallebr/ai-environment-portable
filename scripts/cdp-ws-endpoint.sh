#!/usr/bin/env bash
# Print the DevTools websocket URL of the already-running Chrome, if any.
#
# Chrome >= 136 removed the HTTP discovery endpoints (/json/version, /json/list
# return 404), so attach-by-HTTP tools break. The surviving attach path is the
# browser websocket endpoint Chrome itself writes to `DevToolsActivePort` in the
# profile directory when remote debugging is enabled (chrome://inspect →
# "Allow remote debugging"). Tools that accept a ws endpoint (chrome-devtools-mcp
# --wsEndpoint, puppeteer connect, Playwright --cdp-endpoint with a ws URL) attach
# to the user's real profile through this.
#
# Prints exactly one line on stdout: ws://127.0.0.1:<port>/devtools/browser/<uuid>
# Exit 1 (message on stderr) when no debugging Chrome is listening.
set -u

candidates=(
  "${CHROME_DEVTOOLS_ACTIVE_PORT:-}"
  "$HOME/.var/app/com.google.Chrome/config/google-chrome/DevToolsActivePort"
  "$HOME/.config/google-chrome/DevToolsActivePort"
)

# No /dev/null redirections: OpenCode's sandbox blocks those opens (ENOSYS).
listening() {
  local port="$1"
  if ss -ltn 2>&1 | grep -qE "127\.0\.0\.1:$port[[:space:]]"; then
    return 0
  fi
  local out
  out=$(curl -s -w '\n%{http_code}' --max-time 2 "http://127.0.0.1:$port/" 2>&1 || true)
  [[ "$(printf '%s' "$out" | tail -1)" != "000" ]]
}

for file in "${candidates[@]}"; do
  [[ -n "$file" && -f "$file" ]] || continue
  port=$(sed -n '1p' "$file" | tr -d '[:space:]')
  path=$(sed -n '2p' "$file" | tr -d '[:space:]')
  [[ "$port" =~ ^[0-9]+$ ]] || continue
  [[ "$path" == /devtools/browser/* ]] || continue
  if listening "$port"; then
    printf 'ws://127.0.0.1:%s%s\n' "$port" "$path"
    exit 0
  fi
  echo "cdp-ws-endpoint: $file advertises port $port but nothing listens there (Chrome restarted?)" >&2
done

echo "cdp-ws-endpoint: no Chrome remote-debugging endpoint found (enable it at chrome://inspect/#remote-debugging)" >&2
exit 1

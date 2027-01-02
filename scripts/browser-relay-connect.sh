#!/usr/bin/env bash
# Reconnect the omp harness to the browser relay served by the Chrome extension.
#
# Why this exists: the relay server is the extension's native host process. A
# Flatpak Chrome native host runs inside Chrome's PID namespace and publishes its
# namespace pid in the endpoint filename; after an omp update a self-reexec can
# also leave a pre-exec pid. The harness accepts an endpoint only when the pid
# named in the file owns the listening socket, so it reports "omp has no relay
# endpoint to use" until the file matches. This script republishes the endpoint
# from the live process.
#
# It only touches the endpoint cache of the current user. It never navigates a tab
# and never changes a harness configuration. For the full Flatpak repair (sandbox-
# visible omp launcher + flatpak override + endpoint), run browser-relay-repair.sh.
set -euo pipefail

ENDPOINTS_DIR="${OMP_BROWSER_RELAY_ENDPOINTS:-$HOME/.omp/browser-relay/endpoints}"

host_pid="$(pgrep -f 'omp browser-relay native-host' | head -1 || true)"
if [[ -z "$host_pid" ]]; then
  echo 'No omp browser relay native host is running.' >&2
  echo 'Open Chrome with the omp extension loaded, then run this again.' >&2
  echo 'If Chrome is open and no host appears, run scripts/browser-relay-repair.sh (Flatpak sandbox path/override repair).' >&2
  exit 4
fi

port="$(ss -ltnp 2>/dev/null | grep -F "pid=$host_pid," | grep -oE '127\.0\.0\.1:[0-9]+' | head -1 | cut -d: -f2)"
if [[ -z "$port" ]]; then
  echo "The native host (pid $host_pid) has no listening relay port yet." >&2
  echo 'Reload the omp extension in Chrome (chrome://extensions) and run this again.' >&2
  exit 4
fi

mkdir -p "$ENDPOINTS_DIR"
endpoint_file="$ENDPOINTS_DIR/$host_pid-$port"
printf '%s' "$host_pid-$port" > "$endpoint_file"

# Drop endpoints whose process is gone and whose port no longer answers.
for file in "$ENDPOINTS_DIR"/*; do
  [[ -e "$file" ]] || continue
  [[ "$file" == "$endpoint_file" ]] && continue
  name="$(basename "$file")"
  if [[ "$name" =~ ^([0-9]+)-([0-9]+)$ ]]; then
    dead_pid="${BASH_REMATCH[1]}"
    dead_port="${BASH_REMATCH[2]}"
    if ! kill -0 "$dead_pid" 2>/dev/null; then
      # Remove a dead endpoint even when it names the live port: only the file
      # with the live native-host pid is accepted by session discovery.
      if [[ "$dead_port" == "$port" ]] || ! ss -ltn 2>/dev/null | grep -q "127.0.0.1:$dead_port "; then
        rm -f "$file"
      fi
    fi
  fi
done

printf 'Relay endpoint published: http://127.0.0.1:%s (pid %s)\n' "$port" "$host_pid"
printf 'Check it with: browser.targets({ app: "relay" })\n'

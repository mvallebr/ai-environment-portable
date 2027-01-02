#!/usr/bin/env bash
# Diagnose the omp browser relay (Chrome extension + native host + endpoint).
# Read-only: prints metadata only (ports, pids, paths, extension IDs) — no
# cookies, tokens, or page content. Safe to run any time, with omp running or not.
#
# Exit code: 0 = relay path healthy, 1 = something needs attention (see output).
set -u

OMP_BIN="${OMP_BIN:-$(command -v omp || echo /home/$USER/.bun/bin/omp)}"
CFG="${OMP_CONFIG:-$HOME/.omp/agent/config.yml}"
RELAY_DIR="${OMP_BROWSER_RELAY_DIR:-$HOME/.omp/browser-relay}"
ENDPOINTS_DIR="$RELAY_DIR/endpoints"
FLATPAK_APP="${OMP_BROWSER_RELAY_FLATPAK_APP:-com.google.Chrome}"
FLATPAK_CHROME="$HOME/.var/app/com.google.Chrome/config/google-chrome"
HOST_CHROME="$HOME/.config/google-chrome"

problems=0
note() { printf '%s\n' "$*"; }
bad() { printf 'PROBLEM: %s\n' "$*"; problems=$((problems + 1)); }
ok() { printf 'ok: %s\n' "$*"; }

note "== omp browser relay doctor =="
note "omp: $($OMP_BIN --version 2>/dev/null | head -1) ($OMP_BIN)"

# --- config pin -------------------------------------------------------------
note ""
note "-- config ($CFG)"
if grep -qE '^browser:' "$CFG" 2>/dev/null; then
  relay_on=$(grep -A3 '^browser:' "$CFG" | grep -E 'relay:' | head -1 | awk '{print $2}')
  note "browser.relay = ${relay_on:-<unset>}"
  pin=$(grep -E '^[[:space:]]*relayUrl:' "$CFG" | head -1 | awk '{print $2}')
  if [[ -n "$pin" ]]; then
    port=$(printf '%s' "$pin" | grep -oE '[0-9]+$')
    code=$(curl -s -m 2 -o /dev/null -w '%{http_code}' "http://127.0.0.1:$port/json/list" 2>/dev/null || echo 000)
    if [[ "$code" == "200" ]]; then
      ok "browser.relayUrl pin $pin answers (but a pinned port goes stale whenever the native host restarts; discovery is the resilient default)"
    else
      bad "browser.relayUrl pinned to $pin which does NOT answer — discovery is overridden, so every session fails with 'Nothing serves ... at $pin'. Fix: remove the relayUrl line (keep a backup), then run scripts/browser-relay-connect.sh"
    fi
  else
    ok "no browser.relayUrl pin (endpoint discovery active)"
  fi
else
  bad "no browser: section in config"
fi

# --- native host process ------------------------------------------------------
note ""
note "-- native host"
host_pid=$(pgrep -f 'omp browser-relay native-host' | head -1 || true)
if [[ -z "$host_pid" ]]; then
  bad "no 'omp browser-relay native-host' process — open Chrome (extension must load) or reload it at chrome://extensions"
else
  port=$(ss -ltnp 2>/dev/null | grep -F "pid=$host_pid," | grep -oE '127\.0\.0\.1:[0-9]+' | head -1 | cut -d: -f2)
  if [[ -z "$port" ]]; then
    bad "native host pid $host_pid has no listening relay port yet — reload the omp extension in Chrome"
  else
    code=$(curl -s -m 2 -o /dev/null -w '%{http_code}' "http://127.0.0.1:$port/json/list" 2>/dev/null || echo 000)
    if [[ "$code" == "200" ]]; then
      npages=$(curl -s -m 2 "http://127.0.0.1:$port/json/list" | grep -o '"type":"page"' | wc -l)
      ok "native host pid $host_pid serving http://127.0.0.1:$port ($npages pages visible)"
    else
      bad "native host pid $host_pid listening on $port but /json/list returned HTTP $code"
    fi
  fi
fi

# --- endpoint files -----------------------------------------------------------
note ""
note "-- endpoint files ($ENDPOINTS_DIR)"
live_found=0
for file in "$ENDPOINTS_DIR"/*; do
  [[ -e "$file" ]] || continue
  name=$(basename "$file")
  if [[ "$name" =~ ^([0-9]+)-([0-9]+)$ ]]; then
    epid="${BASH_REMATCH[1]}"; eport="${BASH_REMATCH[2]}"
    owns=$(ss -ltnp 2>/dev/null | grep -F "pid=$epid," | grep -c "127.0.0.1:$eport" || true)
    if [[ "$owns" -ge 1 ]]; then
      ok "$name (pid owns socket)"; live_found=1
    else
      note "stale: $name (pid $epid does not own port $eport — session discovery will ignore it; safe to delete)"
    fi
  else
    note "unrecognized file: $name"
  fi
done
if [[ "$live_found" -eq 0 && -n "${host_pid:-}" && -n "${port:-}" ]]; then
  bad "no endpoint file matches the live native host — run scripts/browser-relay-connect.sh to republish"
fi

# --- extension + native messaging registration --------------------------------
note ""
note "-- extension registration"
for root in "$FLATPAK_CHROME" "$HOST_CHROME"; do
  [[ -d "$root" ]] || continue
  label=$([[ "$root" == *".var/app"* ]] && echo flatpak || echo host)
  manifest="$root/NativeMessagingHosts/sh.omp.browser.json"
  if [[ -f "$manifest" ]]; then
    allowed=$(grep -oE 'chrome-extension://[a-z]+/' "$manifest" | tr '\n' ' ')
    ok "[$label] NMH manifest present, allowed_origins: $allowed"
  else
    note "[$label] no NMH manifest at $manifest"
  fi
done
python3 - "$FLATPAK_CHROME" "$HOST_CHROME" <<'PYEOF'
import json, sys
for root in sys.argv[1:]:
    try:
        ls = json.load(open(root + "/Local State"))
        active = ls.get("profile", {}).get("last_used", "?")
    except Exception:
        active = "?"
    try:
        prefs = json.load(open(f"{root}/{active}/Preferences"))
        settings = prefs.get("extensions", {}).get("settings", {})
        hits = [(eid, e.get("location")) for eid, e in settings.items()
                if (e.get("path") or "").endswith("browser-relay/extension")]
    except Exception as ex:
        print(f"[$root] cannot read active profile ({active}): {ex}")
        continue
    if hits:
        for eid, loc in hits:
            print(f"ok: [{root}] active profile '{active}' has omp extension {eid} (location={loc})")
    else:
        print(f"note: [{root}] active profile '{active}' has NO omp extension entry — extension may be in another profile")
PYEOF

# --- native-host launcher visibility (Flatpak Chrome sandbox) -------------------
note ""
note "-- native-host launcher (Flatpak Chrome sandbox)"
wrapper="$RELAY_DIR/native-host"
exec_path=""
if [[ -f "$wrapper" ]]; then
  exec_path="$(sed -n "s/^exec '\([^']*\)'.*/\1/p; s/^exec \"\([^\"]*\)\".*/\1/p" "$wrapper" | head -1)"
fi
if [[ -z "$exec_path" ]]; then
  bad "cannot read the exec path from $wrapper (missing or unparsable)"
elif [[ ! -x "$exec_path" ]]; then
  bad "native-host wrapper execs $exec_path, which is not executable on the host"
else
  ok "native-host wrapper execs $exec_path"
fi

flatpak_pid=""
for p in $(pgrep -f '/app/(extra|bin)/chrome' 2>/dev/null || true); do
  [[ -r "/proc/$p/environ" ]] || continue
  if tr '\0' '\n' < "/proc/$p/environ" 2>/dev/null | grep -qx "FLATPAK_ID=$FLATPAK_APP"; then
    flatpak_pid="$p"
    break
  fi
done
if [[ -n "$flatpak_pid" && -n "$exec_path" ]]; then
  if [[ -x "/proc/$flatpak_pid/root$exec_path" ]]; then
    ok "exec path is executable inside the running Flatpak Chrome sandbox (pid $flatpak_pid)"
  else
    bad "native-host exec path $exec_path is NOT visible inside the running Flatpak Chrome sandbox (pid $flatpak_pid) — Chrome cannot spawn the native host. Run scripts/browser-relay-repair.sh"
  fi
elif [[ -n "$exec_path" ]]; then
  note "no running Flatpak Chrome process detected"
fi

if command -v flatpak >/dev/null 2>&1 && flatpak info "$FLATPAK_APP" >/dev/null 2>&1; then
  fs_line="$(flatpak info --show-permissions "$FLATPAK_APP" 2>/dev/null | grep '^filesystems=' | head -1 || true)"
  fs_entries=()
  [[ -n "$fs_line" ]] && IFS=';' read -ra fs_entries <<< "${fs_line#filesystems=}"
  check_exposed() {
    local dir="$1" kind="$2" entry base
    for entry in "${fs_entries[@]}"; do
      [[ -n "$entry" ]] || continue
      base="${entry%%:*}"
      base="${base%/}"
      [[ "$base" == "host" ]] && return 0
      if [[ "$dir" == "$base" || "$dir" == "$base/"* ]]; then
        if [[ "$kind" == "write" && "$entry" == *":ro" ]]; then
          continue
        fi
        return 0
      fi
    done
    return 1
  }
  report_exposure() {
    local dir="$1" kind="$2" label="$3"
    if check_exposed "$dir" "$kind"; then
      ok "Flatpak override ($FLATPAK_APP) exposes $dir ($label)"
    else
      bad "Flatpak override ($FLATPAK_APP) does not expose $dir ($label) — run scripts/browser-relay-repair.sh"
    fi
  }
  if [[ -d "$HOME/.local/share/tern/omp" ]]; then
    report_exposure "$HOME/.local/share/tern/omp" "read" "omp install root for the native-host exec path"
  fi
  if [[ -n "$exec_path" && "$exec_path" != "$RELAY_DIR"/* ]]; then
    report_exposure "$(dirname "$exec_path")" "read" "native-host exec dir"
  fi
  report_exposure "$RELAY_DIR" "write" "relay dir writable for endpoint files"
else
  note "flatpak Chrome ($FLATPAK_APP) not installed; sandbox override check skipped"
fi

# --- CDP fallback ---------------------------------------------------------------
note ""
note "-- CDP fallback (Chrome remote debugging)"
dap="$FLATPAK_CHROME/DevToolsActivePort"
if [[ -f "$dap" ]]; then
  cdp_port=$(head -1 "$dap")
  if ss -ltn 2>/dev/null | grep -q "127.0.0.1:$cdp_port "; then
    ok "Chrome CDP direct attach available: ws://127.0.0.1:$cdp_port (path in DevToolsActivePort) — usable by chrome-devtools-mcp --wsEndpoint"
  else
    note "DevToolsActivePort says $cdp_port but nothing listens there (Chrome restarted?)"
  fi
else
  note "no DevToolsActivePort (remote debugging off — chrome://inspect/#remote-debugging enables it)"
fi

note ""
note "-- auto-repair timer"
if command -v systemctl >/dev/null 2>&1 && systemctl --user is-active omp-browser-relay-repair.timer >/dev/null 2>&1; then
  ok "systemd user timer omp-browser-relay-repair.timer is active"
else
  note "systemd user timer not active (install with scripts/browser-relay-repair.sh --install-timer)"
fi

note ""
note "-- fallback shims"
for shim in skillshare-cdp-ws-endpoint skillshare-playwright-mcp skillshare-chrome-devtools-mcp; do
  if command -v "$shim" >/dev/null 2>&1; then
    ok "$shim installed ($(command -v "$shim"))"
  else
    note "absent: $shim (bootstrap installs it from scripts/)"
  fi
done

note ""
if [[ "$problems" -eq 0 ]]; then
  note "RESULT: relay path looks healthy."
else
  note "RESULT: $problems problem(s) above. Recovery: see docs/browser-relay.md (runbook)."
fi
exit "$([[ "$problems" -eq 0 ]] && echo 0 || echo 1)"

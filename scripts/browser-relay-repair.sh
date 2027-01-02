#!/usr/bin/env bash
# Keep the omp browser relay working with Flatpak Chrome.
#
# Two failures recur even when Chrome and the omp extension are healthy:
# 1. Flatpak Chrome only sees allowlisted home directories. Tern installs omp
#    under ~/.local/share/tern/omp, which was never allowlisted; when `omp
#    browser-relay sync` rewrites native-host to that path, Chrome's native
#    messaging spawn fails (no native-host process, only stale endpoints).
# 2. The native host runs inside Flatpak's PID namespace, so the endpoint file
#    it writes is named with the namespace PID (`<ns-pid>-<port>`). The harness
#    outside accepts an endpoint only when the filename PID owns the socket, so
#    it reports "omp has no relay endpoint to use" even while the relay serves.
#
# This script is idempotent and safe to run repeatedly. It never kills Chrome
# or the native host and never touches open tabs:
# - adds the omp install directory (read-only) and the relay directory to
#   Flatpak Chrome's user override, for future Chrome launches;
# - hardlinks the active omp binary into ~/.omp/browser-relay/ (already visible
#   inside Chrome's sandbox) and points native-host at that launcher, so the
#   currently running Chrome works without a restart;
# - republishes each live native host's endpoint with its host PID and prunes
#   stale or namespace-PID endpoint files.
#
# Usage: browser-relay-repair.sh [--quiet] [--dry-run]
#        browser-relay-repair.sh --install-timer | --uninstall-timer
set -euo pipefail

RELAY_DIR="${OMP_BROWSER_RELAY_DIR:-$HOME/.omp/browser-relay}"
ENDPOINTS_DIR="${OMP_BROWSER_RELAY_ENDPOINTS:-$RELAY_DIR/endpoints}"
FLATPAK_APP="${OMP_BROWSER_RELAY_FLATPAK_APP:-com.google.Chrome}"
WRAPPER="$RELAY_DIR/native-host"
LAUNCHER="$RELAY_DIR/omp"

QUIET=0
DRY=0
ACTION="repair"

usage() {
  cat <<'EOF'
Usage: browser-relay-repair.sh [--quiet] [--dry-run]
       browser-relay-repair.sh --install-timer | --uninstall-timer

Repairs the omp browser relay for Flatpak Chrome:
  - exposes the omp install root read-only and the relay dir to Flatpak Chrome
    (applies on the next full Chrome restart);
  - keeps a hardlink of the active omp binary at ~/.omp/browser-relay/omp and
    points ~/.omp/browser-relay/native-host at it (works in a running Chrome
    without a restart);
  - republishes live native-host endpoints with the host PID and prunes stale
    or Flatpak-namespace-PID endpoint files.

--quiet           print nothing on a no-op; exit 0 when no native host is up
                  (used by the systemd timer)
--dry-run         print what would change and change nothing
--install-timer   install and enable the user systemd timer (30s interval)
--uninstall-timer disable and remove the user systemd timer
EOF
}

while (($#)); do
  case "$1" in
    --quiet) QUIET=1; shift ;;
    --dry-run) DRY=1; shift ;;
    --install-timer) ACTION="install-timer"; shift ;;
    --uninstall-timer) ACTION="uninstall-timer"; shift ;;
    --help|-h) usage; exit 0 ;;
    *) printf 'Unknown option: %s\n' "$1" >&2; usage >&2; exit 64 ;;
  esac
done

say() { ((QUIET)) || printf '%s\n' "$*"; }
note() { printf '%s\n' "$*"; }
die() { printf 'browser-relay-repair: %s\n' "$*" >&2; exit 1; }

# --- systemd user timer ------------------------------------------------------
timer_unit_dir() {
  printf '%s/systemd/user' "${XDG_CONFIG_HOME:-$HOME/.config}"
}

install_timer() {
  local dir service timer self runner
  dir="$(timer_unit_dir)"
  service="$dir/omp-browser-relay-repair.service"
  timer="$dir/omp-browser-relay-repair.timer"
  if command -v skillshare-browser-relay-repair >/dev/null 2>&1; then
    runner="$(command -v skillshare-browser-relay-repair)"
  else
    runner="$(readlink -f "$0")"
  fi
  if ((DRY)); then
    say "Would install $service and $timer (ExecStart=$runner --quiet)"
    return 0
  fi
  if ! command -v systemctl >/dev/null 2>&1 || ! systemctl --user show-environment >/dev/null 2>&1; then
    die "systemd user manager is not available; run browser-relay-repair.sh from a session with systemctl --user"
  fi
  mkdir -p "$dir"
  cat > "$service" <<EOF
[Unit]
Description=Repair the omp browser relay endpoint (Flatpak Chrome)

[Service]
Type=oneshot
ExecStart=$runner --quiet
EOF
  cat > "$timer" <<'EOF'
[Unit]
Description=Periodically repair the omp browser relay endpoint

[Timer]
OnActiveSec=10s
OnUnitActiveSec=30s
AccuracySec=5s
Unit=omp-browser-relay-repair.service

[Install]
WantedBy=timers.target
EOF
  systemctl --user daemon-reload
  systemctl --user enable --now omp-browser-relay-repair.timer >/dev/null
  note "Installed and started omp-browser-relay-repair.timer (every 30s)."
}

uninstall_timer() {
  local dir service timer
  dir="$(timer_unit_dir)"
  service="$dir/omp-browser-relay-repair.service"
  timer="$dir/omp-browser-relay-repair.timer"
  if ((DRY)); then
    say "Would disable and remove $service and $timer"
    return 0
  fi
  if command -v systemctl >/dev/null 2>&1; then
    systemctl --user disable --now omp-browser-relay-repair.timer >/dev/null 2>&1 || true
  fi
  rm -f "$service" "$timer"
  if command -v systemctl >/dev/null 2>&1; then
    systemctl --user daemon-reload >/dev/null 2>&1 || true
  fi
  note "Removed omp-browser-relay-repair.timer."
}

if [[ "$ACTION" == "install-timer" ]]; then
  install_timer
  exit 0
elif [[ "$ACTION" == "uninstall-timer" ]]; then
  uninstall_timer
  exit 0
fi

# --- helpers -----------------------------------------------------------------
shq() {
  printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"
}

wrapper_exec() {
  local file="$1"
  [[ -f "$file" ]] || return 0
  sed -n "s/^exec '\\([^']*\\)'.*/\\1/p; s/^exec \"\\([^\"]*\\)\".*/\\1/p" "$file" | head -1
}

extension_version() {
  local manifest="$RELAY_DIR/extension/manifest.json"
  [[ -f "$manifest" ]] || return 0
  if command -v jq >/dev/null 2>&1; then
    jq -r '.version_name // empty' "$manifest" 2>/dev/null || true
  elif command -v python3 >/dev/null 2>&1; then
    python3 - "$manifest" <<'PY' 2>/dev/null || true
import json, sys
try:
    print(json.load(open(sys.argv[1])).get("version_name") or "")
except Exception:
    pass
PY
  fi
}

# A wrapper exec path must resolve to an executable visible in the Flatpak
# Chrome sandbox. Prefer the candidate matching the extension's version_name;
# fall back to the first executable candidate.
choose_omp_bin() {
  local ext_version="$1" cand version chosen resolved
  local -a candidates=()
  [[ -n "${OMP_BROWSER_RELAY_OMP_BIN:-}" ]] && candidates+=("$OMP_BROWSER_RELAY_OMP_BIN")
  local current_exec
  current_exec="$(wrapper_exec "$WRAPPER")"
  [[ -n "$current_exec" ]] && candidates+=("$current_exec")
  local path_omp
  path_omp="$(command -v omp 2>/dev/null || true)"
  [[ -n "$path_omp" ]] && candidates+=("$path_omp")
  [[ -x "$HOME/.local/share/tern/omp/bin/omp" ]] && candidates+=("$HOME/.local/share/tern/omp/bin/omp")

  local -a executable=()
  for cand in "${candidates[@]}"; do
    [[ -n "$cand" && -x "$cand" ]] && executable+=("$cand")
  done
  ((${#executable[@]} > 0)) || return 1

  chosen=""
  if [[ -n "$ext_version" ]]; then
    for cand in "${executable[@]}"; do
      version="$("$cand" --version 2>/dev/null | head -1 || true)"
      if [[ "$version" == "omp/$ext_version" ]]; then
        chosen="$cand"
        break
      fi
    done
  fi
  [[ -z "$chosen" ]] && chosen="${executable[0]}"
  resolved="$(readlink -f "$chosen")"
  printf '%s\t%s\n' "$chosen" "$resolved"
}

flatpak_fs_entries() {
  command -v flatpak >/dev/null 2>&1 || return 0
  flatpak info "$FLATPAK_APP" >/dev/null 2>&1 || return 0
  local line
  line="$(flatpak info --show-permissions "$FLATPAK_APP" 2>/dev/null | grep '^filesystems=' | head -1 || true)"
  [[ -n "$line" ]] || return 0
  local entry
  IFS=';' read -ra entries <<< "${line#filesystems=}"
  for entry in "${entries[@]}"; do
    printf '%s\n' "$entry"
  done
}

# is_exposed DIR [write]: is DIR (or a parent) in Flatpak Chrome's filesystem
# permissions? With "write", read-only entries do not count.
is_exposed() {
  local dir="$1" kind="${2:-}" entry base
  local entries=()
  while IFS= read -r entry; do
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
  done < <(flatpak_fs_entries)
  return 1
}

ensure_flatpak_override() {
  local dir="$1" kind="${2:-}" suffix="$3"
  local flatpak_available=0
  if command -v flatpak >/dev/null 2>&1 && flatpak info "$FLATPAK_APP" >/dev/null 2>&1; then
    flatpak_available=1
  fi
  ((flatpak_available)) || return 0
  if is_exposed "$dir" "$kind"; then
    return 0
  fi
  if ((DRY)); then
    say "Would add Flatpak override for $FLATPAK_APP: --filesystem=$dir$suffix"
    return 0
  fi
  flatpak override --user "--filesystem=$dir$suffix" "$FLATPAK_APP"
  say "Added Flatpak override for $FLATPAK_APP: --filesystem=$dir$suffix (applies on the next full Chrome restart)"
}

atomic_write() {
  local file="$1" content="$2" mode="$3" label="$4"
  if [[ -f "$file" ]] && printf '%s' "$content" | cmp -s - "$file"; then
    return 0
  fi
  if ((DRY)); then
    say "Would update $label: $file"
    return 0
  fi
  mkdir -p "$(dirname "$file")"
  local tmp="$file.tmp.$$"
  printf '%s' "$content" > "$tmp"
  chmod "$mode" "$tmp"
  mv -f "$tmp" "$file"
  say "Updated $label: $file"
}

# --- repair ------------------------------------------------------------------
# Discover live native hosts first: a quiet timer tick on a machine without omp
# or Chrome must exit 0 before trying to resolve an omp binary.
declare -a LIVE=()
host_pids="$(pgrep -f 'omp browser-relay native-host' 2>/dev/null || true)"
for pid in $host_pids; do
  [[ -r "/proc/$pid/cmdline" ]] || continue
  grep -aq 'browser-relay' "/proc/$pid/cmdline" || continue
  ports="$(ss -ltnp 2>/dev/null | grep -F "pid=$pid," | grep -oE '127\.0\.0\.1:[0-9]+' | cut -d: -f2 | sort -u || true)"
  for port in $ports; do
    LIVE+=("$pid:$port")
  done
done

EXT_VERSION="$(extension_version)"
HAVE_OMP=1
if OMP_CHOICE="$(choose_omp_bin "$EXT_VERSION")"; then
  IFS=$'\t' read -r CHOSEN_BIN RESOLVED_BIN <<< "$OMP_CHOICE"
else
  HAVE_OMP=0
fi

if ((HAVE_OMP == 0)) && ((${#LIVE[@]} == 0)); then
  if ((QUIET)); then
    exit 0
  fi
  printf 'browser-relay-repair: no executable omp binary found (looked at OMP_BROWSER_RELAY_OMP_BIN, %s, PATH, %s/.local/share/tern/omp/bin/omp) and no live native host; nothing to repair.\n' "$WRAPPER" "$HOME" >&2
  exit 4
fi

((DRY)) || mkdir -p "$RELAY_DIR"

if ((HAVE_OMP)); then
  # 1. Flatpak visibility for future launches: the Tern install root (bin/omp is
  # a symlink into versions/) and the relay dir the native host writes endpoints to.
  if [[ -d "$HOME/.local/share/tern/omp" ]]; then
    ensure_flatpak_override "$HOME/.local/share/tern/omp" "" ":ro"
  fi
  case "$RESOLVED_BIN" in
    "$HOME"/.local/share/tern/omp/*) : ;;
    "$HOME"/*)
      bin_dir="$(dirname "$RESOLVED_BIN")"
      [[ "$bin_dir" == "$RELAY_DIR" ]] || ensure_flatpak_override "$bin_dir" "" ":ro"
      ;;
  esac
  ensure_flatpak_override "$RELAY_DIR" "write" ""

  # 2. Sandbox-visible launcher + wrapper, so a running Chrome works now without
  # needing the override to take effect first.
  if [[ ! -e "$LAUNCHER" || ! "$LAUNCHER" -ef "$RESOLVED_BIN" ]]; then
    if ((DRY)); then
      say "Would link $LAUNCHER -> $RESOLVED_BIN"
    else
      tmp_link="$RELAY_DIR/.omp-link.$$"
      rm -f "$tmp_link"
      if ! ln "$RESOLVED_BIN" "$tmp_link" 2>/dev/null; then
        cp -f "$RESOLVED_BIN" "$tmp_link"
      fi
      mv -f "$tmp_link" "$LAUNCHER"
      say "Linked $LAUNCHER -> $RESOLVED_BIN"
    fi
  fi

  WRAPPER_CONTENT="#!/bin/sh
export PI_CONFIG_DIR='.omp'
exec $(shq "$LAUNCHER") 'browser-relay' 'native-host'
"
  atomic_write "$WRAPPER" "$WRAPPER_CONTENT" 0700 "native-host wrapper"
else
  say "No executable omp binary found; skipping launcher/override repair (endpoint repair still runs)."
fi

# 3. Endpoint repair: publish host-PID endpoint files and prune stale ones
# (including Flatpak namespace-PID names the native host writes).
[[ -d "$ENDPOINTS_DIR" ]] || { ((DRY)) || mkdir -p "$ENDPOINTS_DIR"; }

for pair in "${LIVE[@]}"; do
  pid="${pair%%:*}"
  port="${pair##*:}"
  file="$ENDPOINTS_DIR/$pid-$port"
  expected="$pid-$port"
  if [[ ! -f "$file" || "$(cat "$file" 2>/dev/null || true)" != "$expected" ]]; then
    if ((DRY)); then
      say "Would publish endpoint $file"
    else
      tmp_ep="$ENDPOINTS_DIR/.$pid-$port.tmp.$$"
      printf '%s' "$expected" > "$tmp_ep"
      chmod 0644 "$tmp_ep"
      mv -f "$tmp_ep" "$file"
      say "Published endpoint $file"
    fi
  fi
done

if [[ -d "$ENDPOINTS_DIR" ]]; then
  shopt -s nullglob
  for file in "$ENDPOINTS_DIR"/*; do
    name="$(basename "$file")"
    [[ "$name" =~ ^([0-9]+)-([0-9]+)$ ]] || continue
    epid="${BASH_REMATCH[1]}"
    eport="${BASH_REMATCH[2]}"
    keep=0
    for pair in "${LIVE[@]}"; do
      if [[ "$pair" == "$epid:$eport" ]]; then
        keep=1
        break
      fi
    done
    if ((keep == 0)); then
      if ((DRY)); then
        say "Would prune stale endpoint $file"
      else
        rm -f "$file"
        say "Pruned stale endpoint $name"
      fi
    fi
  done
  shopt -u nullglob
fi

if ((${#LIVE[@]} == 0)); then
  if ((QUIET)); then
    exit 0
  fi
  note "No live omp browser relay native host yet. Open Chrome with the omp extension loaded (or reload the extension at chrome://extensions); its keepalive starts the host within ~30s, then run this script again (the timer does it automatically when installed)."
  exit 4
fi

say "Relay healthy: ${#LIVE[@]} live native host endpoint(s) in $ENDPOINTS_DIR"

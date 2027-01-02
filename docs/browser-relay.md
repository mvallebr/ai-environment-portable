# omp browser relay — runbook

How omp drives your real Chrome: the **omp extension** (unpacked, in the active
Chrome profile) ⇄ **native host** (`omp browser-relay native-host`, launched by
Chrome) ⇄ local HTTP relay on an **ephemeral port**. Sessions find the port by
endpoint discovery in `~/.omp/browser-relay/endpoints/<pid>-<port>`.

## Symptoms

```
Nothing serves the omp browser relay at http://127.0.0.1:<port>:
Chrome is not running with the omp extension.
```

…while Chrome is open, the extension is loaded, and everything looks right.

## Root causes (confirmed 2026-12-12 and 2027-01-02, Chrome flatpak)

1. **Stale `browser.relayUrl` pin.** If `browser.relayUrl` is set in
   `~/.omp/agent/config.yml`, it *overrides endpoint discovery* (its own docs:
   "Override local browser relay discovery"). Relay ports are ephemeral, so a
   pinned port dies at the next native-host restart and every session fails
   against the dead port. **Never pin `relayUrl` for a local relay** — it exists
   for forwarded/remote relays. Remove the line (keep a backup) and let
   discovery work.
2. **The native-host launcher points outside the Flatpak Chrome sandbox.**
   Flatpak Chrome only sees allowlisted home directories. Its user override
   here exposes `~/.omp/run`, `~/.bun:ro` and `~/.omp/browser-relay` — not
   `~/.local/share/tern/omp`. Tern installs omp under `~/.local/share/tern/omp`
   and `omp browser-relay sync` writes
   `exec '/home/<user>/.local/share/tern/omp/bin/omp' browser-relay native-host`
   into `~/.omp/browser-relay/native-host`. Inside the sandbox that path does not
   exist, so Chrome's `connectNative` fails immediately (NO native-host process,
   only the old endpoint file left behind). Reloading the extension or opening
   another Chrome window cannot fix it; a full Chrome quit/reopen also does not
   help until the Flatpak override includes the omp install root.
   `scripts/browser-relay-repair.sh` fixes both: it adds the Tern root read-only
   to the Flatpak override (effective on the next full Chrome restart) and, for
   the currently running Chrome, hardlinks the active omp binary into
   `~/.omp/browser-relay/omp` (already visible rw inside the sandbox) and points
   the `native-host` wrapper at that launcher.
3. **Endpoint named with the Flatpak namespace pid (or a pre-exec pid).** A
   Flatpak Chrome native host runs inside Chrome's PID namespace and writes its
   own `getpid()` into the endpoint filename: `endpoints/<ns-pid>-<port>`. The
   harness outside accepts an endpoint only when the pid named in the file owns
   the listening socket, so it reports "omp has no relay endpoint to use" even
   while the relay serves. An omp self-update can similarly leave the pre-exec
   pid. Every native-host restart (Chrome restart, extension reload, omp
   update) publishes a fresh namespace-pid file that the harness ignores until
   it is republished with the host pid. `scripts/browser-relay-repair.sh` does
   that (and prunes the namespace-pid files); the 30s systemd timer keeps it
   repaired automatically.
4. **Dead endpoint files accumulate** (one per historical native host). Harmless
   once the live file matches the socket owner; deleted by the repair/connect
   script when both pid and port are gone.

Not causes (verified): wrong profile (extension is in the *active* profile —
check with the doctor), version skew (installs.json == binary == extension
`version_name`), MV3 service-worker sleep (the relay answers `/json/list`
whenever the native host is up; a sleeping worker only delays the *first*
connect, Chrome relaunches the host on demand), and extension reload itself
(a reloaded extension with a visible launcher spawns the native host on its
keepalive, within ~30s).

## Diagnose (one command, read-only)

```sh
scripts/browser-relay-doctor.sh
```

Reports: config pin liveness, native-host pid/port/pages, endpoint-file
ownership, extension ID in the active profile vs `allowed_origins` in both
NMH manifests (flatpak + host), whether the native-host exec path is executable
inside the running Flatpak Chrome sandbox, whether the Flatpak override exposes
the omp install root for future launches, the repair timer state, and CDP
fallback availability. Metadata only.

## Recover (≤3 steps, in order — stop when fixed)

1. **Repair the Flatpak path (primary fix):** run
   `scripts/browser-relay-repair.sh` (or the installed
   `skillshare-browser-relay-repair` shim). It is idempotent: ensures the
   Flatpak override for the omp install root and the relay dir, keeps a
   sandbox-visible hardlink at `~/.omp/browser-relay/omp`, points the native-host
   wrapper at it, republishes live host endpoints with the host pid and prunes
   stale/namespace-pid files. It never kills Chrome, never kills the native host
   and never touches tabs. If no host is running yet, open Chrome / reload the
   extension once; the extension retries `connectNative` on its keepalive (≤30s)
   and the next repair (or timer tick) publishes the endpoint.
2. **Unpin:** if the doctor flags a dead `browser.relayUrl`, remove that line
   from `~/.omp/agent/config.yml` (backup first:
   `cp config.yml config.yml.bak-browser-relay-$(date +%F)`).
3. **Full Chrome restart (optional, for the override):** a Flatpak permission
   change only applies to a new Chrome process. The running Chrome already works
   through the visible launcher from step 1; fully quit Chrome (including PWA
   windows and background processes; closing a window is not enough) and reopen
   it once if you want future `omp browser-relay sync` writes of the Tern path
   to work without the repair script. Do not kill other profiles/PWAs without
   the owner's approval.

Endpoint-only fallback: `scripts/browser-relay-connect.sh` still republishes the
endpoint for an already live native host without touching anything else.

## Auto-recovery (systemd user timer)

`scripts/browser-relay-repair.sh --install-timer` installs and starts
`~/.config/systemd/user/omp-browser-relay-repair.service` + `.timer` (every
30s; `--uninstall-timer` removes them). The timer runs the repair shim with
`--quiet`: it exits 0 silently when Chrome is closed or everything is healthy,
and repairs the wrapper/launcher, Flatpak override and endpoint files when they
drift (omp update rewriting `native-host`, native-host restart writing a
Flatpak namespace-pid endpoint, stale files). `bootstrap.sh --profile personal
--apply` installs the shim and the timer when a systemd user manager is
available.

## Tern sessions

The manager `omp` runs inside Tern, but its browser tool still uses the **omp
browser relay**, not Tern's own PiP browser. Tern is a terminal host here; it
does not provide the user's signed-in Chrome profile. Keep `browser.relay: true`
and do not pin `browser.relayUrl`.

The setup can install the recovery commands on PATH:

```sh
bootstrap.sh   # personal profile; installs the shims and the repair timer
skillshare-browser-relay-doctor    # read-only diagnosis
skillshare-browser-relay-repair    # Flatpak path + launcher + endpoint repair
skillshare-browser-relay-connect   # republish the live endpoint only
```

Run the doctor first; if it reports a live native host but no endpoint file
owned by that pid, run the connect shim. No omp or Chrome restart is needed.
Then verify from the same Tern pane with
`browser.targets({ app: "relay" })`. A single probe tab opened with
`browser.open({ ..., app: "relay" })` and closed is sufficient; do not navigate a
tab the user owns.

Verified 2026-12-30 on this setup: Chrome was open in the flatpak profile, the
native host was pid `783704` on port `42453`, all published endpoint files
were stale, and the harness reported no relay endpoint. Running the connect
shim republished `783704-42453`; after that `browser.targets({app:"relay"})`
listed 9 tabs and a new `example.com` relay tab opened and closed successfully.

Verified 2027-01-02 (omp 19.9.2, Flatpak Chrome started 2026-12-30): the
outage combined root causes 2 and 3. The `native-host` wrapper had been rewritten
to the Tern omp path at 2026-12-30 22:19 (after Tern omp 19.9.1 appeared), and
the extension files were refreshed on 2027-01-01 21:11 while Chrome kept the old
process (its main pid was still the 2026-12-30 one, so the reported Chrome
restart had not actually quit it). No native-host process could spawn; the only
endpoint file was from the dead pid. `browser-relay-repair.sh` added the Flatpak
override, hardlinked `omp` into `~/.omp/browser-relay/` and rewrote the wrapper;
Chrome's keepalive spawned the host within 12s, and the repair published the
host-pid endpoint after confirming the harness rejects the namespace-pid name.
The timer was then installed and tested: rewriting the wrapper back to the Tern
path plus planting namespace-pid/dead endpoint files was repaired within one
tick (wrapper restored, stale files pruned, live endpoint kept, relay healthy);
a fresh Flatpak sandbox instance ran `~/.local/share/tern/omp/bin/omp --version`
through the added override; `browser.targets({app:"relay"})` listed the open
tabs and a probe tab opened on `example.com` and closed. Limits: the running
Chrome process still predates the override (a full quit/reopen is owner-only and
was not done), and a live native-host kill was not performed because another
worker was using the relay; the namespace-pid rejection and republish were
verified directly.

### Tab groups, not bookmarks

The omp extension cannot create Chrome bookmarks: its manifest has no
`bookmarks` permission and `background.js` makes no `chrome.bookmarks` calls.
It **does** group relay tabs: `groupRelayTabs` calls `chrome.tabs.group` and
`chrome.tabGroups.update`; the group title comes from the relay request and is
often `omp`. An `omp` tab group is therefore expected relay behavior, not a
bookmark bar bug. Do not use the bookmark manager for it.

To remove the group in Chrome:

- **Keep the tabs:** right-click the group's colored header/label and choose
  **Ungroup** (or remove each tab with **Remove from group**). The tabs stay open.
- **Close the tabs:** right-click the group header and choose **Close group**.
  This closes every tab in that group, so use it only when the omp tabs are
  disposable/test tabs; do not close personal tabs.
- Removing a single tab from the group: right-click the tab and choose
  **Remove from group**.

No Chrome restart is needed. The group itself is a temporary tab grouping;
it is not stored in the bookmark profile. The bookmark backup remains available
at the documented location, but this investigation made no bookmark change.

## Fallback: direct CDP attach (no extension)

With remote debugging on (`chrome://inspect/#remote-debugging` → Allow), Chrome
listens on `127.0.0.1:9222` and writes the websocket path to
`DevToolsActivePort` in the profile dir (Chrome ≥136 removed the HTTP
`/json/version` discovery endpoints, so tools must use the ws endpoint).
`chrome-devtools-mcp --wsEndpoint ws://127.0.0.1:9222/devtools/browser/<uuid>`
attaches to the real profile — the browser-server equivalent of the relay, and
the same mechanism Kiro Crew uses. Use it if the relay stays broken.

## Don't

- Don't `omp browser-relay install` on a hunch — it claims success even when the
  failure is client-side (pin/discovery/sandbox), and re-registers manifests.
- Don't delete endpoint files by hand while a session is mid-call; run the
  repair (or connect) script instead.
- Don't pin `browser.relayUrl` to the current port "to make it work" — that is
  exactly how the recurring failure starts.
- Don't kill or quit the user's Chrome/PWAs to "restart" the relay; the repair
  script works in the running Chrome. A full quit/reopen is only for applying a
  new Flatpak permission, and needs owner approval.

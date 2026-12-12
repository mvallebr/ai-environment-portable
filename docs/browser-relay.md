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

## Root causes (confirmed 2026-12-12, omp 19.5.1, Chrome flatpak)

1. **Stale `browser.relayUrl` pin (main cause).** If `browser.relayUrl` is set in
   `~/.omp/agent/config.yml`, it *overrides endpoint discovery* (its own docs:
   "Override local browser relay discovery"). Relay ports are ephemeral, so a
   pinned port dies at the next native-host restart and every session fails
   against the dead port. **Never pin `relayUrl` for a local relay** — it exists
   for forwarded/remote relays. Remove the line (keep a backup) and let
   discovery work.
2. **Endpoint file published with the pre-exec pid.** After an omp self-update
   the native host re-execs; `endpoints/<pid>-<port>` keeps the old pid, and the
   harness only accepts an endpoint whose named pid owns the listening socket.
   Fix locally: `scripts/browser-relay-connect.sh` republishes the endpoint from
   the live process and prunes dead files.
3. **Dead endpoint files accumulate** (one per historical native host). Harmless
   once the live file matches the socket owner; deleted by the connect script
   when both pid and port are gone.

Not causes (verified): wrong profile (extension is in the *active* profile —
check with the doctor), version skew (installs.json == binary == extension
`version_name`), MV3 service-worker sleep (the relay answers `/json/list`
whenever the native host is up; a sleeping worker only delays the *first*
connect, Chrome relaunches the host on demand).

## Diagnose (one command, read-only)

```sh
scripts/browser-relay-doctor.sh
```

Reports: config pin liveness, native-host pid/port/pages, endpoint-file
ownership, extension ID in the active profile vs `allowed_origins` in both
NMH manifests (flatpak + host), and CDP fallback availability. Metadata only.

## Recover (≤3 steps, in order — stop when fixed)

1. **Unpin:** if the doctor flags a dead `browser.relayUrl`, remove that line
   from `~/.omp/agent/config.yml` (backup first:
   `cp config.yml config.yml.bak-browser-relay-$(date +%F)`).
2. **Republish endpoint:** `scripts/browser-relay-connect.sh` — rewrites the
   endpoint file from the live native host and prunes dead ones. No restart of
   omp or Chrome needed; running sessions pick discovery up per call.
3. **Wake the host:** if the doctor says no native host / no listening port,
   open Chrome, click the omp toolbar icon (or reload the extension at
   `chrome://extensions`), then re-run step 2.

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
  failure is client-side (pin/discovery), and re-registers manifests.
- Don't delete endpoint files by hand while a session is mid-call; run the
  connect script instead.
- Don't pin `browser.relayUrl` to the current port "to make it work" — that is
  exactly how the recurring failure starts.

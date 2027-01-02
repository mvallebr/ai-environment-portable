---
name: chrome-control
description: Drive a real Chrome from any harness - the user's own signed-in browser through the OMP browser relay, or a headless Chromium through the chrome-devtools MCP server. Use for browser automation, scraping with the user's session, screenshots, page checks, or when a site needs a logged-in account.
---

# Chrome control

Two independent connections. Pick by what the task needs.

| Need | Connection | How |
| --- | --- | --- |
| The user's own signed-in browser, real tabs, real profile | OMP browser relay | The `omp` extension plus its native host; the harness attaches with `browser.open({app:"relay"})` |
| A throwaway browser, no personal session | Headless Chromium | `browser.open({app:"auto"})` in OMP, or the `chrome-devtools` MCP server in every other harness |

## The user's own Chrome (relay)

The chain is: extension in the Chrome profile -> native messaging host -> relay daemon -> harness.

Repair-first check (safe to repeat; never kills Chrome or touches tabs):

```sh
bash scripts/browser-relay-repair.sh   # sandbox launcher + override + endpoint repair
scripts/browser-relay-doctor.sh        # read-only diagnosis (exit 0 = healthy)
```

Then confirm the harness sees the tabs:

```js
await browser.targets({ app: "relay" })
```

Reload the extension at `chrome://extensions` (the `omp` card -> reload icon) only when the doctor reports the native host is not running after the repair. Do not start with `omp browser-relay install --no-chrome`: it only re-registers the native-messaging manifests, does not fix the Flatpak sandbox path or the endpoint pid, and can overwrite the launcher registration. Run it only when the doctor reports the native-messaging manifest itself is missing, then re-run the repair script.

Machine facts that decide whether this works:

- The extension lives in the **profile directory of the Chrome that actually runs**. A flatpak Chrome uses `~/.var/app/com.google.Chrome/config/google-chrome`; a system Chrome uses `~/.config/google-chrome`. The native host must be registered in the same profile (`.../NativeMessagingHosts/sh.omp.browser.json`).
- The extension id must match the `allowed_origins` entry of the native host file. The id comes from the unpacked extension path, so keep the extension in `~/.omp/browser-relay/extension`.
- `browser.relay: true` in the OMP config makes the relay the default browser for the harness. `PI_BROWSER_RELAY=0` forces the managed browser for one run.

Rules: it is the user's real browser, so never navigate a borrowed tab without authorization, and prefer a new tab (`browser.open({name, url})` without `target`) over taking over a tab they are using.

### When the harness says "no relay endpoint"

Two Flatpak Chrome failure modes produce this message:

- **No native-host process at all.** Flatpak Chrome only sees allowlisted home
  directories. Tern installs omp under `~/.local/share/tern/omp`; when `omp
  browser-relay sync` writes that path into `~/.omp/browser-relay/native-host`,
  Chrome cannot exec it inside the sandbox. Reloading the extension or
  reopening a Chrome window does not fix this, and the endpoint stays stale.
- **Endpoint named with the wrong pid.** A Flatpak Chrome native host runs in
  Chrome's PID namespace and writes its namespace pid (`<ns-pid>-<port>`) into
  `~/.omp/browser-relay/endpoints/`; after a self-reexec it can also keep a
  pre-exec pid. The harness accepts an endpoint only when the pid named in the
  file owns the listening socket, so it reports "omp has no relay endpoint to
  use" and lists no tab even though the relay is serving.

Repair both (idempotent; never kills Chrome or touches tabs):

```sh
bash scripts/browser-relay-repair.sh
```

It adds the omp install root read-only to the Flatpak Chrome override (for the
next full Chrome restart), hardlinks the active omp binary into
`~/.omp/browser-relay/omp` and points `native-host` at it so the running Chrome
works without a restart, republishes each live host's `<host-pid>-<port>`
endpoint and prunes stale/namespace-pid files. `--install-timer` installs a 30s
systemd user timer that keeps doing this after omp updates or native-host
restarts; run `scripts/browser-relay-doctor.sh` first for a read-only diagnosis.

Then check with `browser.targets({ app: "relay" })`. If you only need to
republish an endpoint for an already live host, `scripts/browser-relay-connect.sh`
still does that alone.

The other escape hatch is the `browser.relayUrl` setting, which points the harness straight at a relay URL. Use it for a relay forwarded from another machine; on the local machine the port changes every time Chrome restarts, so the helper is the better route.

## Headless Chromium

In OMP:

```js
const tab = await browser.open({ name: "probe", url: "https://example.com", app: "auto" })
```

In any other harness, the `chrome-devtools` MCP server (from the shared `mcp.yaml`) does the same job. It is launched through the `skillshare-chrome-devtools-mcp` shim, which finds a Chrome binary on the machine (system package, Puppeteer or Playwright download) and keeps the machine-specific path out of the shared source.

Set `CHROME_BROWSER_URL` to attach the MCP server to a Chrome that is already running with a debugging port instead of launching its own.

## Chrome with a debugging port (CDP)

Useful for scripted control of a browser the harness did not launch:

```sh
google-chrome --remote-debugging-port=9222 --user-data-dir=/tmp/chrome-cdp
curl -fsS http://127.0.0.1:9222/json/version
```

Attach from OMP with `browser.open({app: "http://127.0.0.1:9222"})`.

Two limits worth knowing:

- Chrome 136 and newer ignore `--remote-debugging-port` for the **default** user data directory. Use a separate `--user-data-dir`, which means a separate profile without the user's logged-in sessions.
- A flatpak Chrome binds the port inside the sandbox; check it from the host with `curl http://127.0.0.1:9222/json/version`. A 404 on `/json/version` means the port is open but the DevTools endpoint is not serving.

## When a page misbehaves

A page that fingerprints automation, blocks WebGL, or refuses a headless engine is better driven in the user's own Chrome through the relay: the session, the extensions and the profile are real.

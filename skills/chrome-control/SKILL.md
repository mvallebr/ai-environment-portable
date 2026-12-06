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

Check it before using it:

```sh
omp browser-relay install --no-chrome   # re-register the native host
```

Then reload the extension in that Chrome profile (`chrome://extensions` -> the `omp` card -> reload icon) and confirm the harness sees the tabs:

```js
await browser.targets({ app: "relay" })
```

Machine facts that decide whether this works:

- The extension lives in the **profile directory of the Chrome that actually runs**. A flatpak Chrome uses `~/.var/app/com.google.Chrome/config/google-chrome`; a system Chrome uses `~/.config/google-chrome`. The native host must be registered in the same profile (`.../NativeMessagingHosts/sh.omp.browser.json`).
- The extension id must match the `allowed_origins` entry of the native host file. The id comes from the unpacked extension path, so keep the extension in `~/.omp/browser-relay/extension`.
- `browser.relay: true` in the OMP config makes the relay the default browser for the harness. `PI_BROWSER_RELAY=0` forces the managed browser for one run.

Rules: it is the user's real browser, so never navigate a borrowed tab without authorization, and prefer a new tab (`browser.open({name, url})` without `target`) over taking over a tab they are using.

### When the harness says "no relay endpoint"

The relay server is the extension's native host process. After an omp update that process re-execs itself, so the endpoint file it publishes in `~/.omp/browser-relay/endpoints/` keeps the pre-exec pid while the listening socket already belongs to the new pid. The harness accepts an endpoint only when the pid named in the file owns that socket, so it reports "omp has no relay endpoint to use" and lists no tab even though the relay is serving.

Republish it from the live process:

```sh
bash scripts/browser-relay-connect.sh
```

It writes the correct `<pid>-<port>` file and prunes the dead ones. It touches only that endpoint cache: it never navigates a tab and never changes a harness configuration. Then check with `browser.targets({ app: "relay" })`.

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

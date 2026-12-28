# Portable AI environment — Skillshare

This is the **personal** Git source for non-sensitive shared AI resources. It is not a backup of harness state, credentials, sessions, or corporate data.

## State

- Git remote: `https://github.com/mvallebr/ai-environment-portable` (public, default branch `master`). It carries only reviewed, non-sensitive resources.
- Skillshare CLI is managed outside the repository; bootstrap installs the official current release when absent and never silently upgrades an installed CLI.
- Gist entry point (public): https://gist.github.com/mvallebr/17d02c0bc02b241f8f38c4d59c4a0364 — "AI Environment Bootstrap — Skillshare", source of truth `gist/AI-Environment-Bootstrap-Skillshare.md`. Raw snapshot of the published revision: `https://gist.githubusercontent.com/mvallebr/17d02c0bc02b241f8f38c4d59c4a0364/raw/d7a9974b0fb0ee0fdd1835a01c6313def166fcb6/AI-Environment-Bootstrap-Skillshare.md`. The Gist page always shows the current revision; the unpinned raw path can lag by a CDN cache.
- The repository's machine-local `config.yaml` is ignored by Git. Skillshare target paths, OAuth state, local server credentials, caches and backups remain local.

## Contents

- `skills/skillshare-admin/`: portable administration workflow, synced as a normal Skillshare skill.
- `skills/review-loop/`: shared review workflow. Its policy selects Kimi K3.2 Flash Eco when the active model is DeepSeek; otherwise it selects DeepSeek V4.1 Flash. Muse Ember 1.1 (OpenCode Go free tier, not covered by the provider's usage allowance) remains the first rate-limit fallback; M4 and GPT-6.3 Astra remain opt-in.
- `skills/review-loop/reviewer-policy.yaml`: default and active-model conditional reviewer selection, loop defaults, and opt-in rules.
- `skills/chrome-control/`: how to drive the user's own Chrome (OMP browser relay) or a headless Chromium, and the limits of each path.
- `mcp.yaml`: the portable MCP connections (MiniMax coding plan and media, funes, Artificial Analysis, Stripe, Wasabi S3, Search Console, Google Ads, chrome-devtools). Secrets are environment references only; the receiving clients are detected per machine.
- `extras/shared-steering/AGENTS.md`: one public, generic steering baseline appended to supported native instruction files without replacing them.
- `extras/omp-agents/`: selected personal OMP reviewer definitions. Bootstrap installs them through Skillshare's documented `extras` mechanism only when OMP is present.
- `optional/omp/minimax-m4-reviewer.md`: opt-in source, not synced by default.
- `scripts/telegram-flatpak.sh` / `optional/omp/org.telegram.desktop.desktop`: launch the Telegram flatpak without the false "Screen Reader mode" (the sandbox always injects `AT_SPI_BUS_ADDRESS`, so Qt reports accessibility active and Telegram enables screen-reader mode on every start — upstream telegramdesktop/tdesktop#30511). Install: symlink `scripts/telegram-flatpak.sh` to `~/.local/bin/telegram` and copy the `.desktop` entry to `~/.local/share/applications/`; it shadows the flatpak export with the same ID.
- `scripts/skillshare-profile.sh`: runs every Skillshare command against this profile with the local credential files loaded.
- `scripts/omp-open-design-setup.sh`: secure local setup for the OpenDesign provider (`COROUTER_API_KEY`); updates both credential files and the Herdr systemd drop-in.
- `scripts/chrome-devtools-mcp.sh` / `scripts/chrome-devtools-mcp.ps1`: resolve a Chrome binary on the machine so the shared MCP source never carries a machine-specific path. Attach-first: when Chrome remote debugging is on, attaches to the running Chrome via the `DevToolsActivePort` websocket (`CHROME_CDP_ATTACH=0` forces its own managed browser; `CHROME_BROWSER_URL` still wins when set).
- `scripts/cdp-ws-endpoint.sh`: print the browser websocket URL from `DevToolsActivePort` (Chrome ≥136 removed HTTP `/json/version` discovery, so ws is the only attach path).
- `scripts/playwright-mcp.sh`: launch Playwright MCP attached to the running Chrome via the same ws endpoint (`PLAYWRIGHT_CDP_ATTACH=0` launches its own browser instead).
    - `playwright` (in `mcp.yaml`): fallback browser MCP next to `chrome-devtools`; both attach to the user's real Chrome profile and need no credentials.
- `scripts/browser-relay-connect.sh`: republish the browser relay endpoint after the extension's native host re-execs (the harness otherwise reports "no relay endpoint").
- `scripts/browser-relay-doctor.sh`: read-only one-command diagnosis of the relay path (config pin, native host, endpoint ownership, extension registration, CDP fallback).
- `docs/browser-relay.md`: relay runbook — root causes, ≤3-step recovery, and why `browser.relayUrl` must never be pinned to a local ephemeral port.
- `docs/portability.md`: supported mechanisms, profile boundaries and known gaps.
- `bootstrap.sh` / `bootstrap.ps1`: explicit, repeatable setup for macOS/Linux and Windows PowerShell.
- `.portable-environment.yaml` and `VERSION-INFO.md`: resource scope and version policy.

## MCP connections and credentials

- The tracked `mcp.yaml` is the Skillshare MCP source (`sources.mcp`). `sync mcp` writes each connection into the clients detected on that machine.
- The receiving list lives in the machine-local `config.yaml` (`mcp.targets`), filled by the bootstrap from the harnesses it detects. A new harness on a new machine is picked up without editing this repository.
- Clients that cannot hold an environment reference (`claude-desktop`, `goose`, `junie`, `lmstudio`, `warp`, `antigravity`) block the whole MCP sync, so the bootstrap never selects them.
- A client whose MCP file is a symlink is skipped: Skillshare only manages regular files. On this machine that is OpenCode, whose `opencode.json` points into a dotfiles repository.
- Credentials live in `~/.config/skillshare/mcp.env` (mode 600, never committed), which `~/.zshrc` and `~/.bashrc` source. Each assignment there must use `export` so child harnesses inherit it. The portable source only names variables.
- Services started by the systemd user manager do not read shell profiles. Mirror the variables as plain `KEY=value` entries in `~/.config/environment.d/99-skillshare-mcp.conf` (mode 600). After changing a credential, refresh the user manager (`systemctl --user import-environment VAR` from a shell that has it, or log out/in or reboot) and restart affected services.
- A systemd service such as `herdr.service` can load the file explicitly with a user drop-in at `~/.config/systemd/user/herdr.service.d/10-skillshare-env.conf` containing `[Service]` and `EnvironmentFile=%h/.config/environment.d/99-skillshare-mcp.conf`, followed by `systemctl --user daemon-reload` and a service restart.
- Local model-provider entries (for example OpenDesign in `~/.omp/agent/models.yml`) reference credentials by environment variable and stay machine-local. `scripts/omp-open-design-setup.sh` prompts for `COROUTER_API_KEY` without echoing it, updates both credential files, installs the Herdr drop-in when `herdr.service` exists, and reloads systemd. Use `--sync-existing` to repair the systemd copy and drop-in from `mcp.env` without retyping the key.

## Quick start on a prepared machine

After cloning the approved personal repository:

```sh
./bootstrap.sh --profile personal          # read-only preview
./bootstrap.sh --profile personal --apply  # install Skillshare if absent, then apply reviewed Skillshare syncs
```

Windows PowerShell:

```powershell
.\bootstrap.ps1 -Profile personal
.\bootstrap.ps1 -Profile personal -Apply
```

No AI harness is installed by these scripts. The profile must be explicit; no personal/corporate inference is attempted. See `docs/portability.md` before using a corporate profile.

## Editing shared policy in a new session

Use this prompt:

> Use `https://github.com/mvallebr/ai-environment-portable` as my personal Skillshare source. Read `skills/skillshare-admin/SKILL.md`; make requested shared changes in the repository, keep shared steering additive, use `skills/review-loop/reviewer-policy.yaml` as the reviewer-selection source (Kimi K3.2 Flash Eco when the active model is DeepSeek; otherwise DeepSeek reviewer), preview syncs, preserve local resources and corporate data, and do not commit or publish unless I approve.

## Why some current local resources are not copied

The existing `collie-walky-talky` skill embeds machine labels, session addresses, and absolute paths into its instructions. Local plugins were not classified as personal versus corporate and may contain local commands or credential references. They remain untouched in their native locations; they are not copied here. Skillshare's merge mode and previews preserve unrelated target resources.

The current OMP `image-worker` definition contains a machine-specific output directory and a MiniMax MCP tool dependency; it is excluded. The optional M4 reviewer is retained as an opt-in source, not made active by bootstrap.

## External publishing

The owner approved publication on 2026-12-06: the public repository above and public Gist at the link above. Both are readable by anyone; neither may carry secrets, corporate content, native memory, sessions, or transcripts. Keep the Gist a stable entry point: after reviewing and committing repository changes, update the existing file with `gh api --method PATCH gists/17d02c0bc02b241f8f38c4d59c4a0364 -F 'files[AI-Environment-Bootstrap-Skillshare.md][content]=@gist/AI-Environment-Bootstrap-Skillshare.md'`, then refresh the revision-pinned raw link recorded above. Verify both visibility and content after publication.

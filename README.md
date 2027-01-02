# Portable AI environment — Skillshare

A public, reproducible baseline for a coding-agent environment: shared **Skillshare** skills, append-only shared steering, an iterative **review-loop** with a model-fallback reviewer policy, a terminal-agnostic **agent-manager** playbook for delegating GitHub-issue tasks to a persistent coder and a reviewer created lazily at the first review need, MCP connection definitions (environment references only), and plugin lists for **Tern** and **herdr**.

It is the **personal** Git source for non-sensitive shared AI resources. It is not a backup of harness state, credentials, or corporate data.

## Highlights

- **`review-loop`** — iterative coder↔reviewer loop; reviewer selection lives in `skills/review-loop/reviewer-policy.yaml` (Luna max default, ordered availability fallbacks, opt-in reviewers).
- **`agent-manager`** — one manager workspace (`gestor`) for all repositories; one issue → one worktree → persistent coder, with the reviewer created lazily at the first review need; review-loop policy with handoff when the reviewer/coder harness changes or a provider is rate-limited; spikes; issue session references (`<!-- agent-manager:sessions -->`) and a local ledger. Adapters for **Tern** (`tern-delegate` + Git Tasks) and **herdr** (`hc` + `herdr-kanban`).
- **Shared steering** — additive `AGENTS.md` baseline appended by Skillshare Extras (review workflow, task-management trigger, Skillshare administration, data boundaries).
- **Bootstrap with previews** — `bootstrap.sh` / `bootstrap.ps1` detect installed harnesses, preview every sync, and apply only what was reviewed; `BOOTSTRAP.md` is the entry document for fresh machines and agents.
- **`chrome-control`**, **`prompt-refine`**, **`skillshare-admin`** — browser relay/headless Chrome guide, manual prompt-refinement flow, and Skillshare administration skill.
- **`terminal-plugins.yaml`** — versioned Tern/herdr plugin list (Tern: `git-tasks`, `tern-delegate`, local `agent-manager-check`; herdr: `herdr-kanban`) installed or linked through each terminal's own manager. `agent-manager-check` is the read-only 30-minute manager worker-check trigger.

## State

- Git remote: `https://github.com/mvallebr/ai-environment-portable` (public, default branch `master`). It carries only reviewed, non-sensitive resources.
- Skillshare CLI is managed outside the repository; bootstrap installs the official current release when absent and never silently upgrades an installed CLI.
- Bootstrap entry point (public): `BOOTSTRAP.md` in this repository (`https://github.com/mvallebr/ai-environment-portable/blob/master/BOOTSTRAP.md`; raw: `https://raw.githubusercontent.com/mvallebr/ai-environment-portable/master/BOOTSTRAP.md`). The legacy Gist URL only redirects here and is no longer a source of truth.
- The repository's machine-local `config.yaml` is ignored by Git. Skillshare target paths, OAuth state, local server credentials, caches and backups remain local.

## Contents

- `BOOTSTRAP.md`: the bootstrap entry document for a fresh machine or agent session; the repository is its only source of truth.
- `terminal-plugins.yaml`: portable Tern and Herdr terminal plugins, installed or linked by each terminal's own manager through `scripts/terminal-plugins.sh` (not Skillshare plugins). Tern's local `agent-manager-check` is linked from `extras/agent-manager-check`, so the tracked plugin and helper stay the source of truth; it is the read-only periodic manager worker-check trigger documented in `docs/agent-manager-worker-check.md`. For Tern the script also links `~/.local/bin/omp` to Tern's managed omp, installs `extras/tern-delegate/config.toml` (mode 600) when absent, and applies the local patch set `extras/tern-delegate/patches/*.patch` so `tern-delegate --model` accepts OMP built-in routes for every policy reviewer, concurrent live follow-ups tolerate plugin reloads, and a downgraded `--notify-parent` is reported instead of silently losing the completion; patch 0005 waits for a non-empty parent composer draft before delivering parent notices; `docs/tern-delegate-patches.md` lists the patches and their known limitations. `scripts/harden-omp-agent.sh` removes group/world write bits from `~/.omp/agent` (trusted-config guard).
- `skills/agent-manager/`: manager playbook for delegating GitHub-issue tasks to a persistent coder and a lazily created reviewer worker, with Tern (`tern-delegate`) and herdr (`hc`) adapters, review-policy/handoff rules, one-issue-at-a-time owner decision requests with evidence, form-first visual decision cards, direct worker questions in the worker's own pane, spikes, and issue session references.
- `skills/agent-manager/adapters/`: Tern and herdr command adapters, plus `references/reviewers.md` (policy-driven harness selection and handoff), `templates/` (task, reviewer brief, review packet, issue state, manager-owned owner decision request and radio ask form, worker question and worker deck forms, handoff, spike, decision report, close report), `examples/manager-AGENTS.md`, the manager owner-decision spec and worker-question deck spec plus owner/worker-question before/after examples, and `scripts/owner-decision-preview.py` (optional form + SVG preview helper).
- `skills/skillshare-admin/`: portable administration workflow, synced as a normal Skillshare skill.
- `skills/review-loop/`: shared review workflow. Luna is the default reviewer regardless of active model. Its availability fallback order is Muse, DeepSeek via MiniMax, DeepSeek via OpenCode Go, DeepSeek via OpenDesign, Kimi via OpenDesign, then MiniMax 3.1. M4 and GPT-6.3 Astra remain opt-in.
- `skills/review-loop/reviewer-policy.yaml`: default and availability-fallback reviewer selection, loop defaults, and opt-in rules.
- `skills/chrome-control/`: how to drive the user's own Chrome (OMP browser relay) or a headless Chromium, and the limits of each path.
- `skills/prompt-refine/`: manual prompt refinement through a separate `prompt-refiner` subagent (`refina:` / `refina e executa:`).
- `mcp.yaml`: the portable MCP connections (MiniMax coding plan and media, funes, Artificial Analysis, Stripe, Wasabi S3, Search Console, Google Ads, chrome-devtools, Postward publishing). Secrets are environment references only; the receiving clients are detected per machine. Postward (`https://postward.cc/mcp`) is remote streamable HTTP with OAuth 2.1 resolved per client; each harness signs in once and the definition stays secret-free.
- `extras/shared-steering/AGENTS.md`: one public, generic steering baseline appended to supported native instruction files without replacing them.
- `extras/omp-agents/`: selected personal OMP reviewer definitions. Bootstrap installs them through Skillshare's documented `extras` mechanism only when OMP is present.
- `optional/omp/minimax-m4-reviewer.md`: opt-in source, not synced by default.
- `scripts/telegram-flatpak.sh` / `optional/omp/org.telegram.desktop.desktop`: launch the Telegram flatpak without the false "Screen Reader mode" (the sandbox always injects `AT_SPI_BUS_ADDRESS`, so Qt reports accessibility active and Telegram enables screen-reader mode on every start — upstream telegramdesktop/tdesktop#30511). Install: symlink `scripts/telegram-flatpak.sh` to `~/.local/bin/telegram` and copy the `.desktop` entry to `~/.local/share/applications/`; it shadows the flatpak export with the same ID.
- `scripts/skillshare-profile.sh`: runs every Skillshare command against this profile with the local credential files loaded.
- `scripts/set-search-console-bing-key.sh`: hidden prompt for the optional Bing Webmaster Tools key; writes only `export BING_API_KEY=...` to the local mode-600 `~/.config/skillshare/mcp.env` and never prints/stores the value in Git.
- `scripts/check-search-console-bing.sh`: read-only validation of the `search-console` Bing env reference, local secret presence/mode, Skillshare check/dry-run and optional `npx search-console-mcp@2.1.6` dummy-key/no-key smoke.
- `scripts/terminal-plugins.sh`: previews or installs/links the plugins in `terminal-plugins.yaml` through `tern plugin install` / `tern plugin link` / `herdr plugin install`; skips already-installed ids and never forces updates, links Tern's managed omp into `~/.local/bin` for `tern-delegate` role discovery, and applies the local tern-delegate patch below. Bootstrap calls it during the normal preview/apply flow.
- `scripts/tern-delegate-patch.sh`: previews or applies (`--apply`) the local patch set `extras/tern-delegate/patches/*.patch` to the installed tern-delegate plugin: the OMP driver resolves `--model` routes from OMP's own catalog (`omp models --json`) in addition to `~/.omp/agent/models.yml` (so `luna-reviewer`, `astra-reviewer`, etc. run as Tern workers), live follow-ups inherit stored launch settings, and CLI sends/waits retry across a transient Tern plugin reload; patch 0003 reports a silently downgraded `--notify-parent` and adds live out-of-order/reload/busy completion tests; patch 0004 adds `ask` to the restricted (`--readonly`/`--no-subagents`) worker tool lists so workers can question the owner in their own panes; patch 0005 keeps completion, waiting and fault notices out of a non-empty manager composer draft. It stages and tests in a temp copy, installs changed files in one batch (one reload), and waits for the bridge; idempotent, re-run after a plugin update. See `docs/tern-delegate-patches.md` for the inventory, verification and known limitations.
- `scripts/harden-omp-agent.sh`: previews or removes group/world write bits under `~/.omp/agent` (`--apply`); keeps OMP's `config.yml`/`models.yml` acceptable to `tern-delegate`'s trusted-file check.
- `extras/agent-manager-check/`: the Tern window plugin, read-only inventory helper and fixtures/tests behind the manager's periodic worker check. It is linked, not copied, and never answers, focuses or mutates a worker.
- `scripts/omp-open-design-setup.sh`: secure local setup for the OpenDesign provider (`COROUTER_API_KEY`); updates both credential files and the Herdr systemd drop-in.
- `scripts/chrome-devtools-mcp.sh` / `scripts/chrome-devtools-mcp.ps1`: resolve a Chrome binary on the machine so the shared MCP source never carries a machine-specific path. Attach-first: when Chrome remote debugging is on, attaches to the running Chrome via the `DevToolsActivePort` websocket (`CHROME_CDP_ATTACH=0` forces its own managed browser; `CHROME_BROWSER_URL` still wins when set).
- `scripts/cdp-ws-endpoint.sh`: print the browser websocket URL from `DevToolsActivePort` (Chrome ≥136 removed HTTP `/json/version` discovery, so ws is the only attach path).
- `scripts/playwright-mcp.sh`: launch Playwright MCP attached to the running Chrome via the same ws endpoint (`PLAYWRIGHT_CDP_ATTACH=0` launches its own browser instead).
    - `playwright` (in `mcp.yaml`): fallback browser MCP next to `chrome-devtools`; both attach to the user's real Chrome profile and need no credentials.
- `scripts/browser-relay-repair.sh`: idempotent Flatpak-Chrome relay repair — exposes the omp install root to the sandbox, keeps a sandbox-visible omp launcher and native-host wrapper, republishes host-PID endpoints and prunes stale/namespace-PID files; `--install-timer` keeps a 30s systemd user timer. Bootstrap installs it with the connect/doctor shims and starts the timer when a systemd user manager is available.
- `scripts/browser-relay-connect.sh`: republish only the browser relay endpoint (after a host restart or self-reexec leaves the harness reporting "no relay endpoint"). Bootstrap installs it as `skillshare-browser-relay-connect` on PATH; keep `browser.relay: true` and never pin `browser.relayUrl` to a local port.
- `scripts/browser-relay-doctor.sh`: read-only one-command diagnosis of the relay path (config pin, native host, endpoint ownership, extension registration, Flatpak sandbox visibility of the native-host launcher, CDP fallback, repair timer).
- `docs/search-console-bing.md`: Bing Webmaster Tools `BING_API_KEY` mapping, hidden local setup, Skillshare sync checks, no-key/dummy-key smoke, worker-run authenticated smoke with the local key, and secret hygiene.
- `docs/thunderbird-mcp-evaluation.md`: Thunderbird MCP candidate audit, security tradeoffs, owner hold decision and the owner-approved integration plan; no add-on or MCP is installed.
- `docs/browser-relay.md`: relay runbook — Flatpak sandbox/PID-namespace root causes, one-command repair and timer, recovery steps, and why `browser.relayUrl` must never be pinned to a local ephemeral port.
- `docs/tern-delegate-patches.md`: local patch inventory, apply/verify commands, known limitations and the recovery matrix for concurrent workers.
- `docs/tern-ask-rendering.md`: verified Tern 1.0.7 / omp 19.9.0 form capabilities (images/SVG/Mermaid/booldeck/notes), `<details>` and image-in-label limits, form path rules, fallbacks and reproduction commands.
- `docs/tern-worker-questions.md`: real Tern worker ask availability (unrestricted, `--readonly`, `--no-subagents`), patch 0004, direct owner answer in the worker pane, fallback and limits.
- `docs/agent-manager-worker-check.md`: real Tern 30-minute manager worker-check trigger, classification, dedupe/reload lifecycle, deterministic fixtures, live-observation limits and the Herdr fallback.
- `docs/portability.md`: supported mechanisms, profile boundaries and known gaps.
- `bootstrap.sh` / `bootstrap.ps1`: explicit, repeatable setup for macOS/Linux and Windows PowerShell.
- `.portable-environment.yaml` and `VERSION-INFO.md`: resource scope and version policy.

## MCP connections and credentials

- The tracked `mcp.yaml` is the Skillshare MCP source (`sources.mcp`). `sync mcp` writes each connection into the clients detected on that machine.
- The receiving list lives in the machine-local `config.yaml` (`mcp.targets`), filled by the bootstrap from the harnesses it detects. A new harness on a new machine is picked up without editing this repository.
- Clients that cannot hold an environment reference (`claude-desktop`, `goose`, `junie`, `lmstudio`, `warp`, `antigravity`) block the whole MCP sync, so the bootstrap never selects them.
- A client whose MCP file is a symlink is skipped: Skillshare only manages regular files. On this machine that is OpenCode, whose `opencode.json` points into a dotfiles repository.
- Credentials live in `~/.config/skillshare/mcp.env` (mode 600, never committed), which `~/.zshrc` and `~/.bashrc` source. Each assignment there must use `export` so child harnesses inherit it. The portable source only names variables.
  - The `search-console` MCP's optional Bing Webmaster Tools engine uses `BING_API_KEY`, mapped as `{fromEnv: BING_API_KEY}` in `mcp.yaml`. Set it through the hidden-input helper `scripts/set-search-console-bing-key.sh`, verify name/mode with `--check`, and use `scripts/check-search-console-bing.sh` (add `--smoke`) for the read-only/dummy-key path. The authenticated smoke is worker-run once the local key exists; ask the owner only for a missing credential or a real login/MFA step. Full steps: `docs/search-console-bing.md`.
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

No AI harness is installed by these scripts. The profile must be explicit; no personal/corporate inference is attempted. Tern and Herdr plugins listed in `terminal-plugins.yaml` are previewed by the bootstrap and installed through each terminal's own manager only on `--apply` / `-Apply`. See `docs/portability.md` before using a corporate profile.

## Manager quickstart (Tern or herdr)

The manager playbook lives in `skills/agent-manager/`; `BOOTSTRAP.md` and the skill's adapters carry the full instructions for a fresh agent.

```sh
# 1. install the environment and terminal plugins (preview first)
./bootstrap.sh --profile personal
./bootstrap.sh --profile personal --apply
./scripts/terminal-plugins.sh --apply

# 2. create the manager workspace (one workspace for all repositories)
cp skills/agent-manager/examples/manager-AGENTS.md ~/git/gestor/AGENTS.md

# Tern
tern new session gestor --cwd ~/git/gestor -- omp
# then Ctrl+Shift+P -> Open Git Tasks

# herdr
herdr workspace create --cwd ~/git/gestor --label gestor --focus
# run `omp` in that workspace's shell; open the herdr-kanban board
```

Optional personal baseline for the reviewer policy: install the `review-loop` skill and OMP reviewer definitions synced by this repository; `skills/review-loop/reviewer-policy.yaml` is the single source for reviewer selection. If you use only the manager skill, also take `terminal-plugins.yaml` / `scripts/terminal-plugins.sh` and the adapter you need.

## Editing shared policy in a new session

Use this prompt:

> Use `https://github.com/mvallebr/ai-environment-portable` as my personal Skillshare source. Read `skills/skillshare-admin/SKILL.md`; make requested shared changes in the repository, keep shared steering additive, use `skills/review-loop/reviewer-policy.yaml` as the reviewer-selection source (Luna max by default; fall back only when unavailable, in the configured order), preview syncs, preserve local resources and corporate data, and do not commit or publish unless I approve.

## Why some current local resources are not copied

The existing `collie-walky-talky` skill embeds machine labels, session addresses, and absolute paths into its instructions. Local plugins were not classified as personal versus corporate and may contain local commands or credential references. They remain untouched in their native locations; they are not copied here. Skillshare's merge mode and previews preserve unrelated target resources.

The current OMP `image-worker` definition contains a machine-specific output directory and a MiniMax MCP tool dependency; it is excluded. The optional M4 reviewer is retained as an opt-in source, not made active by bootstrap.

## Reusing this repository

The repository is public and safe to read and clone: no credentials, tokens, native sessions, transcripts, or corporate content are committed. Secrets are environment references (`{fromEnv: VAR}`) only. If you only want the manager workflow, copy `skills/agent-manager/`, `terminal-plugins.yaml`, `scripts/terminal-plugins.sh` and the relevant adapter; review any MCP provider list in `mcp.yaml` and adapt it to your own accounts instead of adopting the personal one.

## External publishing

The owner approved publication of the public repository; publication of each change requires explicit approval. The repository is readable by anyone and may not carry secrets, corporate content, native memory, sessions, or transcripts. The legacy public Gist is only a redirect to `BOOTSTRAP.md`; do not maintain bootstrap content there. After reviewing and committing repository changes (with publication approval), push them and verify the repository content.

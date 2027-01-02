# AI Environment Bootstrap — Skillshare

You are an installation agent. This document is the stable entry point; the portable repository below is the authoritative source. Do not recreate resources by hand when Skillshare can install or sync them.

Portable repository URL: `https://github.com/mvallebr/ai-environment-portable` (public; clone with `git clone` or `gh repo clone`).

Clone it first (choose a user-local directory; the path is machine-specific):

```sh
gh repo clone mvallebr/ai-environment-portable ai-environment-portable
cd ai-environment-portable
```

## Safety contract

- Ask whether the desired profile is **personal** or **corporate** if the user has not explicitly said. Never infer from hostname, directory, login, or account.
- The personal repository is personal-only. For corporate setup, use only a separate repository or local directory approved by the organization. Never clone, sync, upload, or copy corporate data into the personal repository or external services. If no approved corporate source is provided, stop before applying changes and explain what's missing.
- Corporate `SKILLSHARE_CONFIG` alone does not isolate native harness skill/config directories. Do not auto-discover or sync corporate targets. Use separate, organization-approved harness account/config roots and explicit Skillshare target paths; if any supported harness would share the personal target/auth/session root, leave it unsynced.
- This repository is public: anyone can read and clone it. Never put secrets, corporate content, credentials, native memory, sessions, or transcripts in it.
- Terminal plugins declared in `terminal-plugins.yaml` run as you with your user's credentials and files. Read each plugin's README and source before installing; review the bootstrap preview before applying.
- Do not install missing AI harnesses. Do not change sign-ins, subscriptions, OAuth, credentials, native histories, or local resources.
- Preview before every sync or replacement. Never use `--force` to resolve a conflict. Preserve unowned files and report conflicts.
- Do not commit or push without the user's explicit approval for that publication.

## You are the actor

The operator talks to you; they do not want to run Skillshare by hand.

- Run the commands yourself through the repository's profile wrapper (`./scripts/skillshare-profile.sh --profile personal -- <command>` on Linux/macOS, `.\scripts\skillshare-profile.ps1 -Profile personal <command>` on Windows) from the repository root, then report what changed, what was preserved, and what was skipped.
- Do the read-only parts without asking: `status --json`, `doctor --json`, `diff --stat`, `check --json`, `list`, and every `--dry-run` preview. Ask only before writing targets, replacing a local resource, installing something, or publishing.
- After the setup, the same rule applies to ongoing requests: "restore my configuration", "am I up to date", "show me the differences", "add this MCP server to my personal environment only", "make this skill available on all my machines", "back up", "roll back", and "prepare for migration" are all executed by you, not delegated back to the operator. `skills/skillshare-admin/SKILL.md` maps each request to the exact command.
- Report target-level facts: which harness received what, which local files were preserved, which targets Skillshare did not verify.

## Bootstrap procedure

1. Detect OS, shell, architecture, package managers, Git, and installed AI harnesses. Confirm the requested profile. Record only tool names and versions; do not read or print auth files.
2. Inspect existing Skillshare config and target directories read-only. If an existing Skillshare config manages these targets, do not create a second config or overwrite it. Read the repo's `docs/portability.md` and reconcile via documented Skillshare commands.
3. For `personal`, clone this repository using the already-authenticated GitHub CLI or Git into a user-local directory (choose a platform-native data directory; do not hard-code an absolute path in tracked files). For `corporate`, do not use this personal URL; locate the separate approved corporate source or stop and ask.
4. Run the repository's native bootstrap preview:
   - Personal, Linux/macOS: `./bootstrap.sh --profile personal`; Windows: `./bootstrap.ps1 -Profile personal`.
   - Corporate: use only the separate approved corporate checkout. Preview with `--profile corporate` / `-Profile corporate`; automatic target discovery is disabled.
5. Corporate resources must use dedicated native harness account/config roots. If the Skillshare profile config is not initialized, obtain approval for those roots, add `corporate_target_isolation: verified` to the separate corporate manifest, then run its bootstrap with `--apply --corporate-targets-reviewed`; corporate bootstrap creates the Skillshare profile without discovering or syncing default targets. Add only explicit, profile-specific destinations with Skillshare's documented target/account mechanisms, inspect `skillshare target list --json`, and verify every path again before syncing. If a harness cannot isolate its account/config root, leave it unsynced.
6. Explain the plan, missing dependencies, package managers, detected harnesses, and conflicts. Ask before applying any changes if the user has not already explicitly authorized the bootstrap. Apply with `--apply` / `-Apply` only after approval.
7. The bootstrap uses Skillshare's official installer only when the CLI is absent. It detects but never installs harnesses. Personal discovery selects only detected, supported targets (not every directory that contains a skills folder). Shared instructions are registered as single-file Skillshare Extras in `append` mode, preserving native steering. Both profiles use merge mode, avoid importing existing target files, preview sync, and sync plugins separately. For the personal profile, the bootstrap also previews (and on `--apply` / `-Apply`, installs) the terminal plugins declared in `terminal-plugins.yaml` through each terminal's own manager when that terminal is present; corporate profiles leave terminal plugin installation to explicit review.
8. Validate with `skillshare doctor --json`, `skillshare status --json`, `skillshare mcp check --json`, and `skillshare plugin list --json` under the selected profile. Report skipped targets and unsupported features; do not claim success for a target Skillshare did not verify.

## MCP connections and browser control

The repository tracks `mcp.yaml` as the Skillshare MCP source (`sources.mcp`). Credentials are environment references (`{fromEnv: VAR}`) only; the values stay in a local, uncommitted file that the shell profiles load. The receiving clients are detected per machine: the bootstrap writes `mcp.targets` into the machine-local `config.yaml` and then runs `sync mcp`, so a harness installed later is picked up without editing the repository. Clients that cannot hold an environment reference block the whole sync and are never selected, and a client whose MCP file is a symlink is skipped because Skillshare only manages regular files.
The optional Bing Webmaster Tools engine in `search-console` reads `BING_API_KEY` through `mcp.yaml` (`fromEnv`). Never put the value in Git or a command line: run `scripts/set-search-console-bing-key.sh` from a Tern shell for hidden input, then `scripts/check-search-console-bing.sh` (optionally `--smoke`) for read-only checks; the authenticated Bing smoke is worker-run once the local key exists. Ask the owner only if the credential is missing or a real login/MFA step is required. See `docs/search-console-bing.md`.

Browser control has two paths: the OMP browser relay for the user's own signed-in Chrome, and a headless Chromium for everything else (the `chrome-devtools` MCP server, launched through a shim that resolves the Chrome binary locally). The `chrome-control` skill documents both, including the relay registration steps, the Chrome 136 limit on `--remote-debugging-port` for the default profile, and the Flatpak Chrome relay failure modes: a sandbox that cannot see the Tern omp binary path, and a Flatpak PID-namespace endpoint filename the harness rejects. `scripts/browser-relay-repair.sh` repairs both (sandbox override, visible launcher, host-PID endpoint) and `--install-timer` keeps a 30s systemd user timer; `scripts/browser-relay-connect.sh` only republishes the endpoint. The bootstrap installs the relay repair, connect and doctor scripts as `skillshare-browser-relay-repair` / `skillshare-browser-relay-connect` / `skillshare-browser-relay-doctor`, and starts the timer on `--apply`; run the doctor first and the repair shim when the live host has no matching endpoint. The relay remains the default for Tern-hosted omp sessions; Tern's own PiP browser is not the signed-in Chrome profile.

Credential propagation to systemd-launched services is explicit. Shell profiles source `~/.config/skillshare/mcp.env`, and every assignment there must use `export` so child harnesses inherit it. Systemd user services such as `herdr.service` do not read shell profiles: mirror the variables as plain `KEY=value` entries in `~/.config/environment.d/99-skillshare-mcp.conf` (mode 600), refresh the user manager (`systemctl --user import-environment VAR` from a shell that has it, or log out/in or reboot), and restart the affected service. For an explicit service drop-in, create `~/.config/systemd/user/herdr.service.d/10-skillshare-env.conf` with `[Service]` and `EnvironmentFile=%h/.config/environment.d/99-skillshare-mcp.conf`, then run `systemctl --user daemon-reload` and restart the service. Local model-provider entries (such as OpenDesign in `~/.omp/agent/models.yml`) reference credentials by environment variable and are not copied. `scripts/omp-open-design-setup.sh` prompts for an OpenDesign key without echoing it, updates both credential files, and installs the Herdr drop-in; `--sync-existing` reconciles the systemd copy and drop-in from `mcp.env` without printing the key.

## Terminal plugins (Tern and Herdr)

`terminal-plugins.yaml` is the portable list of terminal agent plugins for the personal profile. They are **not** Skillshare plugins and do not travel through `skillshare sync`: Skillshare does not manage Tern or Herdr plugins. Each terminal's own manager installs them, and the bootstrap invokes it only when the tool is on PATH:

- Tern: `tern plugin install <source>`, or `tern plugin link <dir>` for a package tracked in this repository (the local `agent-manager-check` trigger uses link); installed/linked plugins are listed with `tern plugin list --json`.
- Herdr: `herdr plugin install <source> [--ref <ref>] -y`; installed plugins are listed with `herdr plugin list --json`.

`scripts/terminal-plugins.sh` reads the manifest, skips plugins whose id is already listed, and prints every command without changing anything unless `--apply` is given; bootstrap runs the same preview/apply path. `link: true` entries (currently `agent-manager-check`) are linked to the tracked package with `tern plugin link` rather than copied, so the repository remains their source; the plugin is the real 30-minute read-only manager worker-check trigger. For Tern the script also ensures `~/.local/bin/omp` links to Tern's managed `~/.local/share/tern/omp/bin/omp` (so `tern-delegate` role discovery finds `omp` from the Tern daemon PATH), installs `extras/tern-delegate/config.toml` to `~/.config/tern-delegate/config.toml` (mode 600) only when absent, and applies the local patch set `extras/tern-delegate/patches/*.patch` through `scripts/tern-delegate-patch.sh` (staged and tested outside the watched plugin folder, installed in one batch so Tern reloads plugins once, then waits for the bridge). The patches let `tern-delegate --model` accept OMP built-in model routes (`openai-codex/...`, `opencode-go/...`) as well as `~/.omp/agent/models.yml` providers, make live follow-ups inherit stored launch settings, let CLI waits/sends tolerate transient plugin unload, and report a downgraded `--notify-parent` instead of silently dropping the completion; all `review-loop/reviewer-policy.yaml` reviewers can then run as Tern workers. `docs/tern-delegate-patches.md` records the patch inventory, verification and known limitations (local-only patches, reload window, legacy restore, no auto-resend). Bootstrap also runs `scripts/harden-omp-agent.sh`, which removes group/world write bits under `~/.omp/agent`: `tern-delegate`'s trusted-file check refuses `config.yml`/`models.yml` with those bits, so keep the umask at 022 or stricter when creating OMP config files. Pin a plugin with `ref:` when its manager supports it and reproducibility matters more than the latest commit. Read each plugin's README and source before applying: plugin code runs as you and can reach the credentials and files of your user. Plugin-specific setup steps that the manager does not automate (for example a Herdr mod key binding or a Tern plugin's own CLI link) are documented by the plugin and are not run automatically.

## Task manager workflow

`skills/agent-manager/` is the manager playbook: one manager session/space delegates GitHub-issue tasks to a persistent coder and a lazily created reviewer worker at first review need, applies the review-loop policy (with handoff when a reviewer or coder harness changes or a provider is unavailable), handles spikes, and records session references in an `<!-- agent-manager:sessions -->` issue comment plus a local ledger. The Tern `agent-manager-check` plugin wakes the manager for a read-only reconciliation of all open workers every 30 minutes and after plugin/manager restarts, deduped to new conditions; the manager records waiting workers as worker questions, points the owner to their tab, and processes unprocessed completions without mutating a worker. Owner decisions are one issue at a time; when the harness supports a structured form, the manager puts a short form with option previews, comparison and notes in front of the owner, states concise context in chat first and keeps the full evidence in the issue. Workers ask routine clarifications and decisions directly in their own Tern pane (patch 0004 adds `ask` to restricted worker tool lists); the owner answers there and the manager does not relay. Tern's verified form capabilities and limits are in `docs/tern-ask-rendering.md`; direct worker questions are in `docs/tern-worker-questions.md`. It reads the adapter for the terminal in use (`adapters/tern.md` for Tern/`tern-delegate`, `adapters/herdr.md` for herdr/`hc`) and uses the plugins declared in `terminal-plugins.yaml`. To start a manager workspace, copy `skills/agent-manager/examples/manager-AGENTS.md` to `~/git/gestor/AGENTS.md`, then create one `gestor` workspace at `~/git/gestor` in the terminal you use: Tern `tern new session gestor --cwd ~/git/gestor -- omp` (open the board with the palette **Open Git Tasks**); herdr `herdr workspace create --cwd ~/git/gestor --label gestor --focus` and run `omp` in that workspace shell (open the `herdr-kanban` board). The adapter files in `skills/agent-manager/adapters/` carry the exact commands, including what to do when the terminal is not running yet. The shared steering adds a short trigger to use the skill for manager/delegation requests.

## Shared steering and review workflow

The portable repository includes the `review-loop` skill and `skills/review-loop/reviewer-policy.yaml`. `luna-reviewer` (GPT-6 Luna max) is the default regardless of active model. If unavailable or rate-limited, fallback order is `muse-reviewer`, `deepseek-minimax-reviewer` (DeepSeek via MiniMax), `deepseek-reviewer` (DeepSeek via OpenCode Go), `deepseek-opendesign-reviewer` (DeepSeek Eco via OpenDesign), `kimi-reviewer` (Kimi Eco via OpenDesign), then `minimax-reviewer` (MiniMax 3.1). MiniMax M4 and GPT-6.3 Astra remain opt-in. The selected harness still needs a compatible, enabled adapter and its own provider authentication.

The common steering source is `extras/shared-steering/AGENTS.md`. Bootstrap attaches it to supported harness instruction files using Skillshare Extras `append` mode; do not replace native instructions. To change shared steering, edit that file and run `skillshare sync extras` through the profile wrapper. Cursor has no global steering file managed by this setup; project `AGENTS.md` remains native.

For routine changes in a fresh agent session, provide this instruction:

> Use `https://github.com/mvallebr/ai-environment-portable` as my personal Skillshare source. Read `skills/skillshare-admin/SKILL.md`; make requested shared changes in the repository, keep shared steering additive, use `skills/review-loop/reviewer-policy.yaml` as the reviewer-selection source (Luna max by default; fall back only when unavailable, in the configured order), preview syncs, preserve local resources and corporate data, and do not commit or publish unless I approve.

## Existing installations

- Keep the existing Skillshare configuration if one exists. Use `skillshare status`, `doctor`, and `sync --all --dry-run --json` before any change.
- The repository bootstrap intentionally refuses an unmarked or conflicting config instead of overwriting it. An agent should inspect the existing source and use `skillshare init --discover`, `target`, `extras`, `mcp`, `hooks`, or `plugin` commands as appropriate; never patch native harness files directly.
- Existing same-name or locally modified files are conflicts, not permission to replace them. To take over a specific shared resource such as the common `review-loop`, show the diff, back up the affected target, inspect the exact `--dry-run --force` plan, and obtain explicit user approval before applying. Preserve all unrelated local files.

## Updates, backups, rollback

- Check status and repository changes first. Use `skillshare pull --dry-run` before `skillshare pull`; then run `skillshare sync --all --dry-run --json` and `skillshare sync plugins --dry-run --json` before applying.
- To update tracked external skills, use `skillshare check` / `skillshare update --all --dry-run` and review source refs/commits. Pin a Git commit or tag with Skillshare's supported `source_ref` when the source allows it. “Latest” and “reproducible” are different choices.
- Before risky target operations, run `skillshare backup --dry-run`, review, then `skillshare backup`. For target recovery use `skillshare restore <target> --dry-run`, then restore the chosen backup.
- For source rollback, check out a known-good repository commit, preview Skillshare sync, and apply only the selected changes. Do not reset uncommitted user work.
- Push/publish only after a separate explicit approval and a secret/corporate-data review.

## Entry point and publication

This `BOOTSTRAP.md` in the portable repository is the stable entry point. Fetch the current copy from the repository (`https://raw.githubusercontent.com/mvallebr/ai-environment-portable/master/BOOTSTRAP.md`); the legacy Gist URL only redirects here and is not a source of truth. Do not maintain or publish bootstrap content in a Gist.

The owner approves publication of the public repository explicitly, per change. Review the diff, run the previews, recheck that the repository stays free of secrets and corporate material, then commit and push only with that approval. Update this file in the same change as the behavior it describes, and record exact revisions through Git commits rather than a separate published snapshot.

## Profile isolation and memory

Skillshare has no general named-profile command. This repository uses separate checkouts plus `SKILLSHARE_CONFIG` and XDG data/state/cache overrides. Keep personal and corporate config roots and repositories separate. Harness authentication, sessions, and native memory are not Skillshare resources; use each harness's documented profile/config directory and authenticate independently.

Skillshare's `extras memory` manages Markdown notes, not private session histories. It is disabled by default here. Enable it only for the selected profile and keep corporate memory in an organization-approved local/private/managed location. Never copy native transcripts into this repository.

## Current repository limitations

The portable manifest is authoritative. It includes the shared administration, review-loop, chrome-control and prompt-refine skills, a central reviewer policy, append-only shared steering, selected personal OMP reviewers plus the prompt-refiner subagent (manual prompt refinement: 'refina:' / 'refina e executa:'; the main agent carries conversation context into the refiner's payload, the operator never re-specifies it), and the tracked MCP source `mcp.yaml` with per-machine client selection. No Skillshare plugin, hook, corporate resource, or memory content is configured; terminal agent plugins for Tern and Herdr are tracked separately in `terminal-plugins.yaml` and installed by each terminal's own manager (not by Skillshare). Skillshare's ordinary Git `pull/push` does not transport plugin and hook declarations stored only in machine-local `config.yaml`; use documented resource-specific commands and report this gap rather than simulating support.

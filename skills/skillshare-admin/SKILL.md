---
name: skillshare-admin
description: Manage, bootstrap, restore, update, audit, compare, back up, and safely roll back the portable Skillshare AI environment across machines and personal/corporate profiles. Use for requests about Skillshare, shared skills, MCP, plugins, hooks, rules, agents, memory, migration, or environment drift.
---

# Skillshare environment administration

Use Skillshare as the resource manager. Do not independently edit OMP, OpenCode, Codex, or other harness configuration files. Use this repository's bootstrap and profile wrapper plus documented Skillshare commands. Native authentication and sessions remain owned by each harness.

## You are the actor

The operator talks to you; they do not want to run Skillshare by hand. Run the commands yourself through the profile wrapper, from the repository directory, and report the outcome in plain language.

- Never answer a Skillshare request with "run this command" and stop. Execute it, read the output, and summarize what changed, what was skipped, and what still needs the operator's decision (publication approval, credential setup, harness-native toggles).
- Do the read-only parts without asking (status, doctor, diff, dry-run previews, `list`). Ask only before an action that writes targets, replaces a local resource, installs something, or publishes.
- Report target-level facts: which harness received what, what was preserved, what was skipped and why.
- If a command needs a decision only the operator can make (profile choice, publication, taking over a same-name local file, harness-native enablement), ask exactly that question and continue with everything else.

## Get the repository first

The wrapper and bootstrap live in the portable repository. If it is not present locally, obtain it before running anything:

```sh
gh repo clone mvallebr/ai-environment-portable ~/ai-environment-portable
```

Use a user-local directory. The repository is public; the corporate profile has its own separate checkout that only exists once an approved source is identified.

## Request to action

| The operator says | You run (from the repository root) |
| --- | --- |
| "Set up my shared AI environment on this machine" | `./bootstrap.sh --profile personal` (preview), then `--apply` after approval |
| "Restore my Skillshare configuration" | `./scripts/skillshare-profile.sh --profile personal -- sync --all --dry-run --json`, then `sync --all` and `sync plugins` |
| "Configure this machine using my corporate profile" | Only with the approved corporate checkout: `--repo-dir DIR --profile corporate`; stop if no approved source exists |
| "Synchronize my shared skills with the latest version" | `skillshare pull --dry-run` (wrapper), then `pull`, then `sync --all --dry-run --json` and `sync --all` |
| "Add this MCP server to my personal environment only" | `mcp add`/`mcp import` with only personal targets, `fromEnv` for credentials, `mcp check --json`, `sync mcp --dry-run --json`, `sync mcp` |
| "Make this skill available on all my machines" | Put it in `skills/<name>/SKILL.md`, `audit`, `sync --all --dry-run --json`, `sync --all`, then commit and push after approval |
| "Show me the differences between this machine and my portable configuration" | `status --json`, `doctor --json`, `diff --stat`, `sync --all --dry-run --json`; write nothing |
| "Check whether this environment is up to date" | `status --json` plus `skillshare check --json`; report stale skills and remote changes |
| "Back up my current environment" | `backup --dry-run`, then `backup`; report the snapshot path |
| "Restore the previous working configuration" | `restore <target> --dry-run`, then restore the chosen snapshot; for source, check out a known-good commit and re-sync |
| "Prepare my shared environment for migration to another machine" | `backup`, then `status`, `doctor`, Git status, and the resource manifest; report what stays local |

## Safety and profile selection

1. Choose `personal` or `corporate` only from the user's explicit request. If unclear, ask. Never infer from host, folder, login, or API availability.
2. Personal resources belong only in the personal repository. Corporate data, MCP definitions, notes, credentials, and session histories must never enter it or its Git/Gist remotes.
3. Corporate setup requires a separate organization-approved repository, local checkout, or managed-drive location. If none is identified, stop before applying changes. Never use the personal repo as a fallback.
4. Preview before target writes. Never use `--force` blindly. If the user explicitly asks to take over a same-name local resource, back it up, inspect the `--dry-run --force` plan, confirm its scope, then apply. Preserve unrelated files.
5. Never inspect, copy, print, commit, or push credential files, tokens, OAuth state, native memory databases, or private session history.
6. The local `config.yaml` is machine-specific and ignored by Git. Resource files are versioned. Do not commit or push until the user explicitly approves publication.

## Entry points

From this repository root:

- Linux/macOS personal preview: `./bootstrap.sh --profile personal`
- Linux/macOS personal apply: `./bootstrap.sh --profile personal --apply`
- Windows personal preview: `./bootstrap.ps1 -Profile personal`
- Windows personal apply: `./bootstrap.ps1 -Profile personal -Apply`
- Corporate: use its separate approved repository with `--repo-dir DIR` / `-RepoDir DIR`. Corporate apply additionally requires dedicated reviewed target roots, `corporate_target_isolation: verified`, and `--corporate-targets-reviewed` / `-CorporateTargetsReviewed`.

Personal bootstrap discovers supported installed harnesses. Corporate bootstrap never auto-discovers default targets; `SKILLSHARE_CONFIG` does not isolate harness directories. If the corporate repo has no explicit, reviewed target paths under separate native accounts/config roots, stop before sync.

Run later Skillshare commands through the profile wrapper so config, backup, state, and cache remain separated:

```sh
./scripts/skillshare-profile.sh --profile personal -- status --json
./scripts/skillshare-profile.sh --profile personal -- doctor --json
```

Windows:

```powershell
.\scripts\skillshare-profile.ps1 -Profile personal status --json
```

For a corporate repo, use `--repo-dir` with the profile wrapper. It refuses corporate commands until the corporate manifest records verified isolated targets; if the requested profile or approved source is missing, stop and ask.

## Common operations

### Compare this machine with the portable source

Run the profile wrapper with `status --json`, `doctor --json`, `diff --stat`, and `sync --all --dry-run --json`. Read warnings and target paths. Report missing or unsupported targets. Do not write.

### Restore or set up a new machine

1. Read `README.md`, `.portable-environment.yaml`, and `docs/portability.md`.
2. Ask for the profile if not explicit. For personal, obtain the approved personal repository through the authenticated GitHub CLI or the user's existing local clone. For corporate, use only its separate approved source.
3. Inspect OS, package managers, Git, installed harnesses, and current Skillshare config without reading auth files.
4. Preview the bootstrap. It selects only detected, supported targets (not every directory that happens to contain a skills folder), uses merge mode, avoids importing existing files, then previews `sync --all` and separate `sync plugins`. It never installs AI harnesses.
5. Validate with `doctor --json`, `status --json`, `mcp check --json --no-dns`, and `plugin list --json`. A successful CLI exit is not proof that a harness loaded a skill; report target-level output accurately.

### Add a skill to all selected machines

Put it under `skills/<name>/SKILL.md`, validate frontmatter and content, run Skillshare `audit`, then `sync --all --dry-run --json`. Apply `sync --all` after review. Make a local checkpoint with Skillshare `commit` only after checking Git status and excluding secrets. Push only after explicit approval. Use Skillshare's tracked remote source/ref and commit pin where applicable; record the exact revision in the manifest.

### Add a personal-only MCP server

`mcp.yaml` in the repository root is the Skillshare MCP source (`sources.mcp`). Edit it there; do not hand-edit a harness's MCP file.

- Credentials are environment references only (`{fromEnv: VAR}`), never literal values. The values live in the local `~/.config/skillshare/mcp.env` (mode 600), which shell profiles source; assignments must use `export` so child harnesses inherit them. Systemd user services do not read shell profiles: keep the plain `KEY=value` mirror at `~/.config/environment.d/99-skillshare-mcp.conf` (mode 600) updated, refresh the user manager after changes, and use a unit `EnvironmentFile=` drop-in when a service must load it explicitly. `scripts/omp-open-design-setup.sh` automates this for OpenDesign's `COROUTER_API_KEY` and the Herdr drop-in.
- The receiving clients are machine-local: `config.yaml` holds `mcp.targets`, which the bootstrap fills from the harnesses detected on that machine. Never set `targets` on a server in `mcp.yaml`; that would pin one machine's client list for every machine.
- A client that cannot hold an environment reference (`claude-desktop`, `goose`, `junie`, `lmstudio`, `warp`, `antigravity`) blocks the whole sync, so it is never selected. A client whose MCP file is a symlink is skipped, because Skillshare only manages regular files.
- Run `mcp check --json --no-dns`, then `sync mcp --dry-run`, then `sync mcp` through the profile wrapper.
- When a harness already has the server under the same name, the preview shows "adopt" for a matching entry and a conflict for a different one. Adopt it with `mcp import <name> --from <client> --target <client> --replace`, then make the source portable again (PATH-based commands, environment references) and sync; a managed entry follows the source from then on.
- Classify and sanitize each definition before it enters the source. Nothing corporate, and no literal secret, ever goes into this repository.

### Browser control

`skills/chrome-control/SKILL.md` is the reference. Two paths: the OMP browser relay for the user's own signed-in Chrome, and a managed headless Chromium (the `chrome-devtools` MCP server) for everything else.

- The relay needs the extension in the profile of the Chrome that actually runs, its native host registered in the same profile, and the relay daemon up. Check with `browser.targets({app:"relay"})`; re-register the host with `omp browser-relay install --no-chrome` and reload the extension.
- "No omp browser relay found: omp has no relay endpoint to use" means the endpoint file names a pid that no longer owns the socket (the native host re-execs after an omp update). Run the repository's `../../scripts/browser-relay-connect.sh` to republish it; that is a local cache write, not a configuration change.
- The `chrome-devtools` MCP server is launched through the `skillshare-chrome-devtools-mcp` shim, installed by the bootstrap into `~/.local/bin`. Keep the Chrome path out of `mcp.yaml`: the shim resolves it locally.
- Chrome 136 and newer ignore `--remote-debugging-port` for the default user data directory; a CDP attachment to the user's main profile is therefore not available, only to a separate profile.

### Add a plugin or hook

Use Skillshare `plugin discover/add/import` or `hooks add/import`, followed by the corresponding `--dry-run` and sync command. Pin plugin `source_ref` to a reviewed tag or commit when supported. Review code and native permissions. Hooks are executable; do not auto-trust them. Plugin sync is separate from `sync --all` (`sync plugins`). Skillshare's ordinary Git push/pull does not carry the plugin and hook sections held only in local `config.yaml`; either recreate them with reviewed resource-specific commands or stop and document the gap. Never pretend an untracked local declaration is portable.

### Shared steering and instructions

The public, generic source is `extras/shared-steering/AGENTS.md`. Bootstrap registers single-file Skillshare Extras with `append` mode for supported native instruction files; this preserves existing harness instructions. To change the shared text, edit this one source and run `sync extras` through the personal profile wrapper. Use the target's documented instruction filename; don't copy or publish native steering content.

New file-based instruction target: use the extra's documented `--add-target PATH --as FILENAME --mode append` operation after checking that the harness reads that file. Cursor has no global instruction-file target; project `AGENTS.md` remains available.

### Review-loop policy

`skills/review-loop/reviewer-policy.yaml` is the single policy source: if the active model ID or display name contains `deepseek` (case-insensitive), select `kimi-reviewer`; otherwise `defaults.reviewer` selects `deepseek-reviewer`. The rate-limit fallback order starts with `muse-reviewer` (Muse Ember 1.1 on the OpenCode Go free tier, unaffected by the provider's usage allowance), then `minimax-reviewer` and `luna-reviewer`; `minimax-m4-reviewer` remains opt-in. Explicit requests override policy selection. Otherwise, use M4 only after an explicit request. The selected harness must also have the reviewer adapter and provider authentication; OMP enablement remains harness-native. Never auto-upgrade to M4 because a task is complex.

### Make the MiniMax M4 reviewer available

M4 is opt-in and not included in normal sync. Only after an explicit request, preview adding `optional/omp/minimax-m4-reviewer.md` as a Skillshare single-file extra targeting the OMP agent directory; do not copy it manually. Then let the user enable/disable it through OMP's `/agents` UI. Skillshare does not manage OMP's `disabledAgents` state, so never edit that config directly or claim the state was changed.

### Shared memory

Skillshare's `extras memory` stores user-owned Markdown notes; it does not export native session histories or automatic memories. Memory is off in this repo. If the user requests it, run `extras memory init` under the selected profile and keep the source inside that profile's approved store. Use separate corporate memory, and never commit corporate notes or transcripts to the personal repo. Connect agents through Skillshare's reviewed memory-guidance workflow; this does not enable native auto-memory.

### Back up and restore

Before a risky change, run `backup --dry-run`, review, then `backup`. To restore a target snapshot, run `restore <target> --dry-run` and choose a specific backup. To roll back shared source, select a known-good Git commit and preview `sync --all --dry-run --json`; apply only after reviewing. A Skillshare target backup does not roll back the source repo.

### Update from another machine

Run `pull --dry-run` first; inspect repository changes and conflicts. Then use `pull` (which pulls and syncs its configured Git-root scope), followed by `sync --all --dry-run --json` and `sync plugins --dry-run --json`. Apply only after review. “Update to latest” is not the same as restoring a known-good pinned commit.

### Prepare migration

Run `backup --dry-run`, then `backup`; check `status`, `doctor`, Git status, and the resource manifest. Confirm the target profile's repo is available and approved. Exclude `config.yaml`, authentication, caches, backups, sessions, and memory content. Report which harness-specific settings require separate sign-in or native migration.

## Known limits

- Skillshare has no general named-profile command. This setup uses separate repository checkouts and `SKILLSHARE_CONFIG` plus XDG data/state/cache overrides.
- Native auth, session history, and harness memory are not transferable Skillshare resources.
- The official Skillshare installer follows the current CLI release; this repository records the observed upstream release but does not pin the binary.
- No MCP servers, hooks, or plugins are currently approved for this portable baseline.
- Skillshare's normal agent target list does not include OMP. The selected OMP Markdown agents are distributed through the supported `extras` API, not by pretending they are native agent sync targets.
- Corporate setup is intentionally unconfigured until an approved separate source and policy are provided.

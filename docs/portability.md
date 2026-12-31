# Portability, profiles and boundaries

## Native Skillshare mechanisms used

Skillshare is the resource manager and sync engine. This repository uses its normal `skills/` source for the shared administration skill, its Git-root resource layout, `init`, `sync --all`, `sync plugins`, `doctor`, and `status`. OMP's selected agent Markdown files are a documented `extras` use case because Skillshare's native agent-target table does not list OMP. The extra is installed only through `skillshare extras init` / `sync extras`; it does not edit OMP configuration.

Official references:

- [Introduction and Git-backed source](https://skillshare.runkids.cc/docs)
- [Cross-machine sync](https://skillshare.runkids.cc/docs/how-to/sharing/cross-machine-sync)
- [Initialization](https://skillshare.runkids.cc/docs/reference/commands/init)
- [Environment variables](https://skillshare.runkids.cc/docs/reference/appendix/environment-variables)
- [Supported targets](https://skillshare.runkids.cc/docs/reference/targets/supported-targets)
- [Agents](https://skillshare.runkids.cc/docs/understand/agents)
- [MCP](https://skillshare.runkids.cc/docs/reference/commands/mcp)
- [Hooks](https://skillshare.runkids.cc/docs/reference/commands/hooks)
- [Plugins](https://skillshare.runkids.cc/docs/reference/commands/plugin)
- [Extras and shared memory](https://skillshare.runkids.cc/docs/reference/commands/extras)
- [Backup and restore](https://skillshare.runkids.cc/docs/how-to/daily-tasks/backup-restore)

## Export, import, backup and Git scope

- Skills, agents, and extras can be kept in a Git-backed Skillshare resource repository. For a clean machine, the official workflow is `skillshare init --remote <url>` followed by `skillshare sync`; `pull` updates the configured Git-root scope and syncs it.
- Skillshare does **not** provide a general export/import of the complete `config.yaml`. Target paths, selected clients, MCP targets, hooks, plugins, and other host choices are per-machine settings. This repository keeps `config.yaml` out of Git and creates it through `skillshare init`.
- MCP definitions live in the tracked external file `mcp.yaml` through the documented `sources.mcp` setting. `fromEnv` references keep credential values local; receiving-client selection remains machine-specific in `config.yaml` (`mcp.targets`), which the bootstrap fills from the harnesses it detects.
- Two MCP limits are structural, not configuration mistakes. A client that cannot hold an environment reference blocks the whole sync, so `claude-desktop`, `goose`, `junie`, `lmstudio`, `warp` and `antigravity` are never selected. A client whose MCP file is a symlink is skipped, because Skillshare only manages regular files; on the machine where this was written, that is OpenCode, whose `opencode.json` is a symlink into a dotfiles repository and therefore keeps its hand-written MCP list.
- Hooks and plugin declarations are stored in `config.yaml` and do not move with ordinary `push` / `pull`. Their supported import/add/sync commands are resource-specific. `sync plugins` is separate from `sync --all`. No existing hook or plugin declaration is copied until its scope and secrets are reviewed; the MCP definitions were reviewed and are included as `mcp.yaml`.
- `skillshare backup` snapshots managed target content; it is not a complete config or authentication backup. Git is the source-resource rollback mechanism. Skillshare's local backup/restore commands are the target rollback mechanism.
- Remote skills can record tracked source metadata and a `source_ref`; pin tags or commit SHAs where supported. The bootstrap-installed Skillshare binary itself is not version-pinned because its official installer follows the current release.


## Credentials for systemd-launched services

- `~/.config/skillshare/mcp.env` is read by shell profiles and Skillshare wrappers. Every assignment must use `export`; otherwise a shell variable is not inherited by a child harness.
  The optional `search-console` Bing engine uses `BING_API_KEY`; the tracked `mcp.yaml` maps it via `fromEnv`, and `scripts/set-search-console-bing-key.sh` writes the local secret without echoing it. `scripts/check-search-console-bing.sh` checks the mapping, secret presence/mode, Skillshare dry-run and the no-key/dummy-key package path. See `docs/search-console-bing.md`.
- Systemd user services such as `herdr.service` do not read shell profiles. Keep `~/.config/environment.d/99-skillshare-mcp.conf` synchronized as plain `KEY=value` entries (mode 600). After changing a credential, refresh the user manager (`systemctl --user import-environment VAR` from a shell that has it, or log out/in or reboot) and restart the service so it picks up the updated environment.
- To make one service load the file explicitly, add a systemd user drop-in, for example `~/.config/systemd/user/herdr.service.d/10-skillshare-env.conf`:

  ```ini
  [Service]
  EnvironmentFile=%h/.config/environment.d/99-skillshare-mcp.conf
  ```

  Then run `systemctl --user daemon-reload` and restart that service.
- Local model-provider overlays (such as OpenDesign in `~/.omp/agent/models.yml`) must reference environment variables, never literal keys. `scripts/omp-open-design-setup.sh` updates both credential files and installs the Herdr drop-in; `--sync-existing` reconciles the systemd copy and drop-in from `mcp.env` without printing the key.

## Profile model

Skillshare does not expose a general named-profile command. It does support `SKILLSHARE_CONFIG` to select a config file and XDG data/state/cache overrides. This repository uses a separate checkout and ignored `config.yaml` per profile. Bootstrap requires `--profile personal` or `--profile corporate`; it never infers the answer from the machine, working directory, or credentials.

The personal repository is personal-only. A corporate profile must use a separate approved corporate checkout or local directory with its own `repository_profile: corporate` manifest. The bootstrap rejects using this personal repository for the corporate profile. No corporate repository, managed Drive folder, or corporate resources were supplied, so no corporate configuration has been created. Do not point corporate Skillshare at this repository as a shortcut.

`SKILLSHARE_CONFIG` separates Skillshare's own config and XDG overrides separate its local backup/state/cache, but neither automatically isolates harness target directories. Corporate sync therefore fails closed by default: bootstrap does not auto-discover corporate targets. A corporate repository must be separate, and each destination must be an explicitly configured account/config root distinct from personal/default directories. Only after the target paths and organization policy are reviewed may that corporate manifest declare `corporate_target_isolation: verified`; bootstrap also requires the explicit `--corporate-targets-reviewed` flag before applying. If a harness cannot provide a separate profile/config root, keep corporate resources out of that harness's shared target.

For a new corporate checkout, the bootstrap can prepare the Skillshare config with no auto-discovered targets only after the approved target-isolation marker and explicit review flag are present. Add each machine's dedicated targets through Skillshare's documented `target`/account mechanism, inspect `target list --json`, then rerun the bootstrap with the review flag to apply. The config remains local and ignored; it must be reviewed again on every machine.

Harness identity, login, OAuth, native memory, and session history remain owned by each harness. Skillshare does not transfer or isolate them. Use a harness's documented account/config-directory feature where available (for example Codex `CODEX_HOME`, OpenCode `OPENCODE_CONFIG_DIR`, or Pi/OMP `PI_CODING_AGENT_DIR`) and authenticate separately. Bootstrap never copies auth files or changes these environment variables.

Skillshare memory is an optional Markdown-notes extra, not an export of native memory or session transcripts. It is disabled in the portable baseline. If explicitly enabled, initialize it separately inside each profile and keep corporate notes in the approved corporate location. No memory content is committed here.

## Resource matrix

| Resource | Portable status | Cross-machine behavior |
| --- | --- | --- |
| Shared skill | Included | `skillshare` Git root + `sync --all`; all detected supported skill targets |
| Skillshare admin workflow | Included as a shared skill | Available to OMP, OpenCode, Codex and other detected supported skill targets |
| Review workflow | Included as a shared skill | `review-loop` syncs to supported skill targets; agent spawning and model availability remain harness/provider-specific |
| Task manager workflow | Included as a shared skill (`agent-manager`) | Syncs to supported skill targets; uses the terminal adapter for Tern (`tern-delegate`/Git Tasks) or herdr (`hc`/herdr-kanban); issue session comments and the machine-local ledger hold task↔session references; no secrets or transcripts in the repository |
| OMP reviewers | Selected non-sensitive definitions included | Installed with Skillshare `extras`; existing target files are previewed and never force-overwritten |
| Optional MiniMax M4 reviewer | Included, opt-in only | Not synced by bootstrap; requires explicit user request and OMP `/agents` enablement |
| MCP servers | Included as a tracked source (`mcp.yaml`) | `sources.mcp` points at the tracked file; `sync mcp` writes each connection into the clients detected on that machine. Credentials are `fromEnv` references; the values stay in the local `~/.config/skillshare/mcp.env`. Per-client selection stays in the machine-local `config.yaml` (`mcp.targets`) |
| Browser control | Included as a shared skill (`chrome-control`) plus the `chrome-devtools` MCP server | The relay extension and its native host are per-machine registrations and stay outside the repository; the MCP server resolves the Chrome binary locally through the installed shim |
| Hooks | No portable entries | Skillshare supports hooks, but config declarations are not part of ordinary cross-machine Git sync; import/review per profile before applying |
| Skillshare plugins/extensions | No portable entries | Use `plugin import/add`, pin `source_ref` where supported, and run `sync plugins` separately. Native installs/auth remain local |
| Terminal plugins (Tern/Herdr) | Included in `terminal-plugins.yaml` | Not Skillshare plugins: `scripts/terminal-plugins.sh` previews and installs missing ids through `tern plugin install` / `herdr plugin install`; bootstrap runs it for the personal profile. The manager records the installed revision unless `ref:` pins one; plugin-specific setup steps stay manual |
| Rules/instructions | Shared `extras/shared-steering/AGENTS.md` | Append-mode Skillshare Extras connects it to known native instruction files; native steering remains intact; Cursor global settings are not file-managed |
| Shared memory | Disabled; content excluded | Use Skillshare's memory extra with separate profile roots only; never include transcripts |
| Native sign-ins/history | Excluded | Remain independently managed by each harness |

## Conflict and rollback policy

- Bootstrap uses Skillshare `merge` mode, never `--force`.
- A dry-run is required before sync. Conflicts or unowned same-name local files are reported and left in place.
- A personal bootstrap treats an existing default Skillshare config as a conflict and stops. Corporate can use a separate `SKILLSHARE_CONFIG` only after the approved corporate manifest and explicit account-specific target paths pass the isolation gate; it never discovers personal/default targets.
- Skillshare backups protect managed target files. Git restores source resources. For a previous working configuration, check out a known-good repository commit, review `skillshare sync --all --dry-run --json`, then apply. `skillshare restore` restores target snapshots; it does not roll back the source repository.
- `skillshare push` / GitHub publishing is never automatic. Review staged contents for secrets and corporate data first, then ask before pushing. The portable repository's `BOOTSTRAP.md` is the single bootstrap entry document; no Gist is authoritative.

## Bootstrap limitations

The official CLI installer follows the current Skillshare release rather than a pinned binary version. Skillshare's Git sync pins the resource repository commit, but plugins/hooks/config sections in local `config.yaml` are not automatically moved by `push`/`pull`. This repository currently has no such active declarations. New entries must be deliberately added to the portable source using documented Skillshare commands and reviewed for profile scope. Tern and Herdr plugins are tracked separately in `terminal-plugins.yaml` and installed by those terminals' own managers, not by Skillshare.

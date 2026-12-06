# Portable AI environment — Skillshare

This is the **personal** Git source for non-sensitive shared AI resources. It is not a backup of harness state, credentials, sessions, or corporate data.

## State

- Git remote: `https://github.com/mvallebr/ai-environment-portable` (private, default branch `master`). Only reviewed, non-sensitive resources are tracked.
- Skillshare CLI is not installed on this machine yet; the bootstrap installs it from the official installer when you run it with `--apply`.
- The Gist entry point in `gist/AI-Environment-Bootstrap-Skillshare.md` is published as a secret (unlisted) Gist: https://gist.github.com/mvallebr/9ce4f71352481f3ece0d85f0d348fd2e. A secret Gist is not private: anyone with the URL can read it. The Gist page always shows the current revision; the unpinned raw path can lag by a CDN cache, so the published snapshot is pinned at `https://gist.githubusercontent.com/mvallebr/9ce4f71352481f3ece0d85f0d348fd2e/raw/735e1551526d29079e794eccce0f5ee0016b6416/AI-Environment-Bootstrap-Skillshare.md`.
- The repository's machine-local `config.yaml` is ignored by Git. Skillshare target paths, OAuth state, local server credentials, caches and backups remain local.

## Contents

- `skills/skillshare-admin/`: portable administration workflow, synced as a normal Skillshare skill.
- `extras/omp-agents/`: selected personal OMP reviewer definitions. Bootstrap installs them through Skillshare's documented `extras` mechanism only when OMP is present.
- `optional/omp/minimax-m4-reviewer.md`: opt-in source, not synced by default.
- `docs/portability.md`: supported mechanisms, profile boundaries and known gaps.
- `bootstrap.sh` / `bootstrap.ps1`: explicit, repeatable setup for macOS/Linux and Windows PowerShell.
- `.portable-environment.yaml` and `VERSION-INFO.md`: resource scope and version policy.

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

## Why some current local resources are not copied

The existing `collie-walky-talky` skill embeds machine labels, session addresses, and absolute paths into its instructions. Existing MCP definitions and plugins were not classified as personal versus corporate and may contain local commands or credential references. They remain untouched in their native locations; they are not copied here. Skillshare's merge mode and previews preserve unrelated target resources.

The current OMP `image-worker` definition contains a machine-specific output directory and a MiniMax MCP tool dependency; it is excluded. The optional M4 reviewer is retained as an opt-in source, not made active by bootstrap.

## External publishing

The owner approved publishing on 2026-12-06: the private repository above and the secret (unlisted) Gist whose source of truth is `gist/AI-Environment-Bootstrap-Skillshare.md`. A secret Gist is not private: anyone with its URL can read it. Keep the Gist a stable entry point; update it with `gh gist edit <GIST_ID> --filename AI-Environment-Bootstrap-Skillshare.md gist/AI-Environment-Bootstrap-Skillshare.md` after reviewing and committing the repository change.

# Portable AI environment — Skillshare

This is the **personal** Git source for non-sensitive shared AI resources. It is not a backup of harness state, credentials, sessions, or corporate data.

## State

- Git remote: `https://github.com/mvallebr/ai-environment-portable` (public, default branch `master`). It carries only reviewed, non-sensitive resources.
- Skillshare CLI is not installed on this machine yet; the bootstrap installs it from the official installer when you run it with `--apply`.
- Gist entry point (public): https://gist.github.com/mvallebr/17d02c0bc02b241f8f38c4d59c4a0364 — "AI Environment Bootstrap — Skillshare", source of truth `gist/AI-Environment-Bootstrap-Skillshare.md`. Raw snapshot of the published revision: `https://gist.githubusercontent.com/mvallebr/17d02c0bc02b241f8f38c4d59c4a0364/raw/806e49a46f98a35f9f272a651abff9228f88ec74/AI-Environment-Bootstrap-Skillshare.md`. The Gist page always shows the current revision; the unpinned raw path can lag by a CDN cache.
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

The owner approved publishing on 2026-12-06: the public repository above and the public Gist whose source of truth is `gist/AI-Environment-Bootstrap-Skillshare.md`. Both are readable by anyone; neither may carry secrets, corporate content, native memory, sessions, or transcripts. Keep the Gist a stable entry point: after reviewing and committing a repository change, replace the Gist file through the GitHub API (`PATCH /gists/<gist-id>` with the file content), then refresh the revision-pinned raw link recorded above. `gh gist edit` did not apply the change in this environment, and the API refuses to flip an existing secret Gist to public, so visibility changes require a new Gist.

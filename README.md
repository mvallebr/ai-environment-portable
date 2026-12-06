# Portable AI environment — Skillshare

This is the **personal** Git source for non-sensitive shared AI resources. It is not a backup of harness state, credentials, sessions, or corporate data.

## State

- Skillshare CLI is not installed on the current machine yet.
- The local repository has no remote. No external synchronization has been configured.
- The secret-Gist instructions are a draft in `gist/`; nothing has been published.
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

Publishing a private repository and an unlisted (secret) Gist requires the owner's separate approval. A secret Gist is not private: anyone with its URL can read it. The Gist draft intentionally contains a repository URL placeholder until the private repository is approved and created.

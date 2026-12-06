# Version and reproducibility policy

- **Skillshare source:** `https://github.com/runkids/skillshare`.
- **Observed upstream release:** `0.37.1`, read from the official repository README on 2026-12-06.
- **CLI install pin:** none. The official cross-platform installers install the current release; Skillshare's documented installer does not take a release pin. Bootstrap reports the installed version and does not silently upgrade an existing CLI.
- **Portable resource revision:** each local Git commit pins the exact shared resource contents. A remote Git commit will only exist after an approved remote is created.
- **Third-party skill/plugin revisions:** none declared in this initial repository. No external skill source is fetched automatically.
- **MCP, hooks and plugin declarations:** none in the portable baseline. Skillshare stores these in machine-local `config.yaml` unless MCP is explicitly moved to a tracked `sources.mcp` file. Existing local declarations were not copied because they have not been classified.
- **M4 reviewer:** source is versioned in this repository but excluded from normal sync; enabling it requires an explicit request and the OMP `/agents` workflow.

For a known-good restore, check out the desired repository commit, then run the Skillshare preview and sync commands in `skills/skillshare-admin/SKILL.md`. For an upgrade, review the repository diff and Skillshare's `pull --dry-run` / resource checks before applying. Do not equate “latest” with reproducible: update pins deliberately and record the resulting commit.

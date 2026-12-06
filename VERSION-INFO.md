# Version and reproducibility policy

- **Skillshare source:** `https://github.com/runkids/skillshare`.
- **Observed upstream release:** `0.37.1`, read from the official repository README on 2026-12-06.
- **CLI install pin:** none. The official cross-platform installers install the current release; Skillshare's documented installer does not take a release pin. Bootstrap reports the installed version and does not silently upgrade an existing CLI.
- **Portable resource revision:** each Git commit pins the exact shared resource contents; the public remote is `https://github.com/mvallebr/ai-environment-portable`.
- **Review-loop skill:** imported from `https://github.com/2dmurali/review-loop-skill` as the installed snapshot (`skillFolderHash: 7419c79874a955276ddb8f417aa8c110b7260202`, MIT as declared by source), then adapted in this repository. Git commits pin the exact adapted copy.
- **Reviewer policy:** `skills/review-loop/reviewer-policy.yaml` is the central selection control. Its current default alias is `minimax-reviewer` (MiniMax M3.1 in the OMP adapter); MiniMax M4 is opt-in unless deliberately selected as the configured default. Harness adapters and authentication remain harness-specific.
- **Shared steering:** `extras/shared-steering/AGENTS.md` is the single portable baseline, appended to supported native instruction files by Skillshare Extras. Harness-native instructions stay separate.

For a known-good restore, check out the desired repository commit, then run the Skillshare preview and sync commands in `skills/skillshare-admin/SKILL.md`. For an upgrade, review the repository diff and Skillshare's `pull --dry-run` / resource checks before applying. Do not equate “latest” with reproducible: update pins deliberately and record the resulting commit.

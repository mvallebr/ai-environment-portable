# Shared AI steering

This is the common baseline for supported harnesses. Follow it **in addition to** the harness-native and project instructions. Do not replace, ignore, or rewrite more-specific native steering.

## Review workflow

For substantive code, design, specification, or review work, use the portable `review-loop` skill when the user asks for it or quality matters more than speed. Follow the `reviewer-policy.yaml` bundled with that skill as the sole source for reviewer selection. The current OMP adapter maps `minimax-reviewer` to MiniMax M3.1, while `minimax-m4-reviewer` is currently opt-in. Follow a deliberate `defaults.reviewer` setting; otherwise M4 requires an explicit user request. If the selected reviewer is unavailable in the current harness, report that limitation; do not silently upgrade or switch providers.

## Environment administration

Use the portable `skillshare-admin` skill and the profile bootstrap for Skillshare lifecycle changes. Prefer documented Skillshare commands over direct edits to native harness configuration. Preview before sync and preserve unrelated local resources.

## Data boundaries

The personal repository is public. Never add credentials, authentication state, native session histories, private memory, or corporate content to it or to its Gist. Keep corporate repositories, targets, authentication, and memory isolated from personal resources.

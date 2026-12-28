# Shared AI steering

This is the common baseline for supported harnesses. Follow it **in addition to** the harness-native and project instructions. Do not replace, ignore, or rewrite more-specific native steering.

## Review workflow

For substantive code, design, specification, or review work, use the portable `review-loop` skill when the user asks for it or quality matters more than speed. Follow the `reviewer-policy.yaml` bundled with that skill as the sole source for reviewer selection. When the active model ID or display name contains `deepseek` (case-insensitive), the selected reviewer is `kimi-reviewer` (Kimi K3.2 Flash Eco through OpenDesign Go); otherwise the default is `deepseek-reviewer`. `muse-reviewer` (Muse Ember 1.1 on the OpenCode Go free tier, unaffected by the provider's usage allowance) is the first rate-limit fallback. `minimax-m4-reviewer` and `astra-reviewer` (GPT-6.3 Astra at low reasoning on the ChatGPT Plus Codex subscription) remain opt-in unless deliberately selected by policy or requested explicitly. If the selected reviewer is unavailable in the current harness, report that limitation; do not silently upgrade or switch providers.

## Environment administration

Use the portable `skillshare-admin` skill for every Skillshare lifecycle change: bootstrapping, restoring, syncing, comparing, backing up, and rolling back. Run the commands yourself through the repository's profile wrapper (`./scripts/skillshare-profile.sh --profile personal -- <command>`) and report the result in plain language; do not ask the operator to run Skillshare by hand. Prefer documented Skillshare commands over direct edits to native harness configuration. Preview before sync and preserve unrelated local resources.

## Data boundaries

The personal repository is public. Never add credentials, authentication state, native session histories, private memory, or corporate content to it or to its Gist. Keep corporate repositories, targets, authentication, and memory isolated from personal resources.

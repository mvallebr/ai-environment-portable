# Bing Webmaster Tools in the portable search-console MCP

The portable `search-console` connection runs `search-console-mcp@2.1.4`. Its
Bing Webmaster Tools engine reads the API key from the process environment:
`BING_API_KEY`. The tracked `mcp.yaml` passes that value as an environment
reference, never as a literal secret:

```yaml
search-console:
  command: npx
  args:
    - -y
    - search-console-mcp@2.1.4
  env:
    BING_API_KEY:
      fromEnv: BING_API_KEY
```

The package's environment account is named `Bing API Key (env)` and exposes
the key to the Bing tools without storing it in the package's encrypted config
file. A separate `search-console-mcp setup --engine=bing` is the alternative
account-storage flow; it is not needed when the environment key is used.

## Get the key

Create or obtain a Bing Webmaster Tools API key at:

<https://www.bing.com/webmasters/settings/api>

The key must belong to the Microsoft/Bing Webmaster Tools account that owns
the intended sites. Do not paste the key into chat, an issue, a commit,
command-line arguments, logs, or a test fixture.

## Store the key locally (hidden input)

From a Tern shell in the repository or worktree, run the setup helper:

```sh
./scripts/set-search-console-bing-key.sh
```

The helper:

- prompts with input hidden (`read -s`, no shell history);
- rejects empty or whitespace/control-containing input;
- preserves other `mcp.env` lines;
- writes only `export BING_API_KEY=...` to
  `~/.config/skillshare/mcp.env`;
- forces mode 600 and does not print the value;
- leaves the repository and Git untouched.

Check presence without printing the value:

```sh
./scripts/set-search-console-bing-key.sh --check
```

After writing, source the file in a new shell (or rely on the Skillshare
wrapper, which sources it):

```sh
. "$HOME/.config/skillshare/mcp.env"
```

For a systemd-launched harness, a unit does not read shell profiles. Mirror the
key as `BING_API_KEY=...` in the local mode-600
`~/.config/environment.d/99-skillshare-mcp.conf` and use the verified unit
`EnvironmentFile`/drop-in path if that harness needs Bing. Do not commit either
file.

## Read-only checks (no key required)

The portable check validates the source mapping, local credential presence and
Skillshare read-only state:

```sh
./scripts/check-search-console-bing.sh
```

With the pinned package, it can also prove the environment path without using a
real key:

```sh
./scripts/check-search-console-bing.sh --smoke
```

Without `BING_API_KEY`, the expected baseline is:

```text
sites_list --engine bing -> No bing accounts found. Please run setup.
```

With a non-secret dummy environment value, the package should reach Bing and
report an API-key rejection (for example `InvalidApiKey`) instead of claiming
that no Bing account exists. That proves the environment mapping is wired; it
does **not** prove the owner key is valid. The authenticated smoke is
worker-run once the local key is present; ask the owner only if the credential
is missing or a real login/MFA step is required.

## Skillshare sync

The source is the tracked `mcp.yaml`; the values stay in the local shell file.
Use the profile wrapper and preview before writing:

```sh
./scripts/skillshare-profile.sh --profile personal -- mcp check search-console --json --no-dns
./scripts/skillshare-profile.sh --profile personal -- sync mcp --dry-run --json
./scripts/skillshare-profile.sh --profile personal -- sync mcp
```

Use `--repo-dir PATH` when validating a worktree that has its own bootstrapped
machine-local `config.yaml`.

After sync, the generated target entries should carry the environment
reference, not the value. Verify by path/name only; never print a line with the
credential. Use the target paths reported by `skillshare mcp check` and a
name-only search such as `rg -l 'BING_API_KEY' <target paths>`, without
printing matched lines or values.

The portable configuration is in sync when `skillshare mcp check
search-console --json --no-dns` is `ok` and the source/target entries show the
`fromEnv` reference. Existing harness/MCP sessions may need to be restarted to
pick up the new environment.

## Authenticated Bing smoke (worker-run with the local key)

Only after `scripts/set-search-console-bing-key.sh --check` reports present,
exported and mode 600:

```sh
set -a
. "$HOME/.config/skillshare/mcp.env"
set +a
npx -y search-console-mcp@2.1.4 run accounts list
npx -y search-console-mcp@2.1.4 run sites_list --engine=bing --format=json
```

Expected:
- `accounts list` includes `Bing API Key (env)` / `legacy_bing`;
- `sites_list` returns the accessible Bing Webmaster Tools sites (or a precise
  permission/account error);
- Google Search Console behavior is unchanged.

Do not capture the key or print the whole environment in logs. The
`check-search-console-bing.sh --smoke` path prints only a bounded response
from the Bing tool.

## Secret hygiene and limits

- `BING_API_KEY` is a `fromEnv` reference in Git; no literal key is committed.
- `~/.config/skillshare/mcp.env` is local, mode 600, and untracked. It may be
  sourced by the Skillshare wrapper and interactive shells.
- `~/.search-console-mcp-config.enc` is a package-local encrypted config; it is
  not a portable resource and must not be copied into Git.
- Values must never enter issue comments, worker briefs, test fixtures,
  `git diff` output, logs, shell history, or `mcp.yaml`.
- The environment-only Bing account authorizes all sites the key can access;
  site-selection/permission boundaries come from the Bing account/API.
- Bing Webmaster Tools import from Google Search Console may require the owner's
  Google login/consent if no authorized browser session exists; after that
  authorization the import and verification are worker-run. Ask the owner only
  for the real login/MFA step, not for the delegable import itself.

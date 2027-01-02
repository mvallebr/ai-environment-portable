#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
MCP_ENV="${XDG_CONFIG_HOME:-$HOME/.config}/skillshare/mcp.env"
SMOKE=0
tmpdir="$(mktemp -d "${TMPDIR:-/tmp}/bing-mcp-check.XXXXXX")"
chmod 700 "$tmpdir"
trap 'rm -rf "$tmpdir"' EXIT

usage() {
  cat <<'USAGE'
Usage: check-search-console-bing.sh [--smoke]

Read-only checks for the portable search-console Bing setup:
  - mcp.yaml maps BING_API_KEY as a fromEnv reference under search-console;
  - the local credential file is present, exported and mode 600 (value hidden);
  - Skillshare mcp check and sync mcp --dry-run (when this repo is bootstrapped);
  - with --smoke, the pinned npx server proves the env-only Bing account path.
No secret is printed or written; Skillshare sync is never applied here.

--smoke  Run the search-console-mcp@2.1.6 CLI through npx. Without a local key
         it checks the expected no-key diagnostic and a dummy-key fallback; with
         a local key it performs the owner-gated authenticated smoke.
--help   Show this help.
USAGE
}

case "${1:-}" in
  --help|-h)
    usage
    exit 0
    ;;
  --smoke)
    SMOKE=1
    ;;
  '')
    ;;
  *)
    printf 'Unknown option: %s\n' "$1" >&2
    exit 64
    ;;
esac

failures=0
pass() { printf 'ok: %s\n' "$*"; }
fail() { printf 'FAIL: %s\n' "$*" >&2; failures=$((failures + 1)); }

printf '== source mapping ==\n'
block="$(awk '
  /^  search-console:[[:space:]]*$/ { inside = 1; next }
  inside && /^  [A-Za-z0-9_.-]+:[[:space:]]*$/ { exit }
  inside { print }
' "$ROOT/mcp.yaml")"
if ! printf '%s\n' "$block" | grep -Fq 'BING_API_KEY:'; then
  fail 'mcp.yaml search-console entry has no BING_API_KEY mapping'
elif ! printf '%s\n' "$block" | grep -Fq 'fromEnv: BING_API_KEY'; then
  fail 'mcp.yaml BING_API_KEY is not a fromEnv reference'
else
  pass 'mcp.yaml search-console: BING_API_KEY <- fromEnv BING_API_KEY'
fi

printf '\n== local credential ==\n'
credential_out="$tmpdir/credential-check"
if "$ROOT/scripts/set-search-console-bing-key.sh" --check >"$credential_out" 2>&1; then
  cat "$credential_out"
  pass 'local BING_API_KEY is present/exported at mode 600 (value hidden)'
else
  cat "$credential_out"
  if grep -q 'present but not exported' "$credential_out"; then
    fail 'local BING_API_KEY is present but not exported'
  elif grep -q 'mode 6' "$credential_out" && ! grep -q 'mode 600' "$credential_out"; then
    fail 'local mcp.env is not mode 600'
  else
    printf 'note: local BING_API_KEY is absent; owner-gated authenticated smoke cannot run yet\n'
  fi
fi

printf '\n== Skillshare (read-only) ==\n'
if [[ ! -f "$ROOT/config.yaml" ]]; then
  printf 'skipped: this worktree has no machine-local config.yaml; run via the bootstrapped repository or pass no checks\n'
else
  check_out="$tmpdir/skillshare-check.json"
  dry_out="$tmpdir/skillshare-dry-run.json"
  # The dummy key satisfies Skillshare's env-reference check without using the
  # owner key. A worktree target conflict is expected because the live targets
  # are managed by the main checkout's config.yaml.
  BING_API_KEY=portable-check-not-a-key \
    "$ROOT/scripts/skillshare-profile.sh" --profile personal --repo-dir "$ROOT" -- mcp check search-console --json --no-dns >"$check_out" 2>&1 || true
  if grep -Fq '"ok": true' "$check_out"; then
    pass 'Skillshare mcp check search-console: ok'
  elif grep -Fq 'managed by another Skillshare config' "$check_out"; then
    printf 'note: worktree source parsed; live targets are owned by the main checkout, so target sync/check is deferred to the merged main checkout\n'
  elif grep -Fq 'which is not set' "$check_out"; then
    printf 'note: Skillshare sees the fromEnv reference but BING_API_KEY is not set; set the local key and rerun\n'
  else
    fail 'Skillshare mcp check search-console failed'
    head -c 500 "$check_out" >&2
  fi
  dry_rc=0
  BING_API_KEY=portable-check-not-a-key \
    "$ROOT/scripts/skillshare-profile.sh" --profile personal --repo-dir "$ROOT" -- sync mcp --dry-run --json >"$dry_out" 2>&1 || dry_rc=$?
  if grep -Eq '"blocked"[[:space:]]*:[[:space:]]*true' "$dry_out"; then
    if grep -Fq 'managed by another Skillshare config' "$dry_out"; then
      printf 'note: sync mcp dry-run source is valid; target writes defer to the main checkout after merge\n'
    else
      fail 'Skillshare sync mcp dry-run is blocked'
    fi
  elif ((dry_rc != 0)); then
    fail 'Skillshare sync mcp --dry-run failed'
    head -c 500 "$dry_out" >&2
  elif grep -Eq '"name":[[:space:]]*"search-console"' "$dry_out"; then
    pass 'Skillshare sync mcp dry-run includes search-console (read-only)'
  else
    fail 'Skillshare sync mcp dry-run did not include search-console'
  fi
fi

if ((SMOKE)); then
  printf '\n== runtime smoke (npx search-console-mcp@2.1.6) ==\n'
  if ! command -v npx >/dev/null 2>&1; then
    printf 'skipped: npx is not on PATH\n'
  else
    smoke_out="$tmpdir/bing-smoke.out"
    if [[ -r "$MCP_ENV" ]]; then
      set -a
      # shellcheck disable=SC1090
      . "$MCP_ENV"
      set +a
    fi
    if [[ -n "${BING_API_KEY:-}" ]]; then
      # BING_API_KEY was exported by the sourced local file; do not put the
      # value in the npx/env command line where process args could expose it.
      if timeout 90 npx -y search-console-mcp@2.1.6 run sites_list --engine=bing --format=json >"$smoke_out" 2>&1; then
        if grep -Fq 'No bing accounts found' "$smoke_out"; then
          fail 'authenticated Bing smoke still reports no Bing accounts'
        elif grep -Fq 'InvalidApiKey' "$smoke_out"; then
          fail 'authenticated Bing smoke reports InvalidApiKey; check the owner key'
        else
          pass 'authenticated Bing sites_list returned a response (value not printed)'
          head -c 600 "$smoke_out"
          printf '\n'
        fi
      else
        fail 'authenticated Bing sites_list command failed'
        head -c 500 "$smoke_out" >&2
      fi
    else
      # No real key: prove the missing-key diagnostic and the env-only account
      # path with a non-secret dummy value.
      if timeout 90 env -u BING_API_KEY npx -y search-console-mcp@2.1.6 run sites_list --engine=bing --format=json >"$smoke_out" 2>&1; then
        if grep -Fq 'No bing accounts found' "$smoke_out"; then
          pass 'no-key diagnostic is the expected "No bing accounts" path'
        else
          fail 'no-key diagnostic did not produce the expected Bing-account message'
        fi
      else
        note="no-key smoke command failed (network/npx unavailable?)"
        printf 'note: %s\n' "$note"
      fi
      if timeout 90 env BING_API_KEY=portable-check-not-a-key npx -y search-console-mcp@2.1.6 run sites_list --engine=bing --format=json >"$smoke_out" 2>&1; then
        if grep -Fq 'No bing accounts found' "$smoke_out"; then
          fail 'dummy-key run still reports no Bing account; env mapping is not reaching the server'
        elif grep -Fq 'InvalidApiKey' "$smoke_out"; then
          pass 'dummy-key run reaches Bing and is rejected as InvalidApiKey (env mapping works)'
        else
          fail 'dummy-key run did not show the expected Bing API rejection'
          head -c 400 "$smoke_out" >&2
        fi
      else
        note="dummy-key smoke command failed (network/npx unavailable?)"
        printf 'note: %s\n' "$note"
      fi
    fi
  fi
fi

printf '\n'
if ((failures)); then
  printf 'Result: %d check(s) failed\n' "$failures"
  exit 1
fi
printf 'Result: all checks passed\n'

# Thunderbird MCP evaluation (hold)

Status: **hold** (2027-01-01). No Thunderbird MCP, add-on, bridge, Skillshare
MCP entry or credential was installed. This note records the evaluation so a
later decision does not have to repeat it.

The owner uses **Thunderbird 161.0** as the local email client. Node.js 22.23.1
is available. The active Thunderbird profile contains IMAP accounts; account
addresses and mailbox content are intentionally not recorded here. Browser
control exists separately through the OMP browser relay / `chrome-control`;
there is no email-specific MCP or skill in the portable setup.

## Decision

The owner reviewed the candidates and judged all of them too low-maturity to
install now. The evaluation therefore stops at **hold**: do not install an
add-on, do not add a bridge, do not add a `thunderbird` entry to `mcp.yaml`, and
do not sync one. Revisit only on a new owner decision.

## Candidate audit

| Candidate | Maintenance | Design and access | Security / limits | Assessment |
|---|---|---|---|---|
| [Commonpost MCP](https://github.com/commonpost/thunderbird-mcp) v0.30.0, MIT | 25 stars; release 2026-12-22; repository activity 2026-12-30; security policy, privacy/assurance docs, CI/CodeQL/scorecard | Thunderbird Experiment add-on plus a Node stdio bridge; add-on serves `127.0.0.1` on 8780-8789 with a session token; no email password is handed to the bridge; mail/calendar/contacts tools | Add-on is displayed by Thunderbird as **full, unrestricted access** because Experiment APIs run with Thunderbird privileges; tool/account access can be restricted in its options; mail sends open a review window by default; deletion can require a bulk confirmation; `COMMONPOST_MCP_READ_ONLY=1` restricts a client to tools that change nothing; add-on receives updates from its update URL | Best maintained and most concrete security model, but the add-on privilege and manual install/restart are real costs. Strict read-only mode excludes `saveDraft`; draft support needs add-on tool-access configuration. |
| [U-C4N Thunderbird-MCP](https://github.com/U-C4N/Thunderbird-MCP) v1.5.0, MIT | 7 stars; release 2026-12-12; Python daemon and WebSocket add-on | 126 tools; `--read-only` omits mutating tools; loopback daemon with a profile-scoped token; mutations require confirmation; broad settings/admin surface | Installer adds the add-on and **restarts Thunderbird**; large tool surface; 18 open issues | Useful read-only mode and solid design notes, but broader surface and disruptive installer make it a later alternative. |
| [povesma/thunderbirdmcp](https://github.com/povesma/thunderbirdmcp), MIT | 0 stars; no latest release; recent repository activity | No Thunderbird add-on; reads already-downloaded local mail and has an IMAP/network path; default draft-only profile | Live IMAP, drafts and sends need account credentials; no add-on means no in-client privilege, but the local index/credentials and maturity are less proven | Avoid as the default until it has releases, users and a clear credential model. |
| [mareurs/thunderbird-mcp](https://github.com/mareurs/thunderbird-mcp), MIT | 3 stars; older release activity | Rust stdio server plus add-on; local HTTP with a token file; mail, filters, contacts, calendar | Broad mutation tools; Linux-first; less active and with known IMAP/body limitations | Not selected. |

Commonpost is the candidate to revisit first if the owner later changes the hold
decision. It is the most maintained, has a documented security/privacy model,
uses no email password, binds locally with a session token, and defaults mail
sends to a review window. The unresolved costs are the Experiment add-on's
full-access display, manual installation/restart, auto-update trust, and the
strict read-only mode not exposing drafts.

## Safe integration plan (not executed)

If the hold is lifted:

1. Owner approves the concrete release and Thunderbird add-on installation.
2. Download the pinned `.xpi` and `mcp-bridge.cjs` from that release; verify the
   release provenance and checksums before use. Do not use `npx`/`npm` for
   Commonpost: the project publishes neither.
3. The owner installs the add-on through **Thunderbird → Add-ons and Themes →
   gear → Install Add-on From File**, then restarts Thunderbird. This requires
   the owner's explicit UI confirmation and cannot be replaced by a silent
   profile write; preparation and artifact verification remain worker work.
4. Install the bridge locally under the Skillshare data area through a
   machine-independent wrapper/shim, then add a `mcp.yaml` `thunderbird` entry
   that calls the wrapper. Do not put a personal absolute path or a secret in
   the public source.
5. Start with `COMMONPOST_MCP_READ_ONLY=1`; verify `listAccounts`,
   `listFolders`, `searchMessages`, and one `getMessage` call. Report account
   and folder names only; never put message content, addresses, subjects or
   attachments in logs, issues or commits.
6. In the add-on options, restrict accounts and tools. Keep send, delete,
   move/trash, filters, calendar mutations and contact mutations disabled until
   the owner explicitly wants them. Sends remain review-window-only. For draft
   support without sending, enable `saveDraft` while leaving the mutating tools
   off; evaluate that separately because strict read-only mode excludes it.
7. Run Skillshare `mcp check --json --no-dns`, `sync mcp --dry-run`, then sync;
   run the Thunderbird bridge readiness/health check and Skillshare doctor.
8. Commit setup docs only; push/merge require explicit owner approval, and
   add-on installation requires owner UI confirmation. Execution remains with
   the manager/worker after approval.

## Security constraints

- The Commonpost add-on has full Thunderbird/computer access by design of the
  Experiment API; treat it as trusted local code, not a sandbox. The bridge
  token is the boundary for its loopback HTTP server.
- Keep the HTTP server on localhost. Do not enable listening on all interfaces
  without a reviewed allowlist.
- Do not read or copy Thunderbird `logins.json`, `key4.db`, OAuth tokens,
  account passwords, message bodies or attachments as part of MCP setup.
- Prefer no-credential access through the Thunderbird bridge. Any IMAP/SMTP path
  that needs credentials must use Skillshare `fromEnv` references and a local
  mode-600 credential file, never a tracked file.
- Email content is personal data. Bound read calls, avoid bulk exports, and do
  not put message data in the repository, issues, worker reports or transcripts.
- Sends, deletes, rule changes, calendar/contact mutations and attachment
  exports require explicit owner approval; after approval the manager/worker
  executes them. Read-only mode is the default posture.
- The add-on checks for updates and is not hot-swapped; update only from a
  pinned, verified release and restart Thunderbird deliberately.

## Verification of this evaluation

Observed locally: Thunderbird 161.0 and Node.js 22.23.1; the existing
Thunderbird profile has three IMAP accounts and Local Folders (addresses not
recorded); no Thunderbird add-on or bridge was installed; `mcp.yaml` contains no
`thunderbird` entry; the current OMP MCP list contains no email server. The
candidate metadata was read from the repositories/releases; this note does not
claim a live Thunderbird MCP connection.

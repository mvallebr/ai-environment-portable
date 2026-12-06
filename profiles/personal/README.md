# Personal profile

This repository is the personal profile's source. Its contents must remain non-sensitive and must never receive corporate resources, credentials, shared memory, or session histories.

`bootstrap.sh --profile personal` / `bootstrap.ps1 -Profile personal` uses this repository's own ignored `config.yaml` and separates Skillshare backup/state/cache directories for the personal profile.

Harness authentication and native memory remain in their own harness-managed directories and are not copied by Skillshare.

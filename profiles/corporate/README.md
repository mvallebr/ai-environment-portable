# Corporate profile boundary

This personal repository intentionally contains no corporate configuration or resources. Do not add corporate files here; `.gitignore` excludes this directory except for this boundary notice.

A corporate setup requires a separate organization-approved local checkout, private repository, or managed-drive location with its own `.portable-environment.yaml` declaring `repository_profile: corporate`, its own Skillshare `config.yaml`, and separate state/cache roots. Do not create a remote or sync corporate data until the organization's policy and the user's approval allow it.

The corporate manifest may declare `corporate_target_isolation: verified` only after each Skillshare target has been reviewed to use a dedicated native harness account/config root. Corporate bootstrap does not auto-discover harnesses. Its `--apply` mode additionally requires `--corporate-targets-reviewed`; if targets are not separate from personal/default directories, do not set the marker or sync.

No corporate source or policy was provided, so the profile is not initialized. The bootstrap fails closed rather than using the personal repository as a fallback.

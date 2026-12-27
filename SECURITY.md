# Security policy

## Supported versions

The `master` branch is supported. Security fixes are applied to the default branch; there are no long-term support release lines.

## Reporting a vulnerability

Do not disclose security vulnerabilities in public GitHub issues.

Please report privately through GitHub's private security advisory workflow for
this repository when available, or contact the maintainer through the channels
listed on <https://github.com/hieudoanm>.

Include reproduction steps, affected versions or commits, platform details, and
any relevant logs with secrets and personal data removed.

## Security posture

This repository is a personal shell toolkit — scripts run with the full
privileges of the invoking user:

- destructive operations (file deletion, force-push, mass git mutations) must
  be explicit, opt-in and confirm before acting;
- never embed credentials, tokens or machine-specific secrets in scripts;
- scripts must be safe to re-run (idempotent) and fail loudly.

## Sensitive areas

Extra review is required for changes involving:

- `rm -rf`, `git push --force`, and other destructive operations;
- eval or dynamic command construction from external input;
- anything touching `~/.ssh`, keychains or credential stores.

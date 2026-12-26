# Contributing to OpenShell

Thanks for your interest! OpenShell is a personal shell toolkit — a modular
Bash function library plus standalone utility scripts. Keep changes small,
portable, and defensive.

## Development setup

```bash
git clone https://github.com/hieudoanm/open.shell
cd open.shell

make -C packages/bash lint     # bash -n syntax check
make -C packages/bash build    # lint + regenerate bundle
bash -n packages/shell/*.sh    # syntax-check standalone scripts
```

## Ground rules

- **POSIX-leaning Bash**: scripts must pass `bash -n`; prefer portable
  constructs and quote every expansion. No unguarded `rm -rf`, no eval of
  untrusted input.
- **Modular library**: `packages/bash` functions are namespaced and
  single-purpose; the bundle is generated — edit the sources, not the
  generated output.
- **Standalone scripts** in `packages/shell` must be self-contained, idempotent
  where possible, and safe to re-run.
- **No secrets**: never commit tokens, credentials, or machine-specific paths;
  read them from the environment.
- **macOS-first**: system-chore scripts may target macOS, but degrade
  gracefully or guard with platform checks on other systems.
- **Commits**: keep messages short and imperative.

## Pull requests

1. Fork and branch from `master`.
2. Run the validation commands above.
3. Open a PR with a clear title and a short explanation of the _why_.

## Reporting issues

Use the [issue tracker](https://github.com/hieudoanm/open.shell/issues).
Include your shell version (`bash --version`) and OS — shell behaviour differs
across environments.

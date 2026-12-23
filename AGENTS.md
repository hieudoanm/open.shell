# AGENTS.md

Guide for coding agents working in this repository.

## Overview

`open.shell` is a personal shell toolkit in Bash:

- `packages/bash/` — modular function library bundled into a single
  `generated/bundle.bash`
- `packages/shell/` — standalone executable utility scripts

## Layout

- `packages/bash/sources/*.bash` — one module per file; each defines Bash
  functions only. `generate.sh` concatenates them (sorted, `#!/bin/bash`
  shebang stripped) into `generated/bundle.bash`.
- `packages/bash/Makefile` — `make lint` (`bash -n` on every file),
  `make format` (`shfmt -w` when installed), `make run`/`make build`
  (regenerate the bundle).
- `packages/bash/scripts/install.sh` — downloads the published bundle.
- `packages/shell/*.sh` — standalone scripts, each self-contained.

## Conventions

- Bash scripts start with `#!/usr/bin/env bash` (or `#!/bin/bash` where the
  file already uses it) and `set -euo pipefail` (`-E` in `packages/shell`).
- `sources/*.bash` files must be safe to concatenate: function definitions
  and comments only — no top-level side effects, no `exit`, no unguarded
  execution.
- **`generated/bundle.bash` is generated — never edit it by hand.** After
  changing anything in `sources/`, run `make -C packages/bash run` and commit
  the regenerated bundle.
- Keep scripts portable where practical (macOS-first, but don't break Linux);
  prefer `command -v` over hard-coded paths.
- No secrets, tokens, or machine-specific absolute paths in committed files.
- Conventional Commits; no AI/agent attribution in commit messages.

## Validation

```sh
make -C packages/bash lint     # bash -n syntax check
make -C packages/bash build    # lint + regenerate bundle
bash -n packages/shell/*.sh    # syntax-check standalone scripts
```

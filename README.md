# OpenShell

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Personal shell toolkit — a modular Bash function library plus a collection of
standalone utility scripts for git, GitHub, and macOS system chores.

## Usage

### Bash bundle

```sh
make -C packages/bash build                 # lint + regenerate bundle
source packages/bash/generated/bundle.bash  # load all functions
```

`scripts/install.sh` inside `packages/bash` downloads the published bundle.

### Standalone scripts

```sh
./packages/shell/git-sync.sh [dir] [--dry-run]
./packages/shell/github-stats.sh
```

Every script documents its usage in a header comment — run `--help` or read
the top of the file.

## License

MIT — see [LICENSE](LICENSE).

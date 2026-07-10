# Dotfiles Refactor Design

**Date:** 2026-07-10

## Purpose

Refactor the public dotfiles repository into a safer, easier-to-understand GNU Stow package without changing its personal, playful character. The work fixes verified Bash helper defects, replaces risky or colliding aliases, makes installation safer for public users, removes the Alacritty and Kitty configurations, and adds repeatable local verification.

The implementation will use a safety-first sequence: establish tests, change one behavior or boundary at a time, and run focused verification after every phase.

## Approved decisions

- Keep the repository as one Stow package installed with `stow .`.
- Target Debian/Ubuntu as the active environment.
- Retain Arch, openSUSE, and Fedora package-manager examples as commented blocks.
- Allow controlled breaking alias changes instead of compatibility wrappers.
- Treat the current working-tree changes as the desired baseline.
- Add a local verification script and tests, but no CI workflow.
- Remove `.config/alacritty/`, `.config/kitty/`, and `.bashrc.d/kitty.sh` completely.
- Keep Fastfetch, but do not run it automatically during shell startup.
- Move Git identity out of the public tracked configuration.
- Preserve the existing playful and enthusiastic README tone.

## Scope

The design covers Bash loading, environment setup, helper functions, aliases, Debian/Ubuntu package shortcuts, Flatpak shortcuts, tool-install helpers, Fastfetch, Git configuration, Stow safety, local tests, and repository documentation.

It does not add support for another shell, automatic distribution detection, CI, terminal-emulator configuration, secret management, or an automated dependency installer.

## Target repository structure

```text
.bashrc
.bashrc.d/
├── 10-environment.sh
├── 20-functions.sh
├── 30-aliases-core.sh
├── 40-aliases-system.sh
├── 50-distro-aliases.sh
├── 60-flatpak-aliases.sh
├── 70-tools.sh
└── 90-local.sh.example
.config/
└── fastfetch/
    └── config.jsonc
docs/
└── superpowers/
    └── specs/
scripts/
└── check
tests/
├── functions.bats
└── loading.bats
.gitconfig
.gitignore
.stow-local-ignore
README.md
LICENSE
```

`.stow-local-ignore` will exclude project-only content such as `.git`, `docs`, `scripts`, `tests`, and the local override example from the Stow target. `.gitignore` will ignore the real `.bashrc.d/90-local.sh` while allowing the example to remain tracked.

## Bash loading architecture

`.bashrc` will only:

1. return immediately for non-interactive shells;
2. configure the prompt and any small top-level interactive defaults;
3. source readable `*.sh` files from `.bashrc.d` in lexical order.

The numbered modules establish this data flow:

```text
interactive Bash
→ environment
→ functions
→ core aliases
→ system aliases/functions
→ Debian/Ubuntu package aliases
→ Flatpak aliases
→ tool helpers
→ optional local override
```

The loader must not source backup files, examples, editor artifacts, or arbitrary regular files. Its loop variable must not reuse a generic user variable such as `sh`.

### Module responsibilities

- `10-environment.sh`: guarded NVM setup and future environment-only settings.
- `20-functions.sh`: public helper functions and `_dotfiles_`-prefixed private helpers.
- `30-aliases-core.sh`: simple, safe shell, navigation, and file aliases.
- `40-aliases-system.sh`: systemd, networking, and WireGuard helpers.
- `50-distro-aliases.sh`: active Debian/Ubuntu aliases and commented examples for the other distributions.
- `60-flatpak-aliases.sh`: Flatpak-specific aliases.
- `70-tools.sh`: guarded helpers for installing or updating Codex, OpenCode, and Pi.
- `90-local.sh`: optional untracked machine-specific overrides, always loaded last.

## Shell-state and error-handling rules

Sourced modules must not enable `errexit`, `nounset`, `pipefail`, change global `IFS`, leave traps installed, change the caller's `umask`, or leave `noclobber` enabled. Functions must use explicit return paths and keep state local or inside a subshell.

Internal calls will use `command` or `builtin` when user aliases could otherwise change behavior. Functions will not use `eval`. Privileged actions must be obvious from the helper name, documentation, and command body.

Private helper names use the `_dotfiles_` prefix to reduce collisions in the interactive namespace.

## Function contracts

### `bak FILE`

- Accept exactly one readable, regular, non-symlink file.
- Create `FILE.bak`; on collision create `FILE.bak.1`, then `.2`, and so on.
- Never overwrite an existing file, directory, or symlink.
- Preserve file bytes, mode bits, and timestamps; preserve ownership where the operating system permits it.
- Use collision-safe creation and distinguish a collision from other filesystem errors.
- Remove every temporary file on success, failure, or interruption.
- Return non-zero and create no backup when validation or copying fails.
- Leave traps, options, `IFS`, and `umask` exactly as found.

### `mkcd DIR`

- Accept exactly one argument.
- Reject an existing non-directory.
- Create missing parent directories.
- Change to the requested directory only after successful creation.
- Stop at the first error and return non-zero.
- Never attempt implicit cleanup after a failed `cd`.

### `cl [DIR]`

- Default to the current directory when no argument is given.
- Change directory, list its direct contents, and report direct file and directory counts.
- Prefer `eza`, then `exa`, then GNU `ls`.
- Return non-zero when `cd` fails; a listing failure produces a clear warning without corrupting shell state.
- Use one counting implementation appropriate for the documented Debian/Ubuntu target.

### `ch PATTERN`

- Accept exactly one literal pattern.
- Search Bash history without treating a leading dash as an option.
- Distinguish a successful match, no matches, and an execution failure.
- Preserve the actual pipeline status before branching on it.

### Other functions

- `count_files [DIR]`: count files below a directory robustly.
- `public_ip`: use HTTPS and clear curl error handling.
- `open_ports`: use `ss` rather than legacy `netstat`.
- `services_active`, `services_all`, and `services_running`: implement the distinct states promised by their names.
- `wg_up [INTERFACE]` and `wg_down [INTERFACE]`: default to `wg0`, allow an explicit override, and make required privilege escalation visible.

## Alias design

Aliases are limited to transparent, safe textual shortcuts. Parameterized commands, network calls, privileged operations, destructive behavior, and commands with meaningful error handling are functions instead.

The following migration is intentional:

| Old name | Target behavior |
|---|---|
| `md='make_cd'` | remove; call `mkcd` |
| `.='cd ..'` | remove to restore the source builtin |
| `..='cd ../..'` | change to `..='cd ..'` |
| `...='cd ../../..'` | change to `...='cd ../..'` |
| `sl='ln -s'` | replace with `lns='ln -s --'` |
| `rd='rm -rf'` | remove |
| `nano='sudo nano'` | remove |
| `vim='sudo vim'` | remove |
| `count` | replace with `count_files` |
| `myip` | replace with `public_ip` |
| `openports` | replace with `open_ports` |
| service aliases | replace with the three service functions |
| `wgup`, `wgdown` | replace with `wg_up`, `wg_down` |

Debian/Ubuntu aliases use an explicit namespace:

```text
apt-update
apt-upgrade
apt-install
apt-remove
apt-autoremove
apt-search
apt-info
apt-list
apt-clean
```

The active aliases must not shadow general commands such as `install`, `info`, `list`, `search`, or `remove`. Commented Arch, openSUSE, and Fedora examples follow the same package-manager prefix convention.

## Tool helpers and NVM

The current NVM setup remains optional and guarded by file existence checks. Systems without NVM must start Bash without warnings.

The current `installcodex`, `installopencode`, and `installpi` intentions become `install_codex`, `install_opencode`, and `install_pi` functions in `70-tools.sh`. Because package names and supported installation methods change, implementation must verify each command against its current primary documentation instead of copying stale aliases. An npm-based helper checks for `npm`; a helper using another supported method checks that method's prerequisite and reports a clear error when it is unavailable. Tests stub every external command and never install software.

## Public Git configuration

The tracked `.gitconfig` must not contain a person's name or email. It will include an optional local file:

```ini
[include]
    path = ~/.gitconfig.local
```

Before removing identity from the tracked file on the maintainer's machine, the implementation must inspect `~/.gitconfig.local`. It must never overwrite an existing file. If the file is absent, implementation pauses for approval to create it with:

```ini
[user]
    name = Fredrik Siesing
    email = 4631265+siesing@users.noreply.github.com
```

If approval to create the local file is not granted, implementation stops this migration step and gives the user the exact manual command or contents instead. The migration succeeds only when `git config --show-origin --get-regexp '^user\.(name|email)$'` confirms the same effective identity from the local file. Public README instructions explain how every user supplies their own identity.

## Fastfetch

Fastfetch remains tracked but is not invoked from `.bashrc`. The hard-coded Fedora logo is removed so Fastfetch can detect the current distribution. The public-IP module is removed from the default configuration because it performs an external request; README may show it as an optional customization. Existing presentation and local-only modules remain unless validation identifies an incompatible option.

## Removed terminal configuration

The implementation deletes:

- `.config/alacritty/alacritty.toml` and its parent directory;
- `.config/kitty/kitty.conf` and its parent directory;
- `.bashrc.d/kitty.sh`.

No replacement terminal configuration is added.

## README and repository guidance

README will keep its current playful, enthusiastic voice while becoming more precise and safer. It will cover:

1. purpose and supported environment;
2. required and optional dependencies;
3. safe Stow simulation and installation;
4. local Git identity setup;
5. Bash module loading order;
6. alias and function reference;
7. migration from old alias names;
8. machine-local overrides;
9. local verification;
10. uninstall and troubleshooting.

Instructions will tell users to back up conflicting files rather than simply remove them. `.gitignore` will retain generic OS, editor, cache, temporary, backup, and local-config patterns. Repository-specific agent files such as `AGENTS.md` and `CLAUDE.md` will not be ignored; personal exclusions belong in `.git/info/exclude`.

## Local verification design

`scripts/check` is the single local entry point. It installs nothing. Missing required tools produce actionable messages and a non-zero status.

The script runs, in order:

1. `git diff --check`;
2. `bash -n` on all shell files;
3. ShellCheck;
4. `shfmt -d`;
5. the Bats suite;
6. tracked Git-config parsing;
7. Fastfetch configuration validation with Fastfetch's parser;
8. `stow --simulate --verbose .`;
9. an assertion that project-only paths would not be linked into the target directory.

No GitHub Actions or other CI configuration is added.

### Test isolation

Tests use temporary directories and a temporary `HOME`. They do not access the network, invoke `sudo`, modify real dotfiles, install packages, or rely on NVM, WireGuard, Flatpak, `eza`, or `exa`. External programs are stubbed where behavior must be observed.

### Required Bats coverage

- `bak`: normal backup, repeated backups, missing source, symlink source, pre-existing symlink destination, spaces in names, copy failure, cleanup, exit status, and unchanged shell state.
- `mkcd`: success, incorrect argument counts, existing regular file, creation failure, and `cd` failure.
- `cl`: default directory, explicit directory, missing directory, listing fallback, and direct counts.
- `ch`: match, no match, and pipeline failure in an interactive Bash fixture.
- loader: only `*.sh`, lexical numeric order, optional local override last, and no generic loop-variable leak.
- aliases: required new names exist; removed or colliding names do not.
- distro configuration: Debian/Ubuntu aliases are active; other distro definitions remain commented.
- module safety: sourcing a module does not change options, traps, `IFS`, or `umask`.

## Implementation sequence

1. Record the initial working-tree diff and protect all existing user changes.
2. Add the local check harness and failing regression tests for verified defects.
3. Correct helper functions until focused tests pass.
4. Introduce the numbered module structure and loader tests.
5. Apply the alias policy and distro namespace.
6. Integrate NVM, WireGuard, and guarded tool functions.
7. Migrate Git identity without changing the maintainer's effective identity.
8. Make Fastfetch distribution-neutral and network-free by default.
9. Remove Alacritty, Kitty, and the Kitty alias module.
10. Add Stow exclusions and verify simulation output.
11. Rewrite README in its established tone.
12. Run the complete verification chain and inspect the final diff.

Each phase must have a focused verification command and a logical commit boundary. The later implementation plan will split these phases into small tasks with exact files, commands, expected failing evidence, and expected passing evidence.

## Definition of done

- `scripts/check` exits with status 0.
- Every Bats test passes.
- A new interactive Bash starts without warnings both with and without optional tools.
- Sourcing modules leaves caller shell state unchanged.
- No active alias shadows a central command or Bash builtin identified in this design.
- `stow --simulate --verbose .` includes only intended dotfiles.
- Project documentation and tests are excluded from the Stow target.
- The tracked `.gitconfig` contains no personal identity.
- The maintainer's effective local identity remains `Fredrik Siesing <4631265+siesing@users.noreply.github.com>`.
- Fastfetch performs no public-IP lookup by default and is not run at shell startup.
- Alacritty and Kitty content is absent.
- README documents installation, migration, verification, local customization, and removal in its existing playful tone.
- The final Git diff contains only approved changes and preserves all pre-existing user work.

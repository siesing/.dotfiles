# .dotfiles

Behold: a small treasure trove of Bash helpers and Linux configuration,
ready to make a Debian or Ubuntu terminal feel like home.

> :heart: **Remember Sharing Is Caring**

## What is in the treasure chest?

The repository contains a modular `.bashrc`, tested helper functions,
Debian/Ubuntu and Flatpak aliases, Fastfetch configuration, and a public
Git configuration.

## Requirements

- Use Bash on Debian or Ubuntu. The helpers rely on GNU coreutils,
  findutils and grep for options such as `ln -T` and `find -printf`.
- Installation and maintenance use Git and GNU Stow.
- Verification uses Bats 1.5 or later, ShellCheck, shfmt with Bats support,
  and Fastfetch.
- Optional commands use rsync, curl, iproute2, systemd, sudo, wireguard-tools,
  Flatpak, NVM, eza or exa.

## Safe installation

    git clone https://github.com/siesing/.dotfiles.git "$HOME/.dotfiles"
    cd "$HOME/.dotfiles"
    stow --simulate --verbose .

The location matters: from `$HOME/.dotfiles`, Stow's default target is
`$HOME`, so the symlink magic lands where intended.
Back up and inspect conflicts. If the preview looks right, give the
dotfiles a high-five:

    stow .

## Give Git your own identity

    git config --file ~/.gitconfig.local user.name "Your Name"
    git config --file ~/.gitconfig.local user.email "you@example.com"

## Bash loading order

Interactive Bash reads `~/.alias` if available, then sources readable
`~/.bashrc.d/*.sh` files in lexical order. The two-digit prefixes put
environment setup first, followed by helpers, aliases and integrations.
After pulling new modules, preview and rerun Stow as shown above, then
open a new Bash session. Stow links each module individually.

Use `bash_reload` to replace the current interactive shell after editing
your configuration. It checks startup syntax and refuses to restart while
jobs remain. Shell-local variables, functions and aliases will be lost
unless your startup files define them again.

## Alias and function highlights

- `cd` runs `cl`, which follows physical paths, lists the directory and
  counts its immediate entries. Bare `cd` lists the current directory.
  Use `builtin cd` to go home or `builtin cd DIR` to skip the listing.
- `mkcd DIR` creates and enters a directory. `count_files DIR` counts
  regular files recursively, including hidden files.
- `bak FILE` creates a numbered backup on collision. `ch TEXT` searches
  history for literal text.
- `public_ip` queries ipinfo.io, `open_ports` runs `ss`, and `wg_up` and
  `wg_down` use sudo to manage WireGuard (default interface `wg0`).

## Package shortcuts

[`50-apt-aliases.sh`](.bashrc.d/50-apt-aliases.sh) defines the `a` shortcuts
for Debian and Ubuntu. For example, `ainstall git` runs `sudo apt install git`.
[`60-flatpak-aliases.sh`](.bashrc.d/60-flatpak-aliases.sh) uses `f` for Flatpak.

| Alias | Command |
| --- | --- |
| `aupdate` | `sudo apt update` |
| `aupgrade` | `sudo apt upgrade` |
| `ainstall` | `sudo apt install` |
| `aremove` | `sudo apt remove` |
| `aautoremove` | `sudo apt autoremove` |
| `asearch` | `apt-cache search` |
| `aclean` | `sudo apt clean` |
| `ainfo` | `apt-cache show` |
| `alist` | `apt list --installed` |

## Migrating from older aliases

- Use `mkcd` instead of `md` and `lns` instead of `sl`.
- Use `count_files`, `public_ip`, and `open_ports` instead of their old aliases.
- Use `wg_up` and `wg_down` instead of `wgup` and `wgdown`.
- Replace the old `apt-` prefix with `a`. For example, `apt-install` becomes
  `ainstall` and `apt-autoremove` becomes `aautoremove`. Open a new shell
  to clear the old aliases.
- The dangerous `rd` and root editor aliases are gone.
- `..` now goes up one directory and `...` goes up two.

## Machine-local overrides

Put local settings in `~/.bashrc.d/90-local.sh`. The repository ignores
this file in Git. It loads after all bundled modules. Any additional
`.sh` files that sort later can override it.

## Check everything

    ./scripts/check

## Uninstall

    stow --simulate --delete --verbose .
    stow --delete .

## Troubleshooting

Start with `./scripts/check` and read the first failure. Optional tools
are guarded, so missing NVM or Flatpak must not break startup.

Ready for a joyride? Buckle up and open a new terminal! :tada:

# .dotfiles

Behold: a small treasure trove of Bash helpers and Linux configuration,
ready to make a Debian or Ubuntu terminal feel like home.

> :heart: **Remember Sharing Is Caring**

## What is in the treasure chest?

The repository contains a modular `.bashrc`, tested helper functions,
Debian/Ubuntu and Flatpak aliases, Fastfetch configuration, and a public
Git configuration. Other distro examples remain commented.

## Requirements

Required at runtime: `bash`.
Installation and maintenance use `git` and GNU `stow`.
Verification uses `bats`, `shellcheck`, `shfmt`, and `fastfetch`.
Optional helpers use `rsync`, `curl`, `iproute2`, `wireguard-tools`,
`flatpak`, `nvm`, `npm`, `eza`, or `exa`.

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

`.bashrc` loads readable `~/.bashrc.d/*.sh` files in numeric order:
environment, functions, core aliases, system helpers, package aliases,
Flatpak aliases, tool installers, and finally a local override.

## Alias and function highlights

Try `mkcd`, `cl`, `bak`, `ch`, `count_files`, `public_ip`,
`open_ports`, `wg_up`, and `wg_down`. Debian commands use explicit
names such as `apt-update`, `apt-install`, and `apt-autoremove`.

## Migrating from older aliases

- Use `mkcd` instead of `md` and `lns` instead of `sl`.
- Use `count_files`, `public_ip`, and `open_ports` instead of their old aliases.
- Use `wg_up` and `wg_down` instead of `wgup` and `wgdown`.
- Use `apt-*` names instead of generic package aliases.
- The dangerous `rd` and root editor aliases are gone.
- `..` now goes up one directory and `...` goes up two.

## Machine-local overrides

Put local settings in `.bashrc.d/90-local.sh`. The file is ignored by
Git and loads last; `90-local.sh.example` explains the boundary.

## Check everything

    ./scripts/check

## Uninstall

    stow --simulate --delete --verbose .
    stow --delete .

## Troubleshooting

Start with `./scripts/check` and read the first failure. Optional tools
are guarded, so missing NVM or Flatpak must not break startup.

Ready for a joyride? Buckle up and open a new terminal! :tada:

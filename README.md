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
  findutils, awk, GNU sed and grep for options such as `ln -T` and `find -printf`.
- Installation and maintenance use Git and GNU Stow.
- Verification uses Bats 1.5 or later, ShellCheck, shfmt with Bats support,
  GNU tar, gzip and Fastfetch.
- Optional commands use rsync, curl, iproute2, systemd, sudo, wireguard-tools,
  Flatpak, lsblk (util-linux), eza or exa.
- File searches use GNU find and either ripgrep or GNU grep. Archive
  extraction uses GNU tar and the corresponding compression tools (gzip,
  bzip2, xz or zstd). Install `libarchive-tools` for `bsdtar` to read ZIP,
  7z and supported RAR archives.

## Safe installation

    git clone https://github.com/siesing/.dotfiles.git "$HOME/.dotfiles"
    cd "$HOME/.dotfiles"
    stow --dir="$PWD" --simulate --verbose --target="$HOME" home

Only the `home/` package is installed. Always run these commands from the
checkout root so Stow reads `.stowrc` and creates individual file links.
Back up and inspect conflicts before applying the preview.

    stow --dir="$PWD" --target="$HOME" home

## Updating an existing installation

### Migrating from the old root package

If you installed with `stow .`, **before pulling this layout change**, back
up machine-specific files such as `90-local.sh` outside the checkout.
Check for linked directories with `ls -ld ~/.bashrc.d ~/.config ~/.config/fastfetch`.
Preview removal from the old checkout and inspect every affected link.

    stow --dir="$PWD" --simulate --verbose --delete --target="$HOME" .
    stow --dir="$PWD" --delete --target="$HOME" .

Then update the checkout and follow the installation steps above. Restore
local files under the real directories in your home and open a fresh shell.
If you already updated, inspect any dangling links with `readlink` and
remove only links that still point at the old checkout paths before installing.
The new root ignores all paths for `stow .`.

### Updating the home package

After pulling changes, preview removal of stale links and installation of
new files. Check the preview before applying it.

    stow --dir="$PWD" --simulate --verbose --restow --target="$HOME" home
    stow --dir="$PWD" --restow --target="$HOME" home

## Give Git your own identity

Use `--file ~/.gitconfig.local` for machine-specific settings. Git follows
the Stow link when writing with `--global`, which can change the tracked
configuration. Review its diff before committing.

    git config --file ~/.gitconfig.local user.name "Your Name"
    git config --file ~/.gitconfig.local user.email "you@example.com"

## Bash loading order

Interactive Bash reads `~/.bash_aliases` and `~/.alias` if available, then sources readable
`~/.bashrc.d/*.sh` files in lexical order. The two-digit prefixes put
history and completion first, followed by helpers, aliases and integrations.
Modules numbered 10 through 89 load with alias expansion disabled so
existing aliases cannot break function definitions. Local overrides
such as `90-local.sh` use the shell's usual alias settings.

| Module | Purpose |
| --- | --- |
| `15-shell.sh` | Append history and load system Bash completion when available |
| `20-functions.sh` | Shared helpers, navigation, backups and history |
| `25-files.sh` | Extraction, file counts and searches |
| `30-aliases-core.sh` | Everyday shortcuts |
| `35-disk.sh` | Disk usage and file sizes |
| `40-aliases-system.sh` | Services, logs and power controls |
| `45-network.sh` | Addresses, ports and WireGuard |
| `50-apt-aliases.sh`, `60-flatpak-aliases.sh` | Package shortcuts |
| `65-git.sh` | Git reporting for dot_status |
| `80-integrations.sh` | Bash reload |
| `85-dotfiles.sh` | Diagnosis, checks, status and help |
| `90-local.sh` | Optional local overrides |

History ignores consecutive duplicates and commands starting with a space.
Bash keeps 10,000 entries in memory and 20,000 lines on disk. Set overrides in
`~/.bashrc.d/90-local.sh`.

## Managing your installation

Run these commands from any directory. They use the checkout that supplied
the loaded module, including when Stow linked it from a Git worktree.

- `dot` enters the checkout and lists it with `cl`. Use `command dot` for Graphviz.
- `dot_help` lists [bundled commands](docs/commands.txt). Try
  `dot_help network`, `dot_help disk` or `dot_help port_info`.
- `dot_doctor` checks tool availability and installed Stow links. Missing
  required tools or incorrect links cause a nonzero exit. Optional tools
  are advisory.
- `dot_status` shows Git changes and the last fetched upstream status,
  then previews Stow changes against your home directory. It does not
  fetch or apply changes.
- `dot_check` runs the full `scripts/check` suite.

Use `bash_reload` to replace the current interactive shell after editing
your configuration. It checks startup syntax and refuses to restart while
jobs remain. Shell-local variables, functions and aliases will be lost
unless your startup files define them again.

## Files, disk and system commands

| Example | Result |
| --- | --- |
| `up 3` | Ascend three levels and list the destination with `cl`. Defaults to one level. |
| `fdir cache ~` | Find directory names containing text, ignoring case. |
| `empty_dirs ~/Downloads` | List empty directories recursively. |
| `broken_links ~/.config` | List broken symbolic links without removing them. |
| `extract backup.tar.gz` | Unpack beside the archive into a new `backup.tar.gz.extracted` directory. Existing destinations are refused. Failed extractions may leave partial files. |
| `ff config ~/projects` | Find filenames containing literal text, ignoring case. |
| `search_text TODO src` | Print literal matches with paths and line numbers. Includes hidden and ignored files, skips .git directories. |
| `recent_files 15 src` | List files modified in the last 15 minutes. Defaults to 60 minutes in the current directory. |
| `disk_free` | Show filesystem usage excluding tmpfs and devtmpfs. |
| `dir_size ~/.cache ~/Downloads` | Show total space used by each path. |
| `disks` | Show disks, partitions, filesystem types and mount points. |
| `disk_usage ~` | Show all immediate entries, largest first. Each hard link counts the shared space again. |
| `largest_files ~/Downloads 5` | Find the largest regular files recursively by logical size. Defaults to 10. |
| `http_status https://example.com` | Ignore curl's startup configuration, follow HTTP(S) redirects and show final URL, status, redirect count and timing. |
| `network_info` | Show local addresses, default routes, DNS and WireGuard interfaces. Queries ipinfo.io for your public IP. |
| `local_ips` | Show addresses on active network interfaces. |
| `port_info 5173` | List local TCP and UDP listeners and visible process details. |
| `wg_status wg0` | Show WireGuard status using sudo. Defaults to wg0. |
| `boot_time` | Show boot duration and the ten longest unit activation times. |
| `boot_errors` | Show errors from the current boot. |
| `services_all` | List loaded services, including inactive units. |
| `services_installed` | List installed systemd service files and their enablement states. |
| `services_failed` | List failed systemd services. |
| `logs nginx 50` | Print journal entries for a service. Defaults to 100 lines. |

## Alias and function highlights

- `cd` uses the Bash builtin. With no arguments, it goes home.
- `cl DIR` follows physical paths, lists the directory and counts its
  immediate entries. Bare `cl` lists the current directory without changing
  the previous directory. The shortcuts `..`, `...` and `....` use `cl`.
- `mkcd DIR` creates and enters the literal path, ignoring `CDPATH`.
  `count_files DIR` follows a symlink supplied as the starting directory
  and skips links encountered inside it.
- `bak FILE` rejects symbolic links by default. With `bak --follow ~/.bashrc`,
  the backup contains the target file's contents and is saved beside the
  link as `~/.bashrc.bak`. Existing copies are preserved with numbered suffixes.
  The copy reads from an open file descriptor via Linux `/proc/self/fd`.
  Wait for writers to finish if you need a consistent snapshot.
- `wget` uses its normal download behavior. Use `wgetc URL` only when
  resuming a partial copy of the same, unchanged remote file.
- `ch TEXT` searches history for literal text.
- `public_ip` queries ipinfo.io, `open_ports` runs `ss`, and `wg_up` and
  `wg_down` use sudo to manage WireGuard (default interface `wg0`).

## Package shortcuts

[`50-apt-aliases.sh`](home/.bashrc.d/50-apt-aliases.sh) defines the `a` shortcuts
for Debian and Ubuntu. For example, `ainstall git` runs `sudo apt install git`.
[`60-flatpak-aliases.sh`](home/.bashrc.d/60-flatpak-aliases.sh) uses `f` for Flatpak.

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
| `aupgradable` | `apt list --upgradable` |
| `flist` | `flatpak list --app` (applications only, use `flatpak list` to include runtimes) |
| `fupdates` | `flatpak remote-ls --updates` |
| `frunning` | `flatpak ps` |
| `finfo REF` | `flatpak info REF` |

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

Put local settings and development tool initialization in `~/.bashrc.d/90-local.sh` outside the checkout.
The local file loads after all bundled modules. Stow skips any copy inside
the package. Additional
`.sh` files that sort later can override it.

## Check everything

    ./scripts/check

CI also installs `ripgrep`, `libarchive-tools`, `bzip2` and `xz-utils` to test
search and extraction with the real tools. They remain optional locally.

## Uninstall

    stow --dir="$PWD" --simulate --delete --verbose --target="$HOME" home
    stow --dir="$PWD" --delete --target="$HOME" home

## Troubleshooting

Start with `./scripts/check` and read the first failure. Optional tools
are guarded, so missing Flatpak must not break startup.

Ready for a joyride? Buckle up and open a new terminal! :tada:

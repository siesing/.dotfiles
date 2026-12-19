# shellcheck shell=bash

# Resolve the individual Stow link while a relative source path is still valid.
_dotfiles_root=$(command realpath -e -- "${BASH_SOURCE[0]}") || return
_dotfiles_root=${_dotfiles_root%/*/*/*}

dot() {
    (($# == 0)) || return 2
    cl "$_dotfiles_root"
}

dot_check() {
    (($# == 0)) || return 2
    "$_dotfiles_root/scripts/check"
}

dot_status() (
    (($# == 0)) || return 2
    builtin cd -- "$_dotfiles_root" || return
    _dotfiles_git_status || return
    _dotfiles_require_command stow dot_status || return
    printf '\nStow preview for %s\n' "$HOME"
    command stow --dir="$_dotfiles_root" --simulate --verbose --restow --target="$HOME" home
)

_dotfiles_check_tools() {
    local tool result=0
    for tool in "$@"; do
        if command -v "$tool" >/dev/null 2>&1; then
            printf '  ok       %s\n' "$tool"
        else
            printf '  missing  %s\n' "$tool"
            result=1
        fi
    done
    return "$result"
}

dot_doctor() (
    (($# == 0)) || return 2
    builtin cd -- "$_dotfiles_root/home" || return
    local path result=0 link_errors=0

    printf 'Core and installation\n'
    _dotfiles_check_tools bash realpath find awk grep git stow || result=1
    printf '\nVerification\n'
    _dotfiles_check_tools bats shellcheck shfmt fastfetch tar gzip || result=1
    printf '\nOptional tools\n'
    _dotfiles_check_tools rsync lsblk curl ip ss systemctl systemd-analyze journalctl sudo wg wg-quick \
        flatpak eza exa rg bsdtar bzip2 xz zstd || :

    printf '\nStow links in %s\n' "$HOME"
    for path in .bashrc.d .config .config/fastfetch; do
        if [[ -L $HOME/$path && $HOME/$path -ef $path ]]; then
            printf '  folded directory  %s\n' "$path"
            link_errors=1
        fi
    done
    for path in "$HOME"/.bashrc.d/*.sh; do
        if [[ -L $path && ! -e $path ]]; then
            printf '  dangling link  .bashrc.d/%s\n' "${path##*/}"
            link_errors=1
        fi
    done
    for path in .bashrc .bashrc.d/[0-9][0-9]-*.sh .gitconfig .config/fastfetch/config.jsonc; do
        [[ $path != .bashrc.d/90-local.sh ]] || continue
        if [[ -L $HOME/$path && $HOME/$path -ef $path ]]; then
            printf '  ok       %s\n' "$path"
        else
            printf '  missing or incorrect link  %s\n' "$path"
            link_errors=1
        fi
    done
    if ((link_errors)); then
        printf 'Back up local files and preview changes in %q with stow --dir=%q --simulate --verbose --restow --target=%q home\n' "$_dotfiles_root" "$_dotfiles_root" "$HOME"
        return 1
    fi
    return "$result"
)

dot_help() {
    if (($# > 1)); then
        printf 'Usage: dot_help [category|command]\n' >&2
        return 2
    fi
    local topic=${1-} line name category="" found=0
    while IFS= read -r line; do
        name=${line#──────────  }
        name=${name%% *}
        if [[ $name == \[*\] ]]; then
            category=${name:1:-1}
        fi
        if [[ -z $topic || $category == "${topic^^}" || $name == "$topic" ]]; then
            printf '%s\n' "$line"
            found=1
        fi
    done <"$_dotfiles_root/docs/commands.txt" || return
    if ((found == 0)); then
        _dotfiles_error dot_help "unknown topic '$topic'. Run dot_help to list all commands"
    fi
}

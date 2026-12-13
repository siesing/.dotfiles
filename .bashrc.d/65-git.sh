# shellcheck shell=bash

_dotfiles_git_status() {
    _dotfiles_require_command git dot_status || return
    printf 'Git (last fetched upstream)\n'
    command git --no-optional-locks status --short --branch
}

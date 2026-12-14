# shellcheck shell=bash

_dotfiles_git_status() {
    _dotfiles_require_command git dot_status || return
    local variables name
    variables=$(command git rev-parse --local-env-vars) || return
    while IFS= read -r name; do
        unset "$name" || return
    done <<<"$variables"
    printf 'Git (last fetched upstream)\n'
    command git --no-optional-locks status --short --branch
}

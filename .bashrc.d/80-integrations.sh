# shellcheck shell=bash

# shellcheck source=/dev/null
[[ -s $NVM_DIR/bash_completion ]] && source "$NVM_DIR/bash_completion"

bash_reload() {
    (($# == 0)) || return 2
    if [[ $- != *i* || $BASH_SUBSHELL != 0 ]]; then
        _dotfiles_error bash_reload "run directly in an interactive Bash shell"
        return 1
    fi
    if [[ -n $(builtin jobs -p) ]]; then
        _dotfiles_error bash_reload "finish active jobs before reloading"
        return 1
    fi

    # Check the files before replacing the current shell.
    local file
    "$BASH" -n -- "$HOME/.bashrc" || return
    for file in "$HOME/.alias" "$HOME"/.bashrc.d/*.sh; do
        [[ -r $file ]] || continue
        "$BASH" -n -- "$file" || return
    done
    if [[ -n ${HISTFILE-} ]]; then
        builtin history -a || return
    fi
    exec "$BASH" -i
}

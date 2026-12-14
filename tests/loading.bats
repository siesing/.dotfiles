load test_helper

setup() {
    setup_test_home
    mkdir -p -- "$HOME/.bashrc.d"
    printf '%s\n' 'load_order=alias' >"$HOME/.alias"
    printf '%s\n' 'load_order+=-10' >"$HOME/.bashrc.d/10-first.sh"
    printf '%s\n' 'load_order+=-20' >"$HOME/.bashrc.d/20-second.sh"
    printf '%s\n' 'load_order+=-backup' >"$HOME/.bashrc.d/15-ignore.bak"
    printf '%s\n' 'load_order+=-example' >"$HOME/.bashrc.d/90-local.sh.example"
}

@test "interactive startup reads .alias before .sh modules in lexical order" {
    run bash --noprofile --rcfile "$REPO_ROOT/.bashrc" -ic '
        [[ $load_order == alias-10-20 ]]
    '
    [ "$status" -eq 0 ]
}

@test "aliases cannot break module definitions and still expand in local overrides" {
    cp "$FUNCTIONS_FILE" "$HOME/.bashrc.d/20-functions.sh"
    echo "alias up='cd ..'" >>"$HOME/.alias"
    echo "alias local_marker='local_loaded=yes'" >>"$HOME/.alias"
    echo local_marker >"$HOME/.bashrc.d/90-local.sh"
    run -0 bash --noprofile --rcfile "$REPO_ROOT/.bashrc" -ic '
        declare -F up bak && shopt -q expand_aliases &&
            [[ $local_loaded == yes && ${BASH_ALIASES[up]} == "cd .." ]]
    '
}

@test "the Bash prompt stays local even if PS1 was exported" {
    PS1=old run -0 bash --noprofile --rcfile "$REPO_ROOT/.bashrc" -ic '
        [[ $PS1 == *"\w"* ]] && ! printenv PS1
    '
}

@test "local overrides take precedence over earlier modules" {
    printf '%s\n' 'alias example=default' >"$HOME/.bashrc.d/30-default.sh"
    printf '%s\n' 'alias example=local' >"$HOME/.bashrc.d/90-local.sh"
    run bash --noprofile --rcfile "$REPO_ROOT/.bashrc" -ic '
        [[ ${BASH_ALIASES[example]} == local ]]
    '
    [ "$status" -eq 0 ]
}

@test "loader does not leak its loop variable" {
    run bash --noprofile --rcfile "$REPO_ROOT/.bashrc" -ic '! declare -p _dotfiles_rc_file'
    [ "$status" -eq 0 ]
}

@test "non-interactive shells skip the prompt, aliases and modules" {
    run bash --noprofile --norc -c '
        PS1=unchanged
        source "$REPO_ROOT/.bashrc" || exit 1
        [[ $PS1 == unchanged && ! -v load_order ]]
    '
    [ "$status" -eq 0 ]
}

@test "NVM loads from the configured directory before completion" {
    mkdir -p "$NVM_DIR"
    printf '%s\n' 'load_order+=-nvm' 'nvm_test() { cd "$HOME"; }' >"$NVM_DIR/nvm.sh"
    printf '%s\n' 'load_order+=-completion' >"$NVM_DIR/bash_completion"
    cp "$REPO_ROOT"/.bashrc.d/{10-environment,30-aliases-core,75-development,80-integrations}.sh "$HOME/.bashrc.d/"
    run bash --noprofile --rcfile "$REPO_ROOT/.bashrc" -ic '
        [[ $load_order == alias-10-20-nvm-completion ]] && shopt -q expand_aliases && nvm_test
    '
    [ "$status" -eq 0 ]
}

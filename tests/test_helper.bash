# shellcheck shell=bash

REPO_ROOT=$(builtin cd -- "$BATS_TEST_DIRNAME/.." && pwd -P)
export REPO_ROOT

setup_test_home() {
    bats_require_minimum_version 1.5.0
    # git -C still honors an inherited GIT_DIR, even for git init.
    local git_vars variable
    git_vars=$(git rev-parse --local-env-vars) || return
    while IFS= read -r variable; do
        unset "$variable"
    done <<<"$git_vars"
    unset GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM
    export TEST_ROOT="$BATS_TEST_TMPDIR"
    export TEST_HOME="$TEST_ROOT/home"
    mkdir -- "$TEST_HOME" "$TEST_ROOT/bin"
    export PATH="$TEST_ROOT/bin:$PATH"
    export HOME="$TEST_HOME"
    export FUNCTIONS_FILE="${FUNCTIONS_FILE:-$REPO_ROOT/home/.bashrc.d/20-functions.sh}"
    unset BASH_ENV HISTFILE STOW_DIR CDPATH
}

stub_command() {
    local path="$TEST_ROOT/bin/$1"
    printf '%s\n' '#!/bin/bash' "$2" >"$path"
    chmod +x "$path"
}

assert_source_preserves_state() {
    local file=$1
    shift
    # shellcheck disable=SC2016 # The child shell expands its own parameters and state.
    run -0 bash --noprofile --norc "$@" -c '
        set +e +u
        set +o pipefail
        IFS=" "
        umask 0022
        source "$1" || exit 1
        if [[ $- == *i* ]]; then
            declare -F dot_help >/dev/null && shopt -q expand_aliases || exit 1
        fi
        [[ ! -o errexit && ! -o nounset && ! -o pipefail && $IFS == " " && $(umask) == 0022 ]]
    ' _ "$file"
}

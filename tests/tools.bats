setup() {
    bats_require_minimum_version 1.5.0
    TEST_ROOT=$(mktemp -d)
    TEST_HOME="$TEST_ROOT/home"
    mkdir -p -- "$TEST_HOME" "$TEST_ROOT/bin"
    export HOME="$TEST_HOME"
    export NPM_LOG="$TEST_ROOT/npm.log"
    REPO_ROOT=$(builtin cd -- "$BATS_TEST_DIRNAME/.." && pwd -P)
    FUNCTIONS_FILE="$REPO_ROOT/.bashrc.d/20-functions.sh"
    TOOLS_FILE="$REPO_ROOT/.bashrc.d/70-tools.sh"

    printf '%s\n' '#!/usr/bin/env bash' 'printf "%s\n" "$*" >>"$NPM_LOG"' >"$TEST_ROOT/bin/npm"
    chmod +x "$TEST_ROOT/bin/npm"
}

teardown() { rm -rf -- "$TEST_ROOT"; }

@test "tool installers pass the documented arguments to npm" {
    run env HOME="$TEST_HOME" NPM_LOG="$NPM_LOG" PATH="$TEST_ROOT/bin:$PATH" \
        FUNCTIONS_FILE="$FUNCTIONS_FILE" TOOLS_FILE="$TOOLS_FILE" bash --noprofile --norc -c '
            source "$FUNCTIONS_FILE"
            source "$TOOLS_FILE"
            install_codex
            install_opencode
            install_pi
        '

    [ "$status" -eq 0 ]
    run diff -u <(printf '%s\n' \
        'install -g @openai/codex' \
        'install -g opencode-ai' \
        'install -g --ignore-scripts @earendil-works/pi-coding-agent') "$NPM_LOG"
    [ "$status" -eq 0 ]
}

@test "tool installers fail clearly when npm is unavailable" {
    run -127 env HOME="$TEST_HOME" PATH=/nonexistent FUNCTIONS_FILE="$FUNCTIONS_FILE" \
        TOOLS_FILE="$TOOLS_FILE" /bin/bash --noprofile --norc -c '
            source "$FUNCTIONS_FILE"
            source "$TOOLS_FILE"
            install_codex
        '

    [[ "$output" == *"required command not found: npm"* ]]
}

@test "sourcing tool installers preserves shell state" {
    run env HOME="$TEST_HOME" TOOLS_FILE="$TOOLS_FILE" bash --noprofile --norc -c '
        set +e +u
        set +o pipefail
        IFS=" "
        umask 0022
        source "$TOOLS_FILE"
        set -o | grep -E "^(errexit|nounset|pipefail)"
        printf "ifs=%q umask=%s\n" "$IFS" "$(umask)"
    '

    [ "$status" -eq 0 ]
    [[ "$output" == *"ifs=\\  umask=0022"* ]]
    [[ "$output" != *$'\ton'* ]]
}

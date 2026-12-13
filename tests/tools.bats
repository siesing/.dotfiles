load test_helper

setup() {
    setup_test_home
    export NPM_LOG="$TEST_ROOT/npm.log"
    export TOOLS_FILE="$REPO_ROOT/.bashrc.d/70-tools.sh"
    stub_command npm 'printf "%s\n" "$*" >>"$NPM_LOG"'
}

@test "tool installers pass the documented arguments to npm" {
    source "$FUNCTIONS_FILE"
    source "$TOOLS_FILE"
    PATH="$TEST_ROOT/bin" run -0 install_codex
    PATH="$TEST_ROOT/bin" run -0 install_opencode
    PATH="$TEST_ROOT/bin" run -0 install_pi

    diff -u <(printf '%s\n' \
        'install -g @openai/codex' \
        'install -g opencode-ai' \
        'install -g --ignore-scripts @earendil-works/pi-coding-agent') "$NPM_LOG"
}

@test "tool installers fail clearly when npm is unavailable" {
    source "$FUNCTIONS_FILE"
    source "$TOOLS_FILE"
    for installer in install_codex install_opencode install_pi; do
        PATH=/nonexistent run -127 "$installer"
        [ "$output" = "dotfiles: $installer: required command not found: npm" ]
    done
}

@test "sourcing tool installers preserves shell state" {
    assert_source_preserves_state "$TOOLS_FILE"
}

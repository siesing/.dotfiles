setup() {
    TEST_ROOT=$(mktemp -d)
    TEST_HOME="$TEST_ROOT/home"
    mkdir -- "$TEST_HOME"
    REPO_ROOT=$(builtin cd -- "$BATS_TEST_DIRNAME/.." && pwd -P)

    git config --file "$TEST_HOME/.gitconfig.local" user.name "Test User"
    git config --file "$TEST_HOME/.gitconfig.local" user.email "test@example.invalid"
}

teardown() { rm -rf -- "$TEST_ROOT"; }

@test "tracked git config includes identity from the local config" {
    run env HOME="$TEST_HOME" git config --file "$REPO_ROOT/.gitconfig" \
        --includes --get-regexp '^user\.(name|email)$'

    [ "$status" -eq 0 ]
    [ "$output" = $'user.name Test User\nuser.email test@example.invalid' ]
    ! grep -Eq '^[[:space:]]*(name|email)[[:space:]]*=' "$REPO_ROOT/.gitconfig"
}

load test_helper

setup() {
    setup_test_home
    git config --file "$TEST_HOME/.gitconfig.local" user.name "Test User"
    git config --file "$TEST_HOME/.gitconfig.local" user.email "test@example.invalid"
}

@test "tracked git config includes identity from the local config" {
    run git config --file "$REPO_ROOT/home/.gitconfig" \
        --includes --get-regexp '^user\.(name|email)$'

    [ "$status" -eq 0 ]
    [ "$output" = $'user.name Test User\nuser.email test@example.invalid' ]
    run grep -Eq '^[[:space:]]*(name|email)[[:space:]]*=' "$REPO_ROOT/home/.gitconfig"
    [ "$status" -eq 1 ]
}

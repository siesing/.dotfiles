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
}

@test "tracked Git settings contain only the local include" {
    run -0 git config --no-includes --file "$REPO_ROOT/home/.gitconfig" --list
    [ "$output" = 'include.path=~/.gitconfig.local' ]
}

@test "Git ignores local settings and all backup names" {
    for path in .gitconfig.local home/.gitconfig.local home/.bashrc.d/90-local.sh{,.bak,.bak.1,.bak.tmp.abcdef,.bak.error.abcdef}; do
        git -C "$REPO_ROOT" check-ignore --no-index -q -- "$path"
    done
}

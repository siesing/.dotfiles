load test_helper

@test "test setup isolates git init from inherited repository paths" {
    export GIT_DIR="$BATS_TEST_TMPDIR/sentinel.git"
    export GIT_WORK_TREE="$BATS_TEST_TMPDIR"
    export GIT_INDEX_FILE="$BATS_TEST_TMPDIR/sentinel.index"
    setup_test_home
    git -C "$HOME" init -q
    [ -d "$HOME/.git" ]
    [ ! -e "$TEST_ROOT/sentinel.git" ]
    [ -z "${GIT_INDEX_FILE-}" ]
    [ -z "${GIT_WORK_TREE-}" ]
}

@test "check stops when git returns a partial file list" {
    setup_test_home
    stub_command git '
        if [[ $1 == ls-files ]]; then
            printf "home/.bashrc\0"
            exit 73
        fi'
    stub_command shellcheck 'exit 42'
    run -73 "$REPO_ROOT/scripts/check"
}

@test "fastfetch is distro-neutral and network-free" {
    run grep -zEq '"source"[[:space:]]*:' "$REPO_ROOT/home/.config/fastfetch/config.jsonc"
    [ "$status" -eq 1 ]
    run grep -zEq '"type"[[:space:]]*:[[:space:]]*"publicip"' \
        "$REPO_ROOT/home/.config/fastfetch/config.jsonc"
    [ "$status" -eq 1 ]
}

@test "README documents safe setup, migration, and removal" {
    local required_text

    for required_text in \
        'git clone https://github.com/siesing/.dotfiles.git "$HOME/.dotfiles"' \
        'cd "$HOME/.dotfiles"' \
        'stow --dir="$PWD" --simulate --verbose --target="$HOME" home' \
        "Back up and inspect conflicts" \
        "~/.gitconfig.local" \
        "scripts/check" \
        "ainstall" \
        "mkcd" \
        'stow --dir="$PWD" --delete --target="$HOME" home'; do
        run grep -Fq -- "$required_text" "$REPO_ROOT/README.md"
        [ "$status" -eq 0 ]
    done
}

setup() {
    TEST_ROOT=$(mktemp -d)
    mkdir -- "$TEST_ROOT/target"
    REPO_ROOT=$(builtin cd -- "$BATS_TEST_DIRNAME/.." && pwd -P)
}

teardown() { rm -rf -- "$TEST_ROOT"; }

@test "stow includes dotfiles and excludes project-only paths" {
    run stow --target="$TEST_ROOT/target" --dir="$REPO_ROOT" .

    [ "$status" -eq 0 ]
    [ -L "$TEST_ROOT/target/.bashrc" ]
    [ -e "$TEST_ROOT/target/.config/fastfetch/config.jsonc" ]
    [ -e "$TEST_ROOT/target/.bashrc.d/10-environment.sh" ]

    forbidden=(
        docs scripts tests README.md LICENSE .git .gitignore
        .stow-local-ignore .stowrc .superpowers
        .bashrc.d/90-local.sh.example
    )
    for path in "${forbidden[@]}"; do
        [ ! -e "$TEST_ROOT/target/$path" ]
        [ ! -L "$TEST_ROOT/target/$path" ]
    done
}

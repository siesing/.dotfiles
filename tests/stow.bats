load test_helper

@test "stow links individual dotfiles and excludes project-only paths" {
    setup_test_home
    # Stow reads --no-folding from the package's .stowrc in the working directory.
    builtin cd -- "$REPO_ROOT"
    run stow --target="$TEST_HOME" .
    [ "$status" -eq 0 ]

    for path in .bashrc .gitconfig .bashrc.d/10-environment.sh \
        .bashrc.d/50-distro-aliases.sh .config/fastfetch/config.jsonc; do
        [ -L "$TEST_HOME/$path" ]
        [ "$TEST_HOME/$path" -ef "$REPO_ROOT/$path" ]
    done
    for path in .bashrc.d .config .config/fastfetch; do
        [ -d "$TEST_HOME/$path" ]
        [ ! -L "$TEST_HOME/$path" ]
    done

    forbidden=(
        docs scripts tests README.md LICENSE .git .gitignore
        .stow-local-ignore .stowrc .superpowers
        .bashrc.d/90-local.sh.example
    )
    for path in "${forbidden[@]}"; do
        [ ! -e "$TEST_HOME/$path" ]
        [ ! -L "$TEST_HOME/$path" ]
    done
}

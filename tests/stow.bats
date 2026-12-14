load test_helper

@test "stow skips editor files, local overrides and numbered backups" {
    setup_test_home
    mkdir -p "$TEST_ROOT/package/.bashrc.d"
    builtin cd "$TEST_ROOT/package"
    cp "$REPO_ROOT"/{.stow-local-ignore,.stowrc} .
    touch .bashrc .bashrc.d/20-functions.sh .bashrc~ .DS_Store
    touch .bashrc.d/{.file.swp,.file.swo,'#file#','.#file',file.orig,file.bak,file.bak.2,file.backup,file.tmp,90-local.sh}
    stow --target="$HOME" .
    [ -L "$HOME/.bashrc" ]
    [ -L "$HOME/.bashrc.d/20-functions.sh" ]
    [ "$(find "$HOME" -type l | wc -l)" = 2 ]
}

@test "stow links individual dotfiles and excludes project-only paths" {
    setup_test_home
    # Stow reads --no-folding from the package's .stowrc in the working directory.
    builtin cd -- "$REPO_ROOT"
    run stow --target="$TEST_HOME" .
    [ "$status" -eq 0 ]

    for path in .bashrc .gitconfig .bashrc.d/10-environment.sh \
        .bashrc.d/50-apt-aliases.sh .config/fastfetch/config.jsonc; do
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

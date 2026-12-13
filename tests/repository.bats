load test_helper

@test "fastfetch is distro-neutral and network-free" {
    run grep -zEq '"source"[[:space:]]*:' "$REPO_ROOT/.config/fastfetch/config.jsonc"
    [ "$status" -eq 1 ]
    run grep -zEq '"type"[[:space:]]*:[[:space:]]*"publicip"' \
        "$REPO_ROOT/.config/fastfetch/config.jsonc"
    [ "$status" -eq 1 ]
}

@test "terminal configuration is absent" {
    [ ! -e "$REPO_ROOT/.config/alacritty" ]
    [ ! -e "$REPO_ROOT/.config/kitty" ]
    [ ! -e "$REPO_ROOT/.bashrc.d/kitty.sh" ]
}

@test "README documents safe setup, migration, and removal" {
    local required_text

    for required_text in \
        'git clone https://github.com/siesing/.dotfiles.git "$HOME/.dotfiles"' \
        'cd "$HOME/.dotfiles"' \
        "stow --simulate --verbose ." \
        "Back up and inspect conflicts" \
        "~/.gitconfig.local" \
        "scripts/check" \
        "apt-install" \
        "mkcd" \
        "stow --delete ."; do
        run grep -Fq -- "$required_text" "$REPO_ROOT/README.md"
        [ "$status" -eq 0 ]
    done
}

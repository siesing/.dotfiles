load test_helper

@test "stow skips editor files, local overrides and numbered backups" {
    setup_test_home
    mkdir -p "$TEST_ROOT/package/home/.bashrc.d"
    builtin cd "$TEST_ROOT/package"
    cp "$REPO_ROOT/.stowrc" .
    cp "$REPO_ROOT/home/.stow-local-ignore" home/
    touch home/{.bashrc,.bashrc.d/20-functions.sh,.bashrc~,.DS_Store,.gitconfig.local}
    touch home/.bashrc.d/{.file.swp,.file.swo,'#file#','.#file',file.orig,file.bak,file.bak.2,file.backup,file.tmp,90-local.sh}
    stow --target="$HOME" home
    [ -L "$HOME/.bashrc" ]
    [ -L "$HOME/.bashrc.d/20-functions.sh" ]
    [ "$(find "$HOME" -type l | wc -l)" = 2 ]
}

@test "only the home package installs links and every target is expected" {
    setup_test_home
    builtin cd -- "$REPO_ROOT"
    stow --target="$HOME" .
    [ -z "$(find "$HOME" -mindepth 1 -print -quit)" ]
    stow --target="$HOME" home
    local expected=(
        .bashrc .gitconfig .config/fastfetch/config.jsonc
        .bashrc.d/{15-shell,20-functions,25-files,30-aliases-core,35-disk}.sh
        .bashrc.d/{40-aliases-system,45-network,50-apt-aliases,60-flatpak-aliases}.sh
        .bashrc.d/{65-git,80-integrations,85-dotfiles}.sh
    )
    for path in "${expected[@]}"; do
        [ -L "$HOME/$path" ]
        [ "$HOME/$path" -ef "$REPO_ROOT/home/$path" ]
    done
    [ "$(find "$HOME" -type l | wc -l)" -eq "${#expected[@]}" ]
    for path in .bashrc.d .config .config/fastfetch; do
        [ -d "$HOME/$path" ]
        [ ! -L "$HOME/$path" ]
    done
}

@test "restowing and uninstalling preserve the local startup module" {
    setup_test_home
    builtin cd -- "$REPO_ROOT"
    mkdir "$HOME/.bashrc.d"
    echo 'local_setting=preserved' >"$HOME/.bashrc.d/90-local.sh"
    for action in --stow --restow --delete; do
        stow "$action" --target="$HOME" home
        [ ! -L "$HOME/.bashrc.d/90-local.sh" ]
        [ "$(cat "$HOME/.bashrc.d/90-local.sh")" = local_setting=preserved ]
    done
}

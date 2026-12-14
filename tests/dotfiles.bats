load test_helper

setup() {
    setup_test_home
    export REPO="$TEST_ROOT/repo with spaces"
    mkdir -p "$REPO/home/.bashrc.d" "$REPO/home/.config/fastfetch" "$REPO/scripts"
    builtin cd -- "$REPO"
    cp "$REPO_ROOT/.stowrc" .
    cp "$REPO_ROOT/home"/{.stow-local-ignore,.bashrc,.gitconfig} home/
    cp "$REPO_ROOT/home"/.bashrc.d/{20-functions,65-git,85-dotfiles}.sh home/.bashrc.d/
    touch home/.config/fastfetch/config.jsonc
    stow --target="$HOME" home
    source "$HOME/.bashrc.d/20-functions.sh"
    source "$HOME/.bashrc.d/65-git.sh"
    source "$HOME/.bashrc.d/85-dotfiles.sh"
    builtin cd -- "$HOME"
}

@test "dot_check runs the linked checkout's script from anywhere and returns its status" {
    printf '%s\n' '#!/bin/bash' 'echo "$0"' 'exit 9' >"$REPO/scripts/check"
    chmod +x "$REPO/scripts/check"
    run -9 dot_check
    [ "$output" = "$REPO/scripts/check" ]
}

@test "dot_status reports changes and previews Stow without installing missing links" {
    git -C "$REPO" init -q -b example
    unlink "$HOME/.gitconfig"
    run -0 dot_status
    [[ "$output" == *example* ]]
    [[ "$output" == *'?? home/'* ]]
    [[ "$output" == *'LINK: .gitconfig'* ]]
    [ ! -L "$HOME/.gitconfig" ]
    touch "$HOME/.gitconfig"
    run -1 dot_status
    [[ "$output" == *'.gitconfig'* ]]
    [ ! -L "$HOME/.gitconfig" ]
}

@test "dot_doctor tolerates missing optional tools and detects wrong Stow targets" {
    local tool
    for tool in bash realpath find awk grep git stow bats shellcheck shfmt fastfetch tar gzip; do
        stub_command "$tool" 'exit 99'
    done
    PATH="$TEST_ROOT/bin" run -0 dot_doctor
    [[ "$output" == *'missing  rsync'* ]]
    ln -sfn .bashrc "$HOME/.gitconfig"
    PATH="$TEST_ROOT/bin" run -1 dot_doctor
    [[ "$output" == *'missing or incorrect link  .gitconfig'* ]]
}

@test "dot_doctor reports missing required tools" {
    PATH=/nonexistent run -1 dot_doctor
    [[ "$output" == *'missing  git'* ]]
}

@test "dot_status previews removing stale modules and dot_doctor detects them" {
    git -C "$REPO" init -q
    builtin cd "$REPO"
    touch home/.bashrc.d/70-retired.sh
    stow --target="$HOME" home
    unlink home/.bashrc.d/70-retired.sh
    echo local >"$HOME/.bashrc.d/90-local.sh"
    run -1 dot_doctor
    [[ $output == *'dangling link  .bashrc.d/70-retired.sh'* ]]
    run -0 dot_status
    [[ $output == *'UNLINK: .bashrc.d/70-retired.sh'* ]]
    [ -L "$HOME/.bashrc.d/70-retired.sh" ]
    stow --restow --target="$HOME" home
    [ ! -L "$HOME/.bashrc.d/70-retired.sh" ]
    [ "$(cat "$HOME/.bashrc.d/90-local.sh")" = local ]
}

@test "dot_doctor identifies old folded installations before restow" {
    builtin cd "$REPO"
    stow --delete --target="$HOME" home
    rmdir "$HOME/.bashrc.d" "$HOME/.config/fastfetch" "$HOME/.config"
    mv .stowrc "$TEST_ROOT/stowrc"
    stow --target="$HOME" home
    mv "$TEST_ROOT/stowrc" .stowrc
    [ -L "$HOME/.bashrc.d" ]
    run -1 dot_doctor
    [[ $output == *'folded directory  .bashrc.d'* && $output == *'--restow'* ]]
    stow --restow --target="$HOME" home
    [ ! -L "$HOME/.bashrc.d" ]
    [ -L "$HOME/.bashrc.d/20-functions.sh" ]
    run -0 dot_doctor
}

@test "maintenance helpers reject extra arguments" {
    for helper in dot dot_check dot_status dot_doctor; do
        run -2 "$helper" extra
    done
}

@test "dot enters and lists the checkout behind the Stow links" {
    stub_command eza 'echo listing'
    dot >"$TEST_ROOT/output"
    [ "$PWD" = "$REPO" ]
    grep -qx listing "$TEST_ROOT/output"
}

@test "dot_status ignores inherited Git and Stow paths only inside the preview" {
    git -C "$REPO" init -q -b expected
    git -C "$HOME" init -q -b other
    unlink "$HOME/.gitconfig"
    export GIT_DIR="$HOME/.git" GIT_WORK_TREE="$HOME" STOW_DIR="$REPO/scripts"
    dot_status >"$TEST_ROOT/status" 2>&1
    grep -q expected "$TEST_ROOT/status"
    grep -q 'LINK: .gitconfig' "$TEST_ROOT/status"
    [[ $GIT_DIR == "$HOME/.git" && $GIT_WORK_TREE == "$HOME" && $STOW_DIR == "$REPO/scripts" ]]
}

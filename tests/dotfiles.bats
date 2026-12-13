load test_helper

setup() {
    setup_test_home
    export REPO="$TEST_ROOT/repo with spaces"
    mkdir -p "$REPO/.bashrc.d" "$REPO/.config/fastfetch" "$REPO/scripts"
    builtin cd -- "$REPO"
    cp "$REPO_ROOT"/{.stowrc,.stow-local-ignore,.bashrc,.gitconfig} .
    cp "$REPO_ROOT"/.bashrc.d/{20-functions,65-git,85-dotfiles}.sh .bashrc.d/
    touch .config/fastfetch/config.jsonc
    stow --target="$HOME" .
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
    [[ "$output" == *'?? .bashrc'* ]]
    [[ "$output" == *'LINK: .gitconfig'* ]]
    [ ! -L "$HOME/.gitconfig" ]
    touch "$HOME/.gitconfig"
    run -1 dot_status
    [[ "$output" == *'.gitconfig'* ]]
    [ ! -L "$HOME/.gitconfig" ]
}

@test "dot_doctor tolerates missing optional tools and detects wrong Stow targets" {
    local tool
    for tool in bash realpath find awk grep git stow bats shellcheck shfmt fastfetch; do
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

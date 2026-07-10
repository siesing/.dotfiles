setup() {
    TEST_ROOT=$(mktemp -d)
    TEST_HOME="$TEST_ROOT/home"
    mkdir -p -- "$TEST_HOME/.bashrc.d"
    REPO_ROOT=$(builtin cd -- "$BATS_TEST_DIRNAME/.." && pwd -P)

    printf 'printf "10\\n" >>"$ORDER_FILE"\n' >"$TEST_HOME/.bashrc.d/10-first.sh"
    printf 'printf "20\\n" >>"$ORDER_FILE"\n' >"$TEST_HOME/.bashrc.d/20-second.sh"
    printf 'printf "ignore\\n" >>"$ORDER_FILE"\n' >"$TEST_HOME/.bashrc.d/15-ignore.bak"
    printf 'printf "example\\n" >>"$ORDER_FILE"\n' >"$TEST_HOME/.bashrc.d/90-local.sh.example"
}

teardown() { rm -rf -- "$TEST_ROOT"; }

@test "loader sources readable .sh modules in lexical order only" {
    run env HOME="$TEST_HOME" ORDER_FILE="$TEST_HOME/order" \
        bash --noprofile --norc -ic 'source "$1"' _ "$REPO_ROOT/.bashrc"
    [ "$(cat -- "$TEST_HOME/order")" = $'10\n20' ]
    [ "$status" -eq 0 ]
}

@test "loader does not leak its loop variable" {
    run env HOME="$TEST_HOME" ORDER_FILE="$TEST_HOME/order" \
        bash --noprofile --norc -ic 'source "$1"; ! declare -p _dotfiles_rc_file' \
        _ "$REPO_ROOT/.bashrc"
    [ "$status" -eq 0 ]
}

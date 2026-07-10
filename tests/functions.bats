setup() {
    TEST_ROOT=$(mktemp -d)
    TEST_HOME="$TEST_ROOT/home"
    mkdir -- "$TEST_HOME"
    export HOME="$TEST_HOME"
    REPO_ROOT=$(builtin cd -- "$BATS_TEST_DIRNAME/.." && pwd -P)
    FUNCTIONS_FILE="${FUNCTIONS_FILE:-$REPO_ROOT/.bashrc.d/general_functions.sh}"
}
teardown() { rm -rf -- "$TEST_ROOT"; }

@test "bak creates a second backup and preserves enabled noclobber" {
    printf 'payload\n' >"$TEST_ROOT/source"
    # shellcheck disable=SC2016 # Variables expand in the child shell.
    run env HOME="$TEST_HOME" FUNCTIONS_FILE="$FUNCTIONS_FILE" TEST_ROOT="$TEST_ROOT" \
        bash --noprofile --norc -c '
                source "$FUNCTIONS_FILE"
                set -o noclobber
                bak "$TEST_ROOT/source"
                bak "$TEST_ROOT/source"
                set -o | command grep "^noclobber"
            '
    [ "$status" -eq 0 ]
    [ -f "$TEST_ROOT/source.bak" ]
    [ -f "$TEST_ROOT/source.bak.1" ]
    [[ "$output" == *"noclobber"*on* ]]
}

@test "bak creates a second backup and preserves enabled errexit" {
    printf 'payload\n' >"$TEST_ROOT/source"
    # shellcheck disable=SC2016 # Variables expand in the child shell.
    run env HOME="$TEST_HOME" FUNCTIONS_FILE="$FUNCTIONS_FILE" TEST_ROOT="$TEST_ROOT" \
        bash --noprofile --norc -c '
                source "$FUNCTIONS_FILE"
                set -o errexit
                bak "$TEST_ROOT/source"
                bak "$TEST_ROOT/source"
                set -o | command grep "^errexit"
            '
    [ "$status" -eq 0 ]
    [ -f "$TEST_ROOT/source.bak" ]
    [ -f "$TEST_ROOT/source.bak.1" ]
    [[ "$output" == *"errexit"*on* ]]
}

@test "bak creates .bak and .bak.1 without shell-state leaks" {
    printf 'payload\n' >"$TEST_ROOT/source file"
    # shellcheck disable=SC2016 # Variables expand in the child shell.
    run env HOME="$TEST_HOME" FUNCTIONS_FILE="$FUNCTIONS_FILE" TEST_ROOT="$TEST_ROOT" \
        bash --noprofile --norc -c '
                source "$FUNCTIONS_FILE"; umask 0022; set +o noclobber
                bak "$TEST_ROOT/source file"; bak "$TEST_ROOT/source file"
                printf "umask=%s\n" "$(umask)"
                set -o | command grep "^noclobber"
            '
    [ "$status" -eq 0 ]
    [ -f "$TEST_ROOT/source file.bak" ]
    [ -f "$TEST_ROOT/source file.bak.1" ]
    [ "$(find "$TEST_ROOT" -maxdepth 1 -type f | wc -l)" -eq 3 ]
    [[ "$output" == *"umask=0022"* ]]
    [[ "$output" == *"noclobber"*off* ]]
}

@test "bak rejects missing and symlink sources without artifacts" {
    ln -s missing "$TEST_ROOT/link"
    # shellcheck disable=SC2016 # Variables expand in the child shell.
    run env HOME="$TEST_HOME" FUNCTIONS_FILE="$FUNCTIONS_FILE" TEST_ROOT="$TEST_ROOT" \
        bash -c 'source "$FUNCTIONS_FILE"; bak "$TEST_ROOT/missing"'
    [ "$status" -ne 0 ]
    # shellcheck disable=SC2016 # Variables expand in the child shell.
    run env HOME="$TEST_HOME" FUNCTIONS_FILE="$FUNCTIONS_FILE" TEST_ROOT="$TEST_ROOT" \
        bash -c 'source "$FUNCTIONS_FILE"; bak "$TEST_ROOT/link"'
    [ "$status" -ne 0 ]
    [ ! -e "$TEST_ROOT/link.bak" ]
}

@test "mkcd creates and enters exactly one directory" {
    run env FUNCTIONS_FILE="$FUNCTIONS_FILE" TEST_ROOT="$TEST_ROOT" \
        bash -c 'source "$FUNCTIONS_FILE"; mkcd "$TEST_ROOT/new dir"; pwd'
    [ "$status" -eq 0 ]
    [[ "$output" == *"$TEST_ROOT/new dir"* ]]
}

@test "mkcd stops after the first error" {
    touch "$TEST_ROOT/existing"
    run env FUNCTIONS_FILE="$FUNCTIONS_FILE" TEST_ROOT="$TEST_ROOT" \
        bash -c 'source "$FUNCTIONS_FILE"; mkcd "$TEST_ROOT/existing"'
    [ "$status" -eq 1 ]
    [[ "$output" == *"is not a directory"* ]]
    [[ "$output" != *"mkdir failed"* && "$output" != *"cannot cd"* ]]
}

@test "mkcd requires one argument" {
    run bash -c 'source "$1"; mkcd' _ "$FUNCTIONS_FILE"
    [ "$status" -eq 2 ]
    run bash -c 'source "$1"; mkcd a b' _ "$FUNCTIONS_FILE"
    [ "$status" -eq 2 ]
}

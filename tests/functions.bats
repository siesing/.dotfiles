load test_helper

setup() {
    setup_test_home
    source "$FUNCTIONS_FILE"
}

@test "cl enters the physical directory and counts only direct entries" {
    mkdir -p "$TEST_ROOT/place/subdir"
    touch "$TEST_ROOT/place/file one" "$TEST_ROOT/place/.hidden" "$TEST_ROOT/place/subdir/nested"
    ln -s place "$TEST_ROOT/link"
    stub_command eza 'exit 0'

    run -0 bash -c 'source "$FUNCTIONS_FILE" && cl "$TEST_ROOT/link" && pwd'
    [ "${lines[0]}" = "(1 dir(s), 2 file(s))" ]
    [ "${lines[1]}" = "$TEST_ROOT/place" ]
}

@test "cl defaults to the current directory and prefers eza, then exa, then ls" {
    mkdir "$TEST_ROOT/place"
    builtin cd "$TEST_ROOT/place"
    touch file
    ln -s "$(type -P find)" "$(type -P wc)" "$TEST_ROOT/bin/"

    # Only the fixture commands should participate in listing selection.
    for tool in ls exa eza; do
        stub_command "$tool" 'echo "${0##*/}"'
        PATH="$TEST_ROOT/bin" run -0 cl
        [ "${lines[0]}" = "$tool" ]
        [ "${lines[1]}" = "(0 dir(s), 1 file(s))" ]
    done
}

@test "cl warns on a failed listing and still prints counts without retrying" {
    stub_command eza 'exit 42'
    stub_command exa 'echo unexpected'
    run -0 cl "$TEST_HOME"
    [ "$output" = $'dotfiles: cl: listing failed\n(0 dir(s), 0 file(s))' ]
}

@test "cl rejects a missing directory" {
    run -1 cl "$TEST_ROOT/missing"
    [[ "$output" == *"does not exist"* ]]
}

@test "cl rejects more than one argument" {
    run -2 cl "$TEST_ROOT" ignored
    [ "$output" = "Usage: cl [directory]" ]
}

@test "bak preserves enabled noclobber and errexit across collisions" {
    printf 'payload\n' >"$TEST_HOME/source"
    run -0 bash -c '
        source "$FUNCTIONS_FILE" || exit 1
        set -o errexit -o noclobber
        bak "$HOME/source"
        bak "$HOME/source"
        [[ -o errexit && -o noclobber ]]
    '
    [ -f "$TEST_HOME/source.bak" ]
    [ -f "$TEST_HOME/source.bak.1" ]
}

@test "bak preserves file contents, mode, timestamps, and caller state" {
    local src="$TEST_HOME/source file"
    printf 'payload\n' >"$src"
    chmod 640 "$src"
    touch -t 202001011200 "$src"

    run -0 bash -c '
        source "$FUNCTIONS_FILE" || exit 1
        umask 0022
        set +o noclobber
        trap ":" TERM
        before=$(trap -p TERM)
        bak "$1" && bak "$1" &&
            [[ $(umask) == 0022 && ! -o noclobber && $(trap -p TERM) == "$before" ]]
    ' _ "$src"
    for backup in "$src.bak" "$src.bak.1"; do
        cmp "$src" "$backup"
        [ "$(stat -c '%a %y' "$src")" = "$(stat -c '%a %y' "$backup")" ]
    done
    local files=("$TEST_HOME"/*)
    [ "${#files[@]}" -eq 3 ]
}

@test "bak rejects missing and symlink sources without artifacts" {
    touch "$TEST_HOME/source"
    ln -s source "$TEST_HOME/link"
    run -1 bak "$TEST_HOME/missing"
    run -1 bak "$TEST_HOME/link"
    local files=("$TEST_HOME"/*)
    [ "${#files[@]}" -eq 2 ]
}

@test "bak skips dangling symlink and directory destinations" {
    local src="$TEST_HOME/source"
    printf 'payload\n' >"$src"
    ln -s missing "$src.bak"
    mkdir "$src.bak.1"
    run -0 bak "$src"
    [ "$(readlink "$src.bak")" = missing ]
    [ -d "$src.bak.1" ]
    cmp "$src" "$src.bak.2"
}

@test "bak cleans temporary files on copy and publication failure" {
    touch "$TEST_HOME/source"
    stub_command ln 'echo "link failed" >&2; exit 1'
    run -1 bak "$TEST_HOME/source"
    [[ "$output" == *"cannot create"*": link failed" ]]
    local files=("$TEST_HOME"/*)
    [ "${#files[@]}" -eq 1 ]

    stub_command cp 'exit 1'
    run -1 bak "$TEST_HOME/source"
    [ "$output" = "dotfiles: bak: copy failed" ]
    files=("$TEST_HOME"/*)
    [ "${#files[@]}" -eq 1 ]
}

@test "mkcd creates parents and enters the requested directory" {
    run -0 bash -c 'source "$FUNCTIONS_FILE" && mkcd "$TEST_ROOT/new dir/sub" && pwd'
    [ "$output" = "$TEST_ROOT/new dir/sub" ]
}

@test "mkcd stops after the first error" {
    touch "$TEST_ROOT/existing"
    run -1 mkcd "$TEST_ROOT/existing"
    [[ "$output" == *"is not a directory"* ]]
    [[ "$output" != *"mkdir failed"* && "$output" != *"cannot cd"* ]]
}

@test "mkcd distinguishes creation and navigation failures" {
    stub_command mkdir 'exit 1'
    run -1 mkcd "$TEST_ROOT/denied"
    [ "$output" = "dotfiles: mkcd: mkdir failed for '$TEST_ROOT/denied'" ]

    # Simulate the new directory disappearing before cd.
    stub_command mkdir 'exit 0'
    run -1 mkcd "$TEST_ROOT/missing"
    [[ "$output" == *"cannot cd into '$TEST_ROOT/missing'" ]]
}

@test "mkcd requires one argument" {
    run -2 mkcd
    run -2 mkcd a b
}

@test "ch treats leading dashes and regex metacharacters literally" {
    run -0 bash --noprofile --norc -ic '
        source "$FUNCTIONS_FILE" && history -s "echo -a.b" && ch "-a.b"
    '
    [[ "$output" == *"echo -a.b"* ]]
    run -1 bash --noprofile --norc -ic '
        source "$FUNCTIONS_FILE" && history -s "echo -aXb" && ch "-a.b"
    '
    [[ "$output" == *"no matches"* && "$output" != *"history search failed"* ]]
}

@test "ch reports failures of each pipeline stage" {
    run -1 bash --noprofile --norc -ic '
        source "$FUNCTIONS_FILE" && enable -n fc && ch pattern
    '
    [[ "$output" == *"history search failed"* ]]

    stub_command grep 'cat >/dev/null; exit 73'
    run -73 bash --noprofile --norc -ic '
        source "$FUNCTIONS_FILE" && history -s sample && ch sample
    '
    [[ "$output" == *"grep failed"* ]]
}

@test "sourcing helpers preserves options IFS and umask" {
    assert_source_preserves_state "$FUNCTIONS_FILE"
}

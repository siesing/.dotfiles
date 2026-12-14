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
    ln -s "$(type -P find)" "$(type -P awk)" "$TEST_ROOT/bin/"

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

@test "bak rejects a different file substituted between stat and open" {
    echo original >"$HOME/source"
    echo other >"$HOME/other"
    export REAL_STAT="$(type -P stat)"
    stub_command stat '
        "$REAL_STAT" "$@" || exit
        if [[ ${!#} == "$HOME/source" ]]; then
            mv "$HOME/source" "$HOME/moved"
            ln -s other "$HOME/source"
        fi'
    run -1 bak "$HOME/source"
    [[ $output == *"source changed"* ]]
    [ ! -e "$HOME/source.bak" ]
}

@test "bak copies the validated file even if its path becomes a symlink before cp" {
    echo original >"$HOME/source"
    echo other >"$HOME/other"
    export REAL_CP="$(type -P cp)"
    stub_command cp '
        mv "$HOME/source" "$HOME/moved"
        ln -s other "$HOME/source"
        exec "$REAL_CP" "$@"'
    run -0 bak "$HOME/source"
    [ -L "$HOME/source" ]
    [ ! -L "$HOME/source.bak" ]
    [ "$(cat "$HOME/source.bak")" = original ]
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

@test "bak bypasses local mktemp and rm functions, including during cleanup" {
    bak_with_local_functions() {
        mktemp() { return 73; }
        rm() { return 74; }
        bak "$@"
    }
    touch "$HOME/source"
    run -0 bak_with_local_functions "$HOME/source"
    [ -f "$HOME/source.bak" ]
    stub_command cp 'exit 1'
    run -1 bak_with_local_functions "$HOME/source"
    local files=("$HOME"/*)
    [ "${#files[@]}" -eq 2 ]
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

@test "mkcd uses the literal directory even with CDPATH or a single dash" {
    mkdir "$TEST_ROOT/project"
    builtin cd "$HOME"
    CDPATH="$TEST_ROOT"
    mkcd project
    [ "$PWD" = "$HOME/project" ]
    mkcd -
    [ "$PWD" = "$HOME/project/-" ]
    run -2 mkcd ""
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

@test "up follows physical parents and lists the destination only once" {
    mkdir -p "$TEST_HOME/one/two/three"
    ln -s one/two/three "$TEST_HOME/link"
    builtin cd "$TEST_HOME/link"
    stub_command eza 'exit 0'

    up 2 >"$TEST_ROOT/list"
    [ "$PWD" = "$TEST_HOME/one" ]
    [ "$(cat "$TEST_ROOT/list")" = "(1 dir(s), 0 file(s))" ]
    up >/dev/null
    [ "$PWD" = "$TEST_HOME" ]
}

@test "up rejects invalid level counts" {
    run -2 up 0
    run -2 up -1
    run -2 up 1.5
    run -2 up 1 2
}

@test "cl counts links and hidden entries with one scan and suppresses partial counts" {
    stub_command eza ':'
    export REAL_FIND="$(type -P find)"
    stub_command find 'echo scan >>"$TEST_ROOT/scans"; exec "$REAL_FIND" "$@"'
    mkdir "$HOME/.dir"
    ln -s .dir "$HOME/link"
    touch "$HOME/"$'two\nlines'
    run -0 cl "$HOME"
    [ "$output" = "(1 dir(s), 2 file(s))" ]
    [ "$(cat "$TEST_ROOT/scans")" = scan ]
    stub_command find 'echo d; exit 42'
    run -42 cl "$HOME"
    [ -z "$output" ]
}

@test "bak --follow creates numbered regular copies beside a Stow link" {
    mkdir "$HOME/repo"
    echo original >"$HOME/repo/config file"
    ln -s "repo/config file" "$HOME/.bashrc"
    run -0 bak --follow "$HOME/.bashrc"
    echo changed >"$HOME/repo/config file"
    run -0 bak --follow "$HOME/.bashrc"
    [ -L "$HOME/.bashrc" ]
    [ ! -L "$HOME/.bashrc.bak" ]
    [ "$(cat "$HOME/.bashrc.bak")" = original ]
    [ "$(cat "$HOME/.bashrc.bak.1")" = changed ]
    [ ! -e "$HOME/repo/config file.bak" ]
}

@test "bak --follow rejects dangling links and directory targets" {
    ln -s missing "$HOME/broken"
    ln -s . "$HOME/directory"
    run -1 bak --follow "$HOME/broken"
    run -1 bak --follow "$HOME/directory"
    run -2 bak --follow
    [ ! -e "$HOME/broken.bak" ]
    [ ! -e "$HOME/directory.bak" ]
}

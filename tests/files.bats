load test_helper

setup() {
    setup_test_home
    source "$FUNCTIONS_FILE"
    source "$REPO_ROOT/home/.bashrc.d/25-files.sh"
    builtin cd "$TEST_HOME"
}

@test "extract unpacks a tar file beside the archive and refuses to reuse the directory" {
    mkdir archives
    printf 'content' >"my file"
    tar -cf "archives/a b.tar" "my file"
    run -0 extract "archives/a b.tar"
    [ "$(cat 'archives/a b.tar.extracted/my file')" = content ]
    printf 'changed' >"archives/a b.tar.extracted/my file"
    run -1 extract "archives/a b.tar"
    [ "$(cat 'archives/a b.tar.extracted/my file')" = changed ]
}

@test "extract expands a standalone compressed file with a leading dash" {
    printf 'payload' | gzip >-name.gz
    run -0 extract -name.gz
    [ "$(cat -- -name.gz.extracted/-name)" = payload ]
}

@test "extract ignores tar-like parent directories and intermediate extensions" {
    mkdir foo.tar.gz.extracted
    for file in foo.tar.gz.extracted/data.gz notes.tar.old.gz; do
        printf 'payload' | gzip >"$file"
        run -0 extract "$file"
        name=${file##*/}
        [ "$(cat "$file.extracted/${name%.*}")" = payload ]
    done
}

@test "extract refuses archive traversal and leaves existing files alone" {
    echo 'payload' >member
    tar -cf unsafe.tar --transform='s|^member$|../outside|' member
    run -1 extract unsafe.tar
    [ ! -e outside ]
}

@test "extract checks optional dependencies before creating a directory" {
    touch archive.zip
    PATH="$TEST_ROOT/bin" run -127 extract archive.zip
    [[ "$output" == *'required command not found: bsdtar' ]]
    [ ! -e archive.zip.extracted ]
}

@test "extract selects the standalone decompressor and streams the file through it" {
    ln -s "$(type -P mkdir)" "$TEST_ROOT/bin/mkdir"
    for tool in bzip2 xz; do
        stub_command "$tool" '
            [[ $# == 1 && $1 == -dc ]] || exit 42
            read -r data || exit 1
            echo "${0##*/} $data"'
    done
    for file in "my file.bz2" "my file.xz"; do
        echo payload >"$file"
        PATH="$TEST_ROOT/bin" run -0 extract "$file"
    done
    [ "$(cat 'my file.bz2.extracted/my file')" = "bzip2 payload" ]
    [ "$(cat 'my file.xz.extracted/my file')" = "xz payload" ]
}

@test "extract passes archive and destination as separate arguments to bsdtar" {
    touch "my archive.zip"
    ln -s "$(type -P mkdir)" "$TEST_ROOT/bin/mkdir"
    stub_command bsdtar 'printf "<%s>" "$@"; echo'
    PATH="$TEST_ROOT/bin" run -0 extract "my archive.zip"
    [ "${lines[0]}" = '<--no-same-owner><--no-same-permissions><-xf><my archive.zip><-C><my archive.zip.extracted>' ]
}

@test "extract expands real bzip2 and xz files when available" {
    command -v bzip2 >/dev/null && command -v xz >/dev/null || skip "requires bzip2 and xz"
    printf 'payload' | bzip2 >file.bz2
    printf 'payload' | xz >file.xz
    for file in file.bz2 file.xz; do
        run -0 extract "$file"
        [ "$(cat "$file.extracted/file")" = payload ]
    done
}

@test "extract unpacks a real ZIP file when bsdtar is available" {
    command -v bsdtar >/dev/null || skip "requires bsdtar"
    printf 'payload' >member
    bsdtar --format=zip -cf archive.zip member
    run -0 extract archive.zip
    [ "$(cat archive.zip.extracted/member)" = payload ]
}

@test "count_files follows only the starting link and accepts find expression names" {
    mkdir '!' '('
    touch '!/one' '(/two'
    ln -s ../'(' '!/nested'
    ln -s '!' start
    for dir in start '!' '('; do
        run -0 count_files "$dir"
        [ "$output" = 1 ]
    done
}

@test "count_files accepts an existing relative directory beginning with a dash" {
    mkdir -p -- "$TEST_ROOT/-files/nested"
    touch -- "$TEST_ROOT/-files/one" "$TEST_ROOT/-files/nested/two"
    builtin cd -- "$TEST_ROOT"
    run -0 count_files -files
    [ "$output" = 2 ]
}

@test "count_files counts hidden and unusual filenames, skipping symlinks" {
    touch .hidden "with spaces" $'two\nlines'
    ln -s .hidden link
    run -0 count_files
    [ "$output" = 3 ]
}

@test "count_files propagates find failures without printing a count" {
    stub_command find 'exit 73'
    set +o pipefail
    run -73 count_files "$TEST_HOME"
    [ -z "$output" ]
}

@test "count_files suppresses partial output when wc fails" {
    stub_command wc 'cat >/dev/null; echo 1; exit 42'
    set +o pipefail
    run -42 count_files "$TEST_HOME"
    [ -z "$output" ]
}

@test "ff treats wildcard characters literally and ignores case" {
    mkdir -- -dir
    touch -- '-dir/.fOo[*?\bar' '-dir/foo123bar'
    run -0 ff 'FOO[*?\' -dir
    [ "$output" = './-dir/.fOo[*?\bar' ]
}

@test "search_text prefers rg, passes literal arguments and preserves its exit status" {
    mkdir "my dir"
    stub_command grep 'exit 1'
    stub_command rg 'printf "<%s>" "$@"; exit 42'
    PATH="$TEST_ROOT/bin" run -42 search_text '-a.b' "my dir"
    [ "$output" = '<--no-config><--hidden><--no-ignore><-g><!.git><-nHF><--><-a.b><my dir>' ]
}

@test "search_text finds literal hidden-file matches with path and line using rg or grep" {
    mkdir .git
    printf 'line one\n-a.b\n-axb\n' >.hidden
    cp .hidden .git/ignored
    ln -s "$(type -P grep)" "$TEST_ROOT/bin/grep"
    PATH="$TEST_ROOT/bin" run -0 search_text '-a.b'
    [ "$output" = './.hidden:2:-a.b' ]
    PATH="$TEST_ROOT/bin" run -1 search_text missing
    if command -v rg >/dev/null; then
        ln -s "$(type -P rg)" "$TEST_ROOT/bin/rg"
        PATH="$TEST_ROOT/bin" run -0 search_text '-a.b'
        [ "$output" = './.hidden:2:-a.b' ]
        PATH="$TEST_ROOT/bin" run -1 search_text missing
    fi
}

@test "recent_files honors the time window and validates its arguments" {
    mkdir nested
    touch -d '45 minutes ago' nested/old
    touch nested/new
    run -0 recent_files
    [ "${#lines[@]}" = 2 ]
    run -0 recent_files 5 nested
    [ "$output" = nested/new ]
    run -2 recent_files 0
    run -2 recent_files -3
    run -2 ff
    run -2 search_text ""
    run -2 extract
}

@test "fdir matches literal text in directory names only" {
    mkdir -p -- '-dir/.fOo[*?' '-dir/foo123'
    touch -- '-dir/foo[*?.txt'
    run -0 fdir 'FOO[*?' -dir
    [ "$output" = './-dir/.fOo[*?' ]
    run -2 fdir
    run -2 fdir ""
    run -2 fdir name . .
    run -1 fdir name missing
    [[ $output == "dotfiles: fdir:"* ]]
}

@test "empty_dirs and broken_links report nested matches without following or deleting links" {
    mkdir -p -- '-dir/.nested/empty dir' '-dir/full' outside/empty
    touch -- -dir/full/.hidden
    ln -s missing './-dir/.nested/dangling link'
    ln -s ../outside ./-dir/valid
    run -0 empty_dirs -dir
    [ "$output" = './-dir/.nested/empty dir' ]
    run -0 broken_links -dir
    [ "$output" = './-dir/.nested/dangling link' ]
    [ -d './-dir/.nested/empty dir' ]
    [ -L './-dir/.nested/dangling link' ]
    for helper in empty_dirs broken_links; do
        run -1 "$helper" missing
        run -2 "$helper" . .
    done
}

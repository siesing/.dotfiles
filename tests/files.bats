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

@test "ff treats wildcard characters literally and ignores case" {
    mkdir -- -dir
    touch -- '-dir/.fOo[*?\bar' '-dir/foo123bar'
    run -0 ff 'FOO[*?\' -dir
    [ "$output" = './-dir/.fOo[*?\bar' ]
}

@test "search_text finds literal hidden-file matches with path and line using rg or grep" {
    mkdir .git
    printf 'line one\n-a.b\n-axb\n' >.hidden
    cp .hidden .git/ignored
    run -0 search_text '-a.b'
    [ "$output" = './.hidden:2:-a.b' ]
    ln -s "$(command -v grep)" "$TEST_ROOT/bin/grep"
    PATH="$TEST_ROOT/bin" run -0 search_text '-a.b'
    [ "$output" = './.hidden:2:-a.b' ]
    run -1 search_text missing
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

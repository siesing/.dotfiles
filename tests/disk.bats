load test_helper

setup() {
    setup_test_home
    source "$FUNCTIONS_FILE"
    source "$REPO_ROOT/home/.bashrc.d/25-files.sh"
    source "$REPO_ROOT/home/.bashrc.d/35-disk.sh"
    builtin cd "$TEST_HOME"
}

@test "disk_usage shows immediate children, including hidden files, in descending order" {
    mkdir nested
    dd if=/dev/zero of=nested/child bs=1024 count=32 status=none
    touch .hidden
    run -0 "${BASH_ALIASES[disk_usage]}"
    [ "${#lines[@]}" = 2 ]
    [[ ${lines[0]} == *./nested ]]
    [[ ${lines[1]} == *./.hidden ]]
}

@test "disk_usage lists every hard link" {
    echo data >first
    ln first second
    run -0 "${BASH_ALIASES[disk_usage]}"
    [ "${#lines[@]}" = 2 ]
    [[ $output == *./first* && $output == *./second* ]]
}

@test "largest_files ranks logical file sizes and safely prints unusual filenames" {
    mkdir -- -dir
    truncate -s 1024 -- -dir/one
    truncate -s 8192 -- $'-dir/two\nlines'
    truncate -s 4096 -- '-dir/.three'
    ln -s one ./-dir/link
    LC_ALL=C run -0 largest_files -dir 2
    [ "${#lines[@]}" = 2 ]
    [[ ${lines[0]} == 8.0K*'two\nlines'* ]]
    [[ ${lines[1]} == 4.0K*./-dir/.three ]]
}

@test "disk helpers reject invalid input and preserve traversal errors" {
    run -2 "${BASH_ALIASES[disk_usage]}" . extra
    run -2 largest_files . 0
    run -2 largest_files . -1
    run -1 "${BASH_ALIASES[disk_usage]}" missing
    stub_command find 'exit 73'
    stub_command du 'exit 42'
    run -73 largest_files
    run -42 "${BASH_ALIASES[disk_usage]}"
}

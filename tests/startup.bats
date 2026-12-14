load test_helper

setup() {
    setup_test_home
    export INTEGRATIONS="$REPO_ROOT/home/.bashrc.d/80-integrations.sh"
    source "$FUNCTIONS_FILE"
    source "$REPO_ROOT/home/.bashrc.d/40-aliases-system.sh"
    source "$INTEGRATIONS"
}

@test "boot helpers show current boot errors, total time and ten slowest units" {
    [[ ${BASH_ALIASES[boot_errors]} == "journalctl -b -p err --no-pager" ]]
    stub_command systemd-analyze '
        case "$*" in
            time) echo summary ;;
            "--no-pager blame") seq 12 ;;
            *) exit 12 ;;
        esac'
    run -0 boot_time
    [ "${#lines[@]}" = 11 ]
    [ "${lines[0]}" = summary ]
    [ "${lines[10]}" = 10 ]
    run -2 boot_time extra
    stub_command systemd-analyze '[[ $1 == time ]] || exit 42'
    run -42 boot_time
    PATH=/nonexistent run -127 boot_time
}

@test "bash_reload rejects arguments and noninteractive shells" {
    run -2 bash_reload extra
    run -1 bash_reload
    [[ $output == *interactive* ]]
}

@test "bash_reload keeps the current shell when jobs are active" {
    run -0 bash --noprofile --norc -ic '
        source "$FUNCTIONS_FILE"
        source "$INTEGRATIONS"
        sleep 5 &
        pid=$!
        bash_reload
        result=$?
        kill "$pid"
        exit "$((result != 1))"
    ' </dev/null
    [[ $output == *"active jobs"* ]]
}

@test "bash_reload checks modules before replacing the shell" {
    touch "$HOME/.bashrc"
    mkdir "$HOME/.bashrc.d"
    echo "if then" >"$HOME/.bashrc.d/90-local.sh"
    run -0 bash --noprofile --norc -ic '
        source "$FUNCTIONS_FILE"
        source "$INTEGRATIONS"
        bash_reload || echo retained-shell
    ' </dev/null
    [[ $output == *90-local.sh*retained-shell* ]]
}

@test "bash_reload appends history and starts a fresh interactive shell" {
    cat >"$HOME/.bashrc" <<'EOF'
[[ $- == *i* && -z ${old_variable-} ]] && echo fresh-shell
exit 0
EOF
    run -0 bash --noprofile --norc -ic '
        source "$FUNCTIONS_FILE"
        source "$INTEGRATIONS"
        old_variable=yes
        HISTFILE="$HOME/history"
        history -s history-marker
        bash_reload
    ' </dev/null
    [[ $output == *fresh-shell* ]]
    grep -Fxq history-marker "$HOME/history"
}

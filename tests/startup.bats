load test_helper

setup() {
    setup_test_home
    export INTEGRATIONS="$REPO_ROOT/.bashrc.d/80-integrations.sh"
    source "$FUNCTIONS_FILE"
    source "$INTEGRATIONS"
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

setup() {
    TEST_ROOT=$(mktemp -d)
    TEST_HOME="$TEST_ROOT/home"
    mkdir -- "$TEST_HOME"
    export HOME="$TEST_HOME"
    REPO_ROOT=$(builtin cd -- "$BATS_TEST_DIRNAME/.." && pwd -P)
}

teardown() { rm -rf -- "$TEST_ROOT"; }

@test "numbered modules expose the approved alias namespace" {
    run env HOME="$TEST_HOME" REPO_ROOT="$REPO_ROOT" \
        bash --noprofile --norc -ic '
            for module in "$REPO_ROOT"/.bashrc.d/[0-9][0-9]-*.sh; do
                source "$module"
            done
            alias lns .. ...
            for removed in . rd md nano vim count myip openports wgup wgdown; do
                ! alias "$removed" >/dev/null 2>&1 || exit 1
            done
        '
    [ "$status" -eq 0 ]
}

@test "numbered modules expose approved system helper functions" {
    run env HOME="$TEST_HOME" REPO_ROOT="$REPO_ROOT" \
        bash --noprofile --norc -ic '
            for module in "$REPO_ROOT"/.bashrc.d/[0-9][0-9]-*.sh; do
                source "$module"
            done
            for helper in count_files public_ip open_ports services_active \
                services_all services_running wg_up wg_down system_reboot \
                system_shutdown; do
                [[ $(type -t "$helper") == function ]] || exit 1
            done
        '
    [ "$status" -eq 0 ]
}

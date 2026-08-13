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
            alias lns cd .. ...
            for package_alias in apt-update apt-upgrade apt-install apt-remove \
                apt-autoremove apt-search apt-info apt-list apt-clean; do
                alias "$package_alias" >/dev/null 2>&1 || exit 1
            done
            for generic_alias in update upgrade install remove search info list clean; do
                ! alias "$generic_alias" >/dev/null 2>&1 || exit 1
            done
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

@test "count_files accepts an existing relative directory beginning with a dash" {
    mkdir -p -- "$TEST_ROOT/-files/nested"
    touch -- "$TEST_ROOT/-files/one" "$TEST_ROOT/-files/nested/two"

    run env REPO_ROOT="$REPO_ROOT" TEST_ROOT="$TEST_ROOT" \
        bash --noprofile --norc -c '
            source "$REPO_ROOT/.bashrc.d/20-functions.sh"
            source "$REPO_ROOT/.bashrc.d/40-aliases-system.sh"
            cd -- "$TEST_ROOT"
            count_files -files
        '

    [ "$status" -eq 0 ]
    [ "$output" -eq 2 ]
}

@test "count_files propagates find failures without printing a count" {
    mkdir -p -- "$TEST_ROOT/bin" "$TEST_ROOT/files"
    printf '%s\n' '#!/usr/bin/env bash' 'exit 73' >"$TEST_ROOT/bin/find"
    chmod +x "$TEST_ROOT/bin/find"

    run env PATH="$TEST_ROOT/bin:$PATH" REPO_ROOT="$REPO_ROOT" \
        TEST_ROOT="$TEST_ROOT" bash --noprofile --norc -c '
            set +o pipefail
            source "$REPO_ROOT/.bashrc.d/20-functions.sh"
            source "$REPO_ROOT/.bashrc.d/40-aliases-system.sh"
            count_files "$TEST_ROOT/files"
        '

    [ "$status" -eq 73 ]
    [ -z "$output" ]
}

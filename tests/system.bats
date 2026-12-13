load test_helper

setup() {
    setup_test_home
    source "$FUNCTIONS_FILE"
    source "$REPO_ROOT/.bashrc.d/40-aliases-system.sh"
}

@test "count_files accepts an existing relative directory beginning with a dash" {
    mkdir -p -- "$TEST_ROOT/-files/nested"
    touch -- "$TEST_ROOT/-files/one" "$TEST_ROOT/-files/nested/two"
    builtin cd -- "$TEST_ROOT"
    run -0 count_files -files
    [ "$output" = 2 ]
}

@test "count_files counts hidden and unusual filenames, skipping symlinks" {
    builtin cd "$TEST_HOME"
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

# Restrict PATH to stubs so no real system or network commands can run.
# The nonzero exit verifies that each helper preserves the command status.
assert_invocation() {
    local expected=$1
    shift
    PATH="$TEST_ROOT/bin" run -42 "$@"
    [ "$output" = "$expected" ]
}

@test "system helpers pass the expected arguments and propagate failures" {
    for command_name in curl ss systemctl sudo wg-quick; do
        stub_command "$command_name" 'printf "%s" "${0##*/}"; printf " %q" "$@"; exit 42'
    done

    assert_invocation "curl --fail --silent --show-error https://ipinfo.io/ip" public_ip
    assert_invocation "ss -tulpen" open_ports
    assert_invocation "systemctl list-units --type=service --state=active" services_active
    assert_invocation "systemctl list-units --type=service --state=running" services_running
    assert_invocation "systemctl list-units --type=service --all" services_all
    assert_invocation "sudo reboot" system_reboot
    assert_invocation "sudo shutdown -h now" system_shutdown
    assert_invocation "sudo wg-quick up wg0" wg_up
    assert_invocation "sudo wg-quick down wg0" wg_down
    assert_invocation "sudo wg-quick up vpn0" wg_up vpn0
    assert_invocation "sudo wg-quick down vpn0" wg_down vpn0
}

@test "system helpers reject extra arguments before checking dependencies" {
    for helper in public_ip open_ports services_active services_running services_all system_reboot system_shutdown; do
        PATH=/nonexistent run -2 "$helper" extra
        [ -z "$output" ]
    done
    for helper in wg_up wg_down; do
        PATH=/nonexistent run -2 "$helper" vpn0 extra
        [ "$output" = "Usage: $helper [interface]" ]
    done
}

@test "missing dependencies identify the public helper and required command" {
    PATH=/nonexistent run -127 public_ip
    [ "$output" = "dotfiles: public_ip: required command not found: curl" ]

    for helper in services_active services_running services_all; do
        PATH=/nonexistent run -127 "$helper"
        [ "$output" = "dotfiles: $helper: required command not found: systemctl" ]
    done
    for helper in wg_up wg_down system_reboot system_shutdown; do
        PATH=/nonexistent run -127 "$helper"
        [ "$output" = "dotfiles: $helper: required command not found: sudo" ]
    done

    stub_command sudo 'exit 42'
    for helper in wg_up wg_down; do
        PATH="$TEST_ROOT/bin" run -127 "$helper"
        [ "$output" = "dotfiles: $helper: required command not found: wg-quick" ]
    done
}

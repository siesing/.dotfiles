load test_helper

setup() {
    setup_test_home
    source "$FUNCTIONS_FILE"
    source "$REPO_ROOT/home/.bashrc.d/25-files.sh"
    source "$REPO_ROOT/home/.bashrc.d/40-aliases-system.sh"
    source "$REPO_ROOT/home/.bashrc.d/45-network.sh"
}

@test "count_files follows only the starting link and accepts find expression names" {
    builtin cd "$HOME"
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
    for command_name in curl ip ss systemctl journalctl sudo wg wg-quick; do
        stub_command "$command_name" 'printf "%s" "${0##*/}"; printf " %q" "$@"; exit 42'
    done

    assert_invocation "curl --fail --silent --show-error --connect-timeout 5 --max-time 10 https://ipinfo.io/ip" public_ip
    assert_invocation "ip -brief address show up" local_ips
    assert_invocation "ss -tulpen" open_ports
    assert_invocation "ss -tulpn sport = :1" port_info 1
    assert_invocation "ss -tulpn sport = :65535" port_info 65535
    assert_invocation "systemctl list-units --type=service --state=failed" services_failed
    assert_invocation "journalctl --unit=nginx --lines=100 --no-pager" logs nginx
    assert_invocation "journalctl --unit=test@service --lines=200 --no-pager" logs test@service 200
    assert_invocation "sudo wg show wg0" wg_status
    assert_invocation "sudo wg show vpn0" wg_status vpn0
    assert_invocation "systemctl list-units --type=service --state=active" services_active
    assert_invocation "systemctl list-units --type=service --state=running" services_running
    assert_invocation "systemctl list-units --type=service --all" services_all
    assert_invocation "systemctl list-unit-files --type=service" services_installed
    assert_invocation "sudo reboot" system_reboot
    assert_invocation "sudo shutdown -h now" system_shutdown
    assert_invocation "sudo wg-quick up wg0" wg_up
    assert_invocation "sudo wg-quick down wg0" wg_down
    assert_invocation "sudo wg-quick up vpn0" wg_up vpn0
    assert_invocation "sudo wg-quick down vpn0" wg_down vpn0
}

@test "system helpers reject extra arguments before checking dependencies" {
    for helper in public_ip local_ips open_ports services_active services_running services_all services_failed services_installed system_reboot system_shutdown; do
        PATH=/nonexistent run -2 "$helper" extra
        [ -z "$output" ]
    done
    for helper in wg_up wg_down wg_status; do
        PATH=/nonexistent run -2 "$helper" vpn0 extra
        [ "$output" = "Usage: $helper [interface]" ]
    done
}

@test "missing dependencies identify the public helper and required command" {
    PATH=/nonexistent run -127 public_ip
    [ "$output" = "dotfiles: public_ip: required command not found: curl" ]

    for helper in services_active services_running services_all services_failed services_installed; do
        PATH=/nonexistent run -127 "$helper"
        [ "$output" = "dotfiles: $helper: required command not found: systemctl" ]
    done
    for helper in wg_up wg_down wg_status system_reboot system_shutdown; do
        PATH=/nonexistent run -127 "$helper"
        [ "$output" = "dotfiles: $helper: required command not found: sudo" ]
    done

    PATH=/nonexistent run -127 logs nginx
    [ "$output" = "dotfiles: logs: required command not found: journalctl" ]
    PATH=/nonexistent run -127 port_info 80
    [ "$output" = "dotfiles: port_info: required command not found: ss" ]
    PATH=/nonexistent run -127 local_ips
    [ "$output" = "dotfiles: local_ips: required command not found: ip" ]

    stub_command sudo 'exit 42'
    PATH="$TEST_ROOT/bin" run -127 wg_status
    [ "$output" = "dotfiles: wg_status: required command not found: wg" ]
    for helper in wg_up wg_down; do
        PATH="$TEST_ROOT/bin" run -127 "$helper"
        [ "$output" = "dotfiles: $helper: required command not found: wg-quick" ]
    done
}

@test "port_info rejects missing, additional and invalid port arguments" {
    PATH=/nonexistent run -2 port_info
    PATH=/nonexistent run -2 port_info 80 443
    for port in '' 0 -1 65536 100000 abc '80 or 443'; do
        PATH=/nonexistent run -2 port_info "$port"
    done
}

@test "logs requires a service and accepts only a positive line count" {
    PATH=/nonexistent run -2 logs
    PATH=/nonexistent run -2 logs ''
    PATH=/nonexistent run -2 logs nginx 1 extra
    for count in '' 0 -1 abc; do
        PATH=/nonexistent run -2 logs nginx "$count"
    done
}

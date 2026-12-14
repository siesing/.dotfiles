load test_helper

setup() {
    setup_test_home
    source "$FUNCTIONS_FILE"
    source "$REPO_ROOT/home/.bashrc.d/45-network.sh"
}

@test "http_status restricts protocols, follows redirects and passes a single literal URL" {
    stub_command curl 'printf "%s\n" "$@"; exit 28'
    PATH="$TEST_ROOT/bin" run -28 http_status 'https://example.test/a[1]?q=two words'
    # curl only skips the default configuration when --disable comes first.
    [ "${lines[0]}" = --disable ]
    [[ $output == *$'--location\n--globoff\n--proto\n=http,https'* ]]
    [[ $output == *$'--max-time\n20\n--output\n/dev/null'* ]]
    [[ $output == *'%{http_code}'*'%{url_effective}'*'%{time_total}'*'%{num_redirects}'* ]]
    [[ $output == *$'--\nhttps://example.test/a[1]?q=two words' ]]
}

@test "network helpers validate arguments and require their tools" {
    PATH=/nonexistent run -2 http_status
    PATH=/nonexistent run -2 http_status ''
    PATH=/nonexistent run -2 http_status a b
    PATH=/nonexistent run -127 http_status https://example.test
    PATH=/nonexistent run -2 network_info extra
    PATH=/nonexistent run -127 network_info
}

@test "network_info reports both route families, DNS, WireGuard and public address without sudo" {
    stub_command ip 'printf "%s\n" "$*"'
    stub_command resolvectl '[[ $1 == dns ]] && echo 192.0.2.1'
    stub_command curl 'printf "192.0.2.2"'
    PATH="$TEST_ROOT/bin" run -0 network_info
    [[ $output == *'-brief address show up'* ]]
    [[ $output == *'-4 route show default'*'-6 route show default'* ]]
    [[ $output == *'192.0.2.1'*'-brief link show type wireguard'*'192.0.2.2'* ]]
}

@test "network_info falls back to resolv.conf and preserves local output on lookup failure" {
    stub_command ip 'exit 0'
    stub_command grep '[[ ${!#} == /etc/resolv.conf ]] && echo "nameserver 192.0.2.3"'
    stub_command curl 'exit 28'
    PATH="$TEST_ROOT/bin" run -28 network_info
    [[ $output == *'nameserver 192.0.2.3'*'WireGuard interfaces'*'None'* ]]
}

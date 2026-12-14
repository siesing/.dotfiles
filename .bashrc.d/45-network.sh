# shellcheck shell=bash

local_ips() {
    (($# == 0)) || return 2
    _dotfiles_require_command ip local_ips || return
    command ip -brief address show up
}

public_ip() {
    (($# == 0)) || return 2
    _dotfiles_require_command curl public_ip || return
    command curl --fail --silent --show-error --connect-timeout 5 --max-time 10 https://ipinfo.io/ip
}

http_status() {
    if (($# != 1)) || [[ -z $1 ]]; then
        printf 'Usage: http_status <url>\n' >&2
        return 2
    fi
    _dotfiles_require_command curl http_status || return
    # HTTP errors are results too. Keep curl's exit status for transport errors.
    command curl --disable --silent --show-error --location --globoff --proto '=http,https' \
        --connect-timeout 5 --max-time 20 --output /dev/null \
        --write-out 'Status: %{http_code}\nURL: %{url_effective}\nTime: %{time_total}s\nRedirects: %{num_redirects}\n' \
        -- "$1"
}

network_info() {
    (($# == 0)) || return 2
    _dotfiles_require_command ip network_info || return
    local interfaces result=0

    printf 'Active interfaces and addresses\n'
    local_ips "$@" || result=$?
    printf '\nDefault routes\n'
    command ip -4 route show default || result=$?
    command ip -6 route show default || result=$?
    printf '\nDNS servers\n'
    if ! command resolvectl dns 2>/dev/null; then
        command grep -E '^[[:space:]]*nameserver[[:space:]]' /etc/resolv.conf || result=$?
    fi
    printf '\nWireGuard interfaces\n'
    if interfaces=$(command ip -brief link show type wireguard); then
        printf '%s\n' "${interfaces:-None}"
    else
        result=$?
    fi
    printf '\nPublic IP (ipinfo.io)\n'
    public_ip "$@" || result=$?
    printf '\n'
    return "$result"
}

open_ports() {
    (($# == 0)) || return 2
    _dotfiles_require_command ss open_ports || return
    command ss -tulpen
}

port_info() {
    if (($# != 1)) || [[ ! $1 =~ ^[1-9][0-9]{0,4}$ ]] || (($1 > 65535)); then
        printf 'Usage: port_info <port 1-65535>\n' >&2
        return 2
    fi
    _dotfiles_require_command ss port_info || return
    command ss -tulpn sport = ":$1"
}

_dotfiles_wg_quick() {
    local helper=$1 action=$2
    shift 2
    if (($# > 1)); then
        printf 'Usage: %s [interface]\n' "$helper" >&2
        return 2
    fi
    _dotfiles_require_command sudo "$helper" || return
    _dotfiles_require_command wg-quick "$helper" || return
    command sudo wg-quick "$action" "${1:-wg0}"
}

wg_up() { _dotfiles_wg_quick wg_up up "$@"; }
wg_down() { _dotfiles_wg_quick wg_down down "$@"; }

wg_status() {
    if (($# > 1)); then
        printf 'Usage: wg_status [interface]\n' >&2
        return 2
    fi
    _dotfiles_require_command sudo wg_status || return
    _dotfiles_require_command wg wg_status || return
    command sudo wg show "${1:-wg0}"
}

# shellcheck shell=bash

count_files() {
    if (($# > 1)); then
        printf 'Usage: count_files [directory]\n' >&2
        return 2
    fi
    _dotfiles_require_command find count_files || return
    local dir=${1:-.}
    [[ -d $dir ]] || {
        _dotfiles_error count_files "'$dir' is not a directory"
        return 1
    }
    if [[ $dir == -* ]]; then
        dir=./$dir
    fi
    local count
    count=$(
        command find "$dir" -type f -printf '\0' | command wc -c
        local pipeline_status=("${PIPESTATUS[@]}")
        ((pipeline_status[0] == 0)) || exit "${pipeline_status[0]}"
        ((pipeline_status[1] == 0)) || exit "${pipeline_status[1]}"
    ) || return
    printf '%s\n' "$count"
}

public_ip() {
    (($# == 0)) || return 2
    _dotfiles_require_command curl public_ip || return
    command curl --fail --silent --show-error https://ipinfo.io/ip
}

open_ports() {
    (($# == 0)) || return 2
    _dotfiles_require_command ss open_ports || return
    command ss -tulpen
}

_dotfiles_list_services() {
    local helper=$1 filter=$2
    shift 2
    (($# == 0)) || return 2
    _dotfiles_require_command systemctl "$helper" || return
    command systemctl list-units --type=service "$filter"
}

services_active() { _dotfiles_list_services services_active --state=active "$@"; }
services_all() { _dotfiles_list_services services_all --all "$@"; }
services_running() { _dotfiles_list_services services_running --state=running "$@"; }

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

system_reboot() {
    (($# == 0)) || return 2
    _dotfiles_require_command sudo system_reboot || return
    command sudo reboot
}

system_shutdown() {
    (($# == 0)) || return 2
    _dotfiles_require_command sudo system_shutdown || return
    command sudo shutdown -h now
}

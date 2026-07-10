#!/usr/bin/env bash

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

services_active() {
    (($# == 0)) || return 2
    _dotfiles_require_command systemctl services_active || return
    command systemctl list-units --type=service --state=active
}

services_all() {
    (($# == 0)) || return 2
    _dotfiles_require_command systemctl services_all || return
    command systemctl list-units --type=service --all
}

services_running() {
    (($# == 0)) || return 2
    _dotfiles_require_command systemctl services_running || return
    command systemctl list-units --type=service --state=running
}

wg_up() {
    (($# <= 1)) || {
        printf 'Usage: wg_up [interface]\n' >&2
        return 2
    }
    _dotfiles_require_command sudo wg_up || return
    _dotfiles_require_command wg-quick wg_up || return
    local interface=${1:-wg0}
    command sudo wg-quick up "$interface"
}

wg_down() {
    (($# <= 1)) || {
        printf 'Usage: wg_down [interface]\n' >&2
        return 2
    }
    _dotfiles_require_command sudo wg_down || return
    _dotfiles_require_command wg-quick wg_down || return
    local interface=${1:-wg0}
    command sudo wg-quick down "$interface"
}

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

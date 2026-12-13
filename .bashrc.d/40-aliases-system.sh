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
services_failed() { _dotfiles_list_services services_failed --state=failed "$@"; }

services_installed() {
    (($# == 0)) || return 2
    _dotfiles_require_command systemctl services_installed || return
    command systemctl list-unit-files --type=service
}

logs() {
    if (($# < 1 || $# > 2)) || [[ -z $1 || ! ${2-100} =~ ^[1-9][0-9]*$ ]]; then
        printf 'Usage: logs <service> [lines]\n' >&2
        return 2
    fi
    _dotfiles_require_command journalctl logs || return
    command journalctl --unit="$1" --lines="${2-100}" --no-pager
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

alias boot_errors='journalctl -b -p err --no-pager'

boot_time() (
    (($# == 0)) || return 2
    _dotfiles_require_command systemd-analyze boot_time || return
    command systemd-analyze time || return
    set -o pipefail
    command systemd-analyze --no-pager blame | command sed -n '1,10p'
)

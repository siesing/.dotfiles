# shellcheck shell=bash

alias disk_free='df -hT -x tmpfs -x devtmpfs'
alias dir_size='du -sh --'
alias disks='lsblk -o NAME,SIZE,FSTYPE,TYPE,MOUNTPOINTS,MODEL'

# Keep byte counts and paths NUL-delimited through sorting and formatting.
_dotfiles_print_sizes() {
    local entry
    command numfmt -z --delimiter=$'\t' --to=iec |
        while IFS= read -r -d '' entry; do
            printf '%s\t%q\n' "${entry%%$'\t'*}" "${entry#*$'\t'}"
        done
}

# Keep earlier aliases from shadowing the bundled command.
unalias disk_usage 2>/dev/null || :
disk_usage() (
    if (($# > 1)); then
        printf 'Usage: disk_usage [directory]\n' >&2
        return 2
    fi
    local dir=${1:-.}
    [[ -d $dir ]] || {
        _dotfiles_error disk_usage "'$dir' is not a directory"
        return 1
    }
    set -o pipefail
    # du prints the parent total last. Only show its immediate children.
    command du -H -a --count-links -B1 -0 --max-depth=1 -- "$dir" |
        command sed -z '$d' | command sort -znr | _dotfiles_print_sizes
)

largest_files() (
    local dir=${1:-.} count=${2-10}
    if (($# > 2)) || [[ ! $count =~ ^[1-9][0-9]*$ ]]; then
        printf 'Usage: largest_files [directory [count]]\n' >&2
        return 2
    fi
    set -o pipefail
    _dotfiles_find_entries "$dir" -type f -printf '%s\t%p\0' |
        command sort -znr | command sed -zn "1,${count}p" | _dotfiles_print_sizes
)

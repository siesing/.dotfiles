# shellcheck shell=bash

_dotfiles_warn() { printf 'dotfiles: %s: %s\n' "$1" "$2" >&2; }

_dotfiles_error() {
    _dotfiles_warn "$1" "$2"
    return 1
}

_dotfiles_require_command() {
    command -v "$1" >/dev/null 2>&1 && return 0
    _dotfiles_error "$2" "required command not found: $1"
    return 127
}

_dotfiles_list_directory() {
    local tool
    for tool in eza exa; do
        if command -v "$tool" >/dev/null 2>&1; then
            command "$tool" -lag --group-directories-first --time-style=long-iso
            return
        fi
    done
    command ls -Alh --group-directories-first \
        --time-style="+%Y-%m-%d %H:%M" --color=auto
}

_dotfiles_print_directory_counts() {
    # Count each direct entry once, including hidden files and symlinks.
    local num_dirs num_files
    num_dirs=$(command find . -mindepth 1 -maxdepth 1 -type d -printf '\0' |
        command wc -c)
    num_files=$(command find . -mindepth 1 -maxdepth 1 ! -type d -printf '\0' |
        command wc -c)
    printf '(%d dir(s), %d file(s))\n' "$num_dirs" "$num_files"
}

# With no argument, list the current directory again.
cl() {
    if (($# > 1)); then
        printf 'Usage: cl [directory]\n' >&2
        return 2
    fi
    local dir=${1:-$PWD}

    if ! builtin cd -P -- "$dir"; then
        if [[ ! -e $dir ]]; then
            _dotfiles_error "cl" "'$dir' does not exist"
        elif [[ ! -d $dir ]]; then
            _dotfiles_error "cl" "'$dir' is not a directory"
        elif [[ ! -x $dir ]]; then
            _dotfiles_error "cl" "permission denied: '$dir'"
        else
            _dotfiles_error "cl" "failed to cd into '$dir' for an unknown reason"
        fi
        return 1
    fi

    _dotfiles_list_directory || _dotfiles_warn cl "listing failed"
    _dotfiles_print_directory_counts
}

mkcd() {
    if (($# != 1)); then
        printf 'Usage: mkcd <directory>\n' >&2
        return 2
    fi
    local dir=$1

    if [[ -e $dir && ! -d $dir ]]; then
        _dotfiles_error mkcd "'$dir' exists and is not a directory"
        return 1
    fi

    if ! command mkdir -p -- "$dir"; then
        _dotfiles_error mkcd "mkdir failed for '$dir'"
        return 1
    fi

    if ! builtin cd -P -- "$dir"; then
        _dotfiles_error mkcd "cannot cd into '$dir'"
        return 1
    fi
}

# A subshell keeps the cleanup traps and restrictive umask local to the backup.
bak() (
    if (($# != 1)); then
        printf 'Usage: bak <file>\n' >&2
        return 2
    fi

    local src=$1
    if [[ ! -f $src || -L $src ]]; then
        _dotfiles_error bak "'$src' is not a regular non-symlink file"
        return 1
    fi
    if [[ ! -r $src ]]; then
        _dotfiles_error bak "cannot read '$src'"
        return 1
    fi

    local base=$src.bak tmp error_file
    umask 077
    tmp=$(mktemp -- "${base}.tmp.XXXXXX") || return 1
    if ! error_file=$(mktemp -- "${base}.error.XXXXXX"); then
        rm -f -- "$tmp"
        return 1
    fi
    trap 'rm -f -- "$tmp" "$error_file"' EXIT INT TERM

    if ! command cp -a -- "$src" "$tmp"; then
        _dotfiles_error bak "copy failed"
        return 1
    fi

    # A hard link publishes the copy atomically and never replaces an existing path.
    local dst
    local -i index=0
    while :; do
        if ((index == 0)); then
            dst=$base
        else
            dst=$base.$index
        fi

        if command ln -T -- "$tmp" "$dst" 2>|"$error_file"; then
            command rm -f -- "$tmp" "$error_file"
            trap - EXIT INT TERM
            printf 'Created %s\n' "$dst"
            return 0
        fi
        if [[ -e $dst || -L $dst ]]; then
            ((++index))
            continue
        fi
        _dotfiles_error bak "cannot create '$dst': $(<"$error_file")"
        return 1
    done
)

ch() {
    if (($# != 1)); then
        printf 'Usage: ch <pattern>\n' >&2
        return 2
    fi
    local pattern=$1
    builtin fc -l 1 | command grep -F -- "$pattern"
    local -a statuses=("${PIPESTATUS[@]}")
    if ((statuses[0] != 0)); then
        _dotfiles_error ch "history search failed"
        return "${statuses[0]}"
    fi
    case ${statuses[1]} in
        0) return 0 ;;
        1)
            _dotfiles_warn ch "no matches for '$pattern'"
            return 1
            ;;
        *)
            _dotfiles_error ch "grep failed"
            return "${statuses[1]}"
            ;;
    esac
}

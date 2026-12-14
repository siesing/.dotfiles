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

_dotfiles_find_entries() {
    local dir=$1 caller
    shift
    [[ -d $dir ]] || {
        for caller in "${FUNCNAME[@]}"; do
            [[ $caller == _dotfiles_* ]] || break
        done
        _dotfiles_error "$caller" "'$dir' is not a directory"
        return 1
    }
    # find treats these starting paths as expressions, even after --.
    case $dir in
        -* | '!' | '(') dir=./$dir ;;
    esac
    command find -H "$dir" "$@"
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
    # Emit one type per entry so filenames never affect the counts.
    local counts
    counts=$(
        set -o pipefail
        command find . -mindepth 1 -maxdepth 1 -printf '%y\n' |
            command awk '$0 == "d" { dirs++ }
                END { printf "(%d dir(s), %d file(s))", dirs, NR - dirs }'
    ) || return
    printf '%s\n' "$counts"
}

# With no argument, list the current directory again.
cl() {
    if (($# > 1)); then
        printf 'Usage: cl [directory]\n' >&2
        return 2
    fi
    local dir=${1:-$PWD}

    if (($#)) && ! builtin cd -P -- "$dir"; then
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

up() {
    local levels=${1-1} dir i
    if (($# > 1)) || [[ ! $levels =~ ^[1-9][0-9]*$ ]]; then
        printf 'Usage: up [levels]\n' >&2
        return 2
    fi
    dir=$(builtin pwd -P) || return
    for ((i = 0; i < levels && ${#dir} > 0; ++i)); do
        dir=${dir%/*}
    done
    cl "${dir:-/}"
}

mkcd() {
    if (($# != 1)) || [[ -z $1 ]]; then
        printf 'Usage: mkcd <directory>\n' >&2
        return 2
    fi
    local dir=$1
    # Avoid CDPATH lookup and cd's special meaning for a lone dash.
    [[ $dir == /* ]] || dir=./$dir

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
    local follow=false
    case ${1-} in
        --follow)
            follow=true
            shift
            ;;
        --) shift ;;
    esac
    if (($# != 1)); then
        printf 'Usage: bak [--follow|--] <file>\n' >&2
        return 2
    fi

    local src=$1
    if [[ -L $src && $follow == false ]]; then
        _dotfiles_error bak "'$src' is a symbolic link. Use bak --follow to copy its target"
        return 1
    fi
    if [[ ! -f $src ]]; then
        _dotfiles_error bak "'$src' is not a regular file"
        return 1
    fi
    if [[ ! -r $src ]]; then
        _dotfiles_error bak "cannot read '$src'"
        return 1
    fi

    # Pin the source before creating any temporary files. By default stat
    # inspects the link itself, so a substituted symlink cannot match the fd.
    local source_fd identity stat_mode=-c
    [[ $follow == false ]] || stat_mode=-Lc
    identity=$(command stat "$stat_mode" '%d:%i' -- "$src") || return
    exec {source_fd}<"$src" || return
    local opened=/proc/self/fd/$source_fd
    if [[ ! -f $opened || $(command stat -Lc '%d:%i' -- "$opened") != "$identity" ]]; then
        _dotfiles_error bak "source changed before backup"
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

    if ! command cp --preserve=all --dereference -- "$opened" "$tmp"; then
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

#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# Helper functions for interactive Bash use (Linux only)
#
# Goals: Security (--), robust quoting, performance, clear error handling,
# and a strict "no eval" policy.
# -----------------------------------------------------------------------------

# --- Internal helpers --------------------------------------------------------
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

# cl  —  Change directory, list contents, and show file/dir count
# Usage: cl [dir]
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

    if command -v eza >/dev/null 2>&1; then
        command eza -lag --group-directories-first --time-style=long-iso ||
            _dotfiles_warn "cl" "listing failed"
    elif command -v exa >/dev/null 2>&1; then
        command exa -lag --group-directories-first --time-style=long-iso ||
            _dotfiles_warn "cl" "listing failed"
    else
        command ls -Alh --group-directories-first \
            --time-style="+%Y-%m-%d %H:%M" --color=auto ||
            _dotfiles_warn "cl" "listing failed"
    fi

    local num_dirs num_files
    num_dirs=$(command find . -mindepth 1 -maxdepth 1 -type d -printf '\0' |
        command wc -c)
    num_files=$(command find . -mindepth 1 -maxdepth 1 ! -type d -printf '\0' |
        command wc -c)
    printf '(%d dir(s), %d file(s))\n' "$num_dirs" "$num_files"
}

# mkcd  —  Create directory (including parents) and cd into it
# Usage: mkcd <directory>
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

    command mkdir -p -- "$dir" ||
        {
            _dotfiles_error mkcd "mkdir failed for '$dir'"
            return 1
        }

    builtin cd -P -- "$dir" ||
        {
            _dotfiles_error mkcd "cannot cd into '$dir'"
            return 1
        }
}

# bak  —  Create backup: file -> file.bak, or file.bak.N on collision
# Usage: bak <file>
bak() (
    if (($# != 1)); then
        printf 'Usage: bak <file>\n' >&2
        return 2
    fi
    local src=$1 base tmp dst error_file
    [[ -f $src && ! -L $src ]] ||
        {
            _dotfiles_error bak "'$src' is not a regular non-symlink file"
            return 1
        }
    [[ -r $src ]] || {
        _dotfiles_error bak "cannot read '$src'"
        return 1
    }
    base=$src.bak
    umask 077
    tmp=$(mktemp -- "${base}.tmp.XXXXXX") || return 1
    error_file=$(mktemp -- "${base}.error.XXXXXX") ||
        {
            rm -f -- "$tmp"
            return 1
        }
    trap 'rm -f -- "$tmp" "$error_file"' EXIT INT TERM
    command cp -a -- "$src" "$tmp" ||
        {
            _dotfiles_error bak "copy failed"
            return 1
        }
    local -i index=0
    while :; do
        ((index == 0)) && dst=$base || dst=$base.$index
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

# ch  —  Search command history (literal match, robust against options)
# Usage: ch <pattern>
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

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

# cl  —  Change directory, list contents, and show file/dir count
# Usage: cl [dir]
cl() {
    local -r dir="${1:-$PWD}"

    # EAFP Principle: Attempt the action first, then handle exceptions.
    if ! builtin cd -P -- "$dir"; then
        # If cd fails, now we diagnose the reason for a better error message.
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

    if [[ ! -r . ]]; then
        _dotfiles_warn "cl" "cannot read directory contents (permission denied)"
        return 0
    fi

    # List contents. Flags like --group-directories-first are GNU-specific.
    if command -v eza >/dev/null 2>&1; then
        eza -lag --group-directories-first --time-style=long-iso || _dotfiles_warn "cl" "listing failed"
    elif command -v exa >/dev/null 2>&1; then
        exa -lag --group-directories-first --time-style=long-iso || _dotfiles_warn "cl" "listing failed"
    else
        command ls -Alh --group-directories-first --time-style="+%Y-%m-%d %H:%M" --color=auto || _dotfiles_warn "cl" "listing failed"
    fi

    # Count files & directories using find for performance
    (
        local -i num_dirs=0 num_files=0

        if find . -maxdepth 1 -printf '' 2>/dev/null; then # GNU/BSD-find detected
            num_dirs=$(find . -mindepth 1 -maxdepth 1 -type d -print0 | grep -cz . || true)
            num_files=$(find . -mindepth 1 -maxdepth 1 ! -type d -print0 | grep -cz . || true)
        else
            # BusyBox or ancient find – fall back to the old glob method
            local f
            shopt -s nullglob dotglob
            for f in * .[!.]* ..?*; do
                if [[ -d $f ]]; then
                    ((num_dirs++))
                else
                    ((num_files++))
                fi
            done
        fi
        printf '(%d dir(s), %d file(s))\n' "$num_dirs" "$num_files"
    )
}

# mkcd  —  Create directory (including parents) and cd into it
# Usage: mkcd <directory>
mkcd() {
    if (($# != 1)); then
        printf 'Usage: mkcd <directory>\n' >&2
        return 2
    fi
    local -r dir="$1"

    if [[ -e $dir && ! -d $dir ]]; then
        _dotfiles_error "mkcd" "'$dir' exists and is not a directory"
    fi

    if ! mkdir -p -- "$dir"; then
        _dotfiles_error "mkcd" "mkdir failed for '$dir'"
    fi

    if ! builtin cd -P -- "$dir"; then
        # If cd fails after a successful mkdir, attempt to clean up the directory.
        # 'rmdir' is safe as it only removes empty directories.
        # A warning is only shown if the cleanup itself fails.
        rmdir -- "$dir" 2>/dev/null || _dotfiles_warn "mkcd" "Leftover directory: '$dir' could not be removed."
        _dotfiles_error "mkcd" "Failed to cd into '$dir' after creation"
    fi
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
    if (($# == 0)); then
        printf 'Usage: ch <pattern>\n' >&2
        return 2
    fi
    local -r pattern="$1"

    if ! builtin fc -l 1 | grep -F -- "$pattern"; then
        if (($? == 1)); then
            _dotfiles_warn "ch" "no matches for '$pattern'"
        else
            _dotfiles_error "ch" "history search failed"
        fi
        return 1
    fi
}

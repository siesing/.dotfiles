# shellcheck shell=bash

extract() {
    if (($# != 1)); then
        printf 'Usage: extract <archive>\n' >&2
        return 2
    fi
    local src=$1 dest=$1.extracted tool name
    [[ -f $src && -r $src ]] || {
        _dotfiles_error extract "cannot read archive '$src'"
        return 1
    }
    name=${src##*/}
    case ${name,,} in
        *.tar | *.tar.gz | *.tar.bz2 | *.tar.xz | *.tar.zst | *.tar.lz | *.tar.lzma | *.tar.z | \
            *.tgz | *.tbz | *.tbz2 | *.txz | *.tzst) tool=tar ;;
        *.gz) tool=gzip ;;
        *.bz2) tool=bzip2 ;;
        *.xz) tool=xz ;;
        *) tool=bsdtar ;;
    esac
    _dotfiles_require_command "$tool" extract || return
    command mkdir -m 700 -- "$dest" || return
    case $tool in
        tar) command tar --force-local --no-same-owner --no-same-permissions -xf "$src" -C "$dest" ;;
        bsdtar) command bsdtar --no-same-owner --no-same-permissions -xf "$src" -C "$dest" ;;
        *)
            command "$tool" -dc <"$src" >"$dest/${name%.*}"
            ;;
    esac || {
        _dotfiles_error extract "extraction failed, inspect '$dest' for partial files"
        return 1
    }
    printf 'Extracted to %s\n' "$dest"
}

count_files() {
    if (($# > 1)); then
        printf 'Usage: count_files [directory]\n' >&2
        return 2
    fi
    _dotfiles_require_command find count_files || return
    local count
    count=$(
        _dotfiles_find_entries "${1:-.}" -type f -printf '\0' | command wc -c
        local pipeline_status=("${PIPESTATUS[@]}")
        ((pipeline_status[0] == 0)) || exit "${pipeline_status[0]}"
        ((pipeline_status[1] == 0)) || exit "${pipeline_status[1]}"
    ) || return
    printf '%s\n' "$count"
}

_dotfiles_find_name() {
    local type=$1
    shift
    if (($# < 1 || $# > 2)) || [[ -z $1 ]]; then
        printf 'Usage: %s <text> [directory]\n' "${FUNCNAME[1]}" >&2
        return 2
    fi
    local dir=${2:-.} text=$1
    # Escape find's pattern syntax so input always means literal text.
    text=${text//\\/\\\\}
    text=${text//\*/\\*}
    text=${text//\?/\\?}
    text=${text//\[/\\[}
    _dotfiles_find_entries "$dir" -type "$type" -iname "*$text*"
}

ff() { _dotfiles_find_name f "$@"; }
fdir() { _dotfiles_find_name d "$@"; }

empty_dirs() {
    if (($# > 1)); then
        printf 'Usage: empty_dirs [directory]\n' >&2
        return 2
    fi
    _dotfiles_find_entries "${1:-.}" -type d -empty
}

broken_links() {
    if (($# > 1)); then
        printf 'Usage: broken_links [directory]\n' >&2
        return 2
    fi
    _dotfiles_find_entries "${1:-.}" -type l -xtype l
}

search_text() {
    if (($# < 1 || $# > 2)) || [[ -z $1 ]]; then
        printf 'Usage: search_text <text> [directory]\n' >&2
        return 2
    fi
    local dir=${2:-.}
    [[ $dir != - ]] || dir=./-
    [[ -d $dir ]] || {
        _dotfiles_error search_text "'$dir' is not a directory"
        return 1
    }
    if command -v rg >/dev/null 2>&1; then
        command rg --no-config --hidden --no-ignore -g '!.git' -nHF -- "$1" "$dir"
    else
        command grep -rIFnH --exclude-dir=.git -- "$1" "$dir"
    fi
}

recent_files() {
    local minutes=${1-60} dir=${2:-.}
    if (($# > 2)) || [[ ! $minutes =~ ^[1-9][0-9]*$ ]]; then
        printf 'Usage: recent_files [minutes [directory]]\n' >&2
        return 2
    fi
    _dotfiles_find_entries "$dir" -type f -mmin "-$minutes"
}

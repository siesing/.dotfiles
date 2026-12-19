# shellcheck shell=bash
# Non-interactive SSH shells also need user-installed commands.
case ":${PATH-}:" in
    *":$HOME/.local/bin:"*) ;;
    *) export PATH="$HOME/.local/bin${PATH:+:$PATH}" ;;
esac

[[ $- != *i* ]] && return

# One-line prompt using standard terminal characters.
if [[ ${TERM:-dumb} == dumb || -n ${NO_COLOR:-} ]]; then
    PS1='\W \$ '
else
    PS1='\[\e[1;36m\]\W\[\e[0m\] \$ '
fi
export -n PS1

if [[ -r $HOME/.bash_aliases ]]; then
    # shellcheck source=/dev/null
    source "$HOME/.bash_aliases"
fi

if [[ -r $HOME/.alias ]]; then
    # shellcheck source=/dev/null
    source "$HOME/.alias"
fi

if [[ -d $HOME/.bashrc.d ]]; then
    for _dotfiles_rc_file in "$HOME"/.bashrc.d/*.sh; do
        [[ -r $_dotfiles_rc_file ]] || continue
        # Parse bundled modules without expanding aliases such as up in up().
        # Local overrides from 90 onward keep the caller's alias settings.
        if [[ ${_dotfiles_rc_file##*/} == [1-8][0-9]-*.sh ]] && shopt -q expand_aliases; then
            shopt -u expand_aliases
            # shellcheck disable=SC1090
            source "$_dotfiles_rc_file"
            shopt -s expand_aliases
        else
            # shellcheck disable=SC1090
            source "$_dotfiles_rc_file"
        fi
    done
    unset _dotfiles_rc_file
fi

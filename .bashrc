# shellcheck shell=bash
[[ $- != *i* ]] && return

# The prompt icons require a Nerd Font.
export PS1="\w\n   "

if [[ -r $HOME/.alias ]]; then
    # shellcheck source=/dev/null
    source "$HOME/.alias"
fi

if [[ -d $HOME/.bashrc.d ]]; then
    for _dotfiles_rc_file in "$HOME"/.bashrc.d/*.sh; do
        [[ -r $_dotfiles_rc_file ]] || continue
        # The glob determines the source path at runtime. Check each module separately.
        # shellcheck disable=SC1090
        source "$_dotfiles_rc_file"
    done
    unset _dotfiles_rc_file
fi

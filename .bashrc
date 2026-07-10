# There are 3 different types of shells in bash: the login shell, normal shell
# and interactive shell. Login shells read ~/.profile and interactive shells
# read ~/.bashrc; in our setup, /etc/profile sources ~/.bashrc - thus all
# settings made here will also take effect in a login shell.
#
# NOTE: It is recommended to make language settings in ~/.profile rather than
# here, since multilingual X sessions would not work properly if LANG is over-
# ridden in every subshell.

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

export PS1="\w\n   " ## requires a nerd font to display correctly

if [[ -r $HOME/.alias ]]; then source "$HOME/.alias"; fi

# Load user specific aliases and functions
if [[ -d $HOME/.bashrc.d ]]; then
	for _dotfiles_rc_file in "$HOME"/.bashrc.d/*.sh; do
		[[ -r $_dotfiles_rc_file ]] || continue
		source "$_dotfiles_rc_file"
	done
    unset _dotfiles_rc_file
fi

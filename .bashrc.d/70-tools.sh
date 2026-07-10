# shellcheck shell=bash
# Optional command-line tool integrations belong in this module.

install_codex() {
    _dotfiles_require_command npm install_codex || return
    command npm install -g @openai/codex
}

install_opencode() {
    _dotfiles_require_command npm install_opencode || return
    command npm install -g opencode-ai
}

install_pi() {
    _dotfiles_require_command npm install_pi || return
    command npm install -g --ignore-scripts @earendil-works/pi-coding-agent
}

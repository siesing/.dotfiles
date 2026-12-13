# shellcheck shell=bash

export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
# shellcheck source=/dev/null
[[ -s $NVM_DIR/nvm.sh ]] && source "$NVM_DIR/nvm.sh"
# shellcheck source=/dev/null
[[ -s $NVM_DIR/bash_completion ]] && source "$NVM_DIR/bash_completion"

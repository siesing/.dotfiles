# shellcheck shell=bash

# Keep shortcuts such as cd=cl out of NVM's own function definitions.
if [[ -s $NVM_DIR/nvm.sh ]]; then
    if shopt -q expand_aliases; then
        shopt -u expand_aliases
        # shellcheck source=/dev/null
        source "$NVM_DIR/nvm.sh"
        shopt -s expand_aliases
    else
        # shellcheck source=/dev/null
        source "$NVM_DIR/nvm.sh"
    fi
fi

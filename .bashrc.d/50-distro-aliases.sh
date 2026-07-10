# Distro specific aliases
# Uncomment for your specific distro

#######################
# Arch
#######################

# pacman
# alias pacman-refresh='sudo pacman -Syy'                            # refresh repositories
# alias pacman-upgrade='sudo pacman -Syu'                            # update system
# alias pacman-install='sudo pacman -Syu'                            # install
# alias pacman-search='sudo pacman -Ss'                              # search
# alias pacman-searchins='sudo pacman -Qs'                           # search installed packages
# alias pacman-remove='sudo pacman -Rns'                             # remove the package, avoid orphaned dependencies and erase its global configuration
# alias pacman-info='sudo pacman -Qi'                                # view package information
# alias pacman-list='sudo pacman -Qet'                               # list packages that you explicitly installed and that aren’t dependencies of some other package.
# alias pacman-orphans='sudo pacman -Qdtq'                           # list orphaned packages
# alias pacman-removeorphans='sudo pacman -Qdtq | pacman -Rns -'     # remove orphaned packages
# alias pacman-clean-cache='pacman -Scc'                             # clean cache

# # yay
# alias yay-install='yay -S'                                  # yay install
# alias yay-search='yay -Ss'                                  # yay search

# # Update mirrors
# alias reflector-mirrors='sudo reflector --country Sweden --age 24 --sort rate --protocol https --save /etc/pacman.d/mirrorlist --verbose'

#######################
# openSUSE Tumbleweed
#######################

# zypper
# alias zypper-refresh='sudo zypper ref'                         # refresh repositories
# alias zypper-upgrade='sudo zypper dup --allow-vendor-change'   # upgrade OpenSUSE Tumbleweed
# alias zypper-install='sudo zypper in'                          # install a package
# alias zypper-remove='sudo zypper rm --clean-deps'              # remove a package and unneeded dependencies
# alias zypper-search='sudo zypper se'                           # search for package
# alias zypper-info='sudo zypper if'                             # view package information
# alias zypper-list='sudo zypper search -i'                      # list installed packages
# alias zypper-orphans='sudo zypper packages --orphaned'         # list all orphaned packages

#######################
# Fedora
#######################

# dnf
# alias dnf-update='sudo dnf check-update'                    # check for available package updates
# alias dnf-upgrade='sudo dnf upgrade'                        # upgrade system
# alias dnf-install='sudo dnf install'                        # install a package
# alias dnf-remove='sudo dnf remove'                          # remove a package
# alias dnf-search='sudo dnf search'                          # search for package
# alias dnf-clean='sudo dnf clean all'                        # clean system
# alias dnf-info='sudo dnf info'                              # view package information
# alias dnf-list='sudo dnf list installed'                    # list installed packages

#######################
# Debian/Ubuntu
#######################

# apt
alias apt-update='sudo apt update'                          # update package lists
alias apt-upgrade='sudo apt upgrade'                        # upgrade system
alias apt-install='sudo apt install'                        # install a package
alias apt-remove='sudo apt remove'                          # remove a package
alias apt-autoremove='sudo apt autoremove'                  # remove unused dependencies
alias apt-search='apt-cache search'                         # search for a package
alias apt-clean='sudo apt clean'                            # clean up downloaded package files
alias apt-info='apt-cache show'                             # view package information
alias apt-list='apt list --installed'                       # list installed packages

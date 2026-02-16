# lt — sort files by file size
alias lt='ls --human-readable --size -1 -S --classify --group-directories-first'
# ls — list with colored output
alias ls='ls --color=auto'
# la — list all files including hidden files
alias la='ls -A'
# ll — list with long format - show permissions
alias ll='ls -l'
# lla — list all files including hidden files with long format - show permissions
alias lla='ll -A'
# sl — create symlink | /sourcepath /destinationpath
alias sl='ln -s '
# cpv — copy with progress bar
alias cpv='rsync -ah --info=progress2'
# md — create a directory and all parent directories with verbosity
alias md='make_cd'
# rd — remove a directory with all its contents (including all interior directories)
alias rd='rm -rf'
# . — go up one directory
alias .='cd ..'
# .. — go up two directories
alias ..='cd ../..'
# ... — go up three directories
alias ...='cd ../../..'
# tarc — view .tar content
alias tarc='tar -tvf'
# nano — open file with nano
alias nano='sudo nano'
# vim — open file with vim
alias vim='sudo vim'
# count — count number of files in directory
alias count='find . -type f | wc -l'
# h — view the bash history
alias h='history'
# exe — make script file executable
alias exe='chmod +x'
# grep — grep with colored output
alias grep='grep --color=auto'
# wget — wget with continue
alias wget='wget -c'

# activeservices — list active (running and exited) services
alias activeservices='sudo systemctl list-units --type=service'
# allservices — list all services (active and inactive)
alias allservices='sudo systemctl list-units --type=service'
# runningservices — list only running services
alias runningservices='sudo systemctl list-units --type=service'

# myip — show public IP
alias myip='curl ipinfo.io/ip'
# openports — show open ports
alias openports='netstat -tulanp'
# now — date and time
alias now='date +"%Y-%m-%d" && date +"%T"'
# x — exit
alias x='exit'
# bye — exit
alias bye='exit'
# c — clear console
alias c='clear'
# reboot — reboot
alias reboot='sudo reboot'
# shutdown — shutdown straight away
alias shutdown='sudo shutdown -h now'

# private aliases
# wgup — wireguard ovpn up
alias wgup='wg-quick up wg0'
# wgdown — wireguard ovpn down
alias wgdown='wg-quick down wg0'
# server — ssh into home server
alias server='ssh siesing@192.168.20.40'
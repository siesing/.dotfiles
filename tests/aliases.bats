load test_helper

setup() {
    setup_test_home
    mkdir -p -- "$HOME/.bashrc.d"

    # Exclude machine-local modules even when they exist in the checkout.
    local module
    while IFS= read -r -d '' module; do
        [[ -e $REPO_ROOT/home/$module ]] || continue
        ln -s -- "$REPO_ROOT/home/$module" "$HOME/$module"
    done < <(git -C "$REPO_ROOT/home" ls-files -z --cached --others --exclude-standard -- '.bashrc.d/*.sh')
    wait "$!"
}

@test "each bundled module preserves shell options, IFS and umask" {
    for module in "$HOME"/.bashrc.d/*.sh; do
        assert_source_preserves_state "$module"
    done
}

@test "interactive startup preserves shell options, IFS and umask" {
    assert_source_preserves_state "$REPO_ROOT/home/.bashrc" -i
}

@test "interactive startup provides the expected aliases without shadowing generic commands" {
    run -0 bash --noprofile --rcfile "$REPO_ROOT/home/.bashrc" -ic '
        [[ ${BASH_ALIASES[lns]} == "ln -s --" ]] || exit 1
        [[ ${BASH_ALIASES[finfo]} == "flatpak info" ]] || exit 1
        for action in update upgrade install remove autoremove search info list clean upgradable; do
            alias "a$action" >/dev/null || exit 1
            ! alias "apt-$action" >/dev/null 2>&1 || exit 1
            ! alias "$action" >/dev/null 2>&1 || exit 1
        done
        for name in . cd rd md nano vim count myip openports wgup wgdown; do
            ! alias "$name" >/dev/null 2>&1 || exit 1
        done
    '
}

@test "Debian and Ubuntu shortcuts map to the expected APT commands" {
    run -0 bash --noprofile --norc -c '
        source "$HOME/.bashrc.d/50-apt-aliases.sh" || exit 1
        [[ ${#BASH_ALIASES[@]} == 10 ]] || exit 1
        for action in update upgrade install remove autoremove clean; do
            [[ ${BASH_ALIASES[a$action]} == "sudo apt $action" ]] || exit 1
        done
        [[ ${BASH_ALIASES[asearch]} == "apt-cache search" ]] || exit 1
        [[ ${BASH_ALIASES[ainfo]} == "apt-cache show" ]] || exit 1
        [[ ${BASH_ALIASES[alist]} == "apt list --installed" ]] || exit 1
        [[ ${BASH_ALIASES[aupgradable]} == "apt list --upgradable" ]]
    '
}

@test "wget resumes only when invoked through wgetc" {
    stub_command wget 'printf "args %s\n" "$*"'
    run -0 bash --noprofile --rcfile "$REPO_ROOT/home/.bashrc" -ic '
        wget example.test/file
        wgetc example.test/file
    '
    [[ $output == *$'args example.test/file\nargs -c example.test/file' ]]
}

@test "cd stays silent, defaults to HOME and remembers the previous directory after cl" {
    run -0 bash --noprofile --rcfile "$REPO_ROOT/home/.bashrc" -ic '
        [[ $(cd "$TEST_ROOT" && pwd) == "$TEST_ROOT" ]] || exit 1
        cd -P -- "$TEST_ROOT" || exit 1
        cd && [[ $PWD == "$HOME" ]] || exit 1
        cl >/dev/null || exit 1
        cd - >/dev/null && [[ $PWD == "$TEST_ROOT" ]]
    '
}

@test "dot shortcuts ascend one to three levels and list the destination" {
    stub_command eza ':'
    mkdir -p -- "$TEST_ROOT/a/b/c/d/e/f"
    run -0 bash --noprofile --rcfile "$REPO_ROOT/home/.bashrc" -ic '
        cd "$TEST_ROOT/a/b/c/d/e/f" >/dev/null || exit 1
        .. && [[ $PWD == "$TEST_ROOT/a/b/c/d/e" ]] || exit 1
        ... && [[ $PWD == "$TEST_ROOT/a/b/c" ]] || exit 1
        .... && [[ $PWD == "$TEST_ROOT" ]]
    '
    [[ "$output" == *"(1 dir(s), 0 file(s))"* ]]
}

@test "interactive startup exposes system helper functions" {
    run -0 bash --noprofile --rcfile "$REPO_ROOT/home/.bashrc" -ic '
        for helper in count_files public_ip open_ports services_active \
            services_all services_running wg_up wg_down system_reboot \
            system_shutdown; do
            declare -F "$helper" >/dev/null || exit 1
        done
    '
}

@test "dot_help lists exactly the bundled aliases, public functions and cd" {
    run -0 env -i HOME="$HOME" PATH="$PATH" bash --noprofile --rcfile "$REPO_ROOT/home/.bashrc" -ic '
        help_text=$(dot_help) || exit 1
        declare -A commands=([cd]=1)
        shopt -s extdebug
        for name in "${!BASH_ALIASES[@]}" $(compgen -A function); do
            [[ $name == _* ]] && continue
            if [[ ! -v BASH_ALIASES[$name] && $(declare -F "$name") != *"$HOME/.bashrc.d/"* ]]; then
                continue
            fi
            commands[$name]=1
        done
        while read -r name rest; do
            [[ -z $name || $name == ────────── ]] && continue
            [[ -v commands[$name] ]] || {
                echo "Unknown or duplicate command in help: $name"
                exit 1
            }
            unset "commands[$name]"
        done <<<"$help_text"
        if ((${#commands[@]})); then
            echo "Missing help for ${!commands[*]}"
            exit 1
        fi
    '
}

@test "dot_help filters by category or command and diagnoses unknown topics" {
    source "$FUNCTIONS_FILE"
    source "$REPO_ROOT/home/.bashrc.d/85-dotfiles.sh"
    run -0 dot_help network
    [[ $output == "──────────  [NETWORK]"* ]]
    [[ $output == *local_ips* && $output == *port_info* && $output != *ainstall* ]]
    local network_help=$output
    run -0 dot_help NETWORK
    [[ $output == "$network_help" ]]
    run -0 dot_help logs
    [[ $output == 'logs SERVICE'* && $output != *services_failed* ]]
    run -1 dot_help missing
    run -2 dot_help one two
}

@test "Flatpak shortcuts distinguish installed apps, available updates and running apps" {
    stub_command flatpak 'printf "flatpak %s\n" "$*"'
    run -0 bash --noprofile --rcfile "$REPO_ROOT/home/.bashrc" -ic '
        flist
        fupdates
        frunning
    '
    [[ $output == *$'flatpak list --app\nflatpak remote-ls --updates\nflatpak ps'* ]]
}

@test "disk_usage replaces earlier aliases and allows later local overrides" {
    echo "alias disk_usage=old" >"$HOME/.alias"
    run -0 bash --noprofile --rcfile "$REPO_ROOT/home/.bashrc" -ic '
        [[ $(type -t disk_usage) == function ]]
    '
    echo "alias disk_usage=local_override" >"$HOME/.bashrc.d/90-local.sh"
    run -0 bash --noprofile --rcfile "$REPO_ROOT/home/.bashrc" -ic '
        [[ ${BASH_ALIASES[disk_usage]} == local_override ]]
    '
}

@test "disk aliases report storage and forward paths with spaces" {
    for tool in df lsblk du; do
        stub_command "$tool" 'printf "%s" "${0##*/}"; printf " <%s>" "$@"; echo'
    done
    run -0 bash --noprofile --rcfile "$REPO_ROOT/home/.bashrc" -ic '
        disk_free
        disks
        dir_size "-my files"
    '
    [[ $output == *'df <-hT> <-x> <tmpfs> <-x> <devtmpfs>'* ]]
    [[ $output == *'lsblk <-o> <NAME,SIZE,FSTYPE,TYPE,MOUNTPOINTS,MODEL>'* ]]
    [[ $output == *'du <-sh> <--> <-my files>'* ]]
}

@test "home changes directory silently and now prints two lines from one date call" {
    stub_command date 'echo "$1" >>"$TEST_ROOT/date-args"; /bin/date -u -d @0 "$@"'
    run -0 bash --noprofile --rcfile "$REPO_ROOT/home/.bashrc" -ic '
        home
        [[ $PWD == "$HOME" ]] || exit 1
        now
    '
    [[ $output == *$'1970-01-01\n00:00:00'* ]]
    [[ $output != *"dir(s)"* ]]
    [ "$(cat "$TEST_ROOT/date-args")" = "+%F%n%T" ]
}

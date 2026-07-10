# Dotfiles Refactor Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Refactor the public Debian/Ubuntu-oriented dotfiles package into safe, modular Bash configuration with tested helpers, non-colliding aliases, local Git identity, distribution-neutral Fastfetch, safe Stow behavior, and current documentation.

**Architecture:** Keep `stow .` as the deployment model. Establish regression tests against the current files, fix behavior before moving it, then rename the Bash modules into deterministic numeric order. Finish with isolated configuration changes, one local verification entry point, and documentation in the repository's existing playful tone.

**Tech Stack:** Bash 5+, GNU coreutils/findutils, Bats, ShellCheck, shfmt, GNU Stow, Git, Fastfetch JSONC.

## Global Constraints

- Target Debian/Ubuntu; keep Arch, openSUSE, and Fedora examples commented.
- Preserve and intentionally integrate the four pre-existing working-tree changes.
- Do not add CI or automatic dependency installation.
- Tests use temporary `HOME`, no network, no `sudo`, and no real dotfile writes.
- Sourced modules must not change caller options, traps, `IFS`, `umask`, or `noclobber`.
- Keep README playful and enthusiastic while making instructions precise.
- Delete Alacritty, Kitty, and `.bashrc.d/kitty.sh` without replacement.
- Stage explicit paths only; never run `git add -A` in this dirty worktree.
- Reverify current installer commands against primary documentation in Task 8.

## File Map

- `.bashrc`: interactive guard and deterministic `*.sh` loader.
- `.bashrc.d/10-environment.sh`: guarded NVM loading.
- `.bashrc.d/20-functions.sh`: general helpers.
- `.bashrc.d/30-aliases-core.sh`: transparent aliases.
- `.bashrc.d/40-aliases-system.sh`: systemd, networking, WireGuard, reboot/shutdown.
- `.bashrc.d/50-distro-aliases.sh`: package aliases.
- `.bashrc.d/60-flatpak-aliases.sh`: Flatpak aliases.
- `.bashrc.d/70-tools.sh`: Codex, OpenCode, and Pi installers.
- `.bashrc.d/90-local.sh.example`: local override documentation.
- `tests/*.bats`: functions, loader, aliases, tools, Git, repository, and Stow.
- `scripts/check`: canonical local verification.
- `.gitconfig`, `.gitignore`, `.stow-local-ignore`, Fastfetch, and README: public configuration.
- Delete both terminal config trees and the Kitty alias module.

---

### Task 1: Establish tests and repair `bak`

**Files:**
- Create: `tests/functions.bats`
- Create: `scripts/check`
- Modify: `.bashrc.d/general_functions.sh:9-136`

**Interfaces:**
- Produces `_dotfiles_warn COMPONENT MESSAGE`, `_dotfiles_error COMPONENT MESSAGE`, and `bak FILE`.

- [ ] **Step 1: Verify test prerequisites**

Run: `command -v bats shellcheck shfmt`

Expected: three paths. If one is missing, stop and ask the user to install that named tool; do not install it.

- [ ] **Step 2: Create the initial check script**

    #!/usr/bin/env bash
    set -u
    repo_root=$(builtin cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
    builtin cd -- "$repo_root" || exit 1
    required=(bash shellcheck shfmt bats)
    missing=()
    for tool in "${required[@]}"; do
        command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
    done
    if ((${#missing[@]})); then
        printf 'Missing required tool: %s\n' "${missing[@]}" >&2
        exit 2
    fi
    mapfile -d '' shell_files < <(
        find . -path './.git' -prune -o -type f -name '*.sh' -print0
    )
    bash -n "${shell_files[@]}"
    shellcheck -x "${shell_files[@]}"
    shfmt -d -i 4 -ci "${shell_files[@]}"
    bats tests

Run: `chmod +x scripts/check`.

- [ ] **Step 3: Add failing Bats coverage**

Create `tests/functions.bats`:

    setup() {
        REPO_ROOT=$(builtin cd -- "$BATS_TEST_DIRNAME/.." && pwd -P)
        FUNCTIONS_FILE="${FUNCTIONS_FILE:-$REPO_ROOT/.bashrc.d/general_functions.sh}"
        TEST_ROOT=$(mktemp -d)
    }
    teardown() { rm -rf -- "$TEST_ROOT"; }

    @test "bak creates .bak and .bak.1 without shell-state leaks" {
        printf 'payload\n' >"$TEST_ROOT/source file"
        run env FUNCTIONS_FILE="$FUNCTIONS_FILE" TEST_ROOT="$TEST_ROOT" \
            bash --noprofile --norc -c '
                source "$FUNCTIONS_FILE"; umask 0022; set +o noclobber
                bak "$TEST_ROOT/source file"; bak "$TEST_ROOT/source file"
                printf "umask=%s\n" "$(umask)"
                set -o | command grep "^noclobber"
            '
        [ "$status" -eq 0 ]
        [ -f "$TEST_ROOT/source file.bak" ]
        [ -f "$TEST_ROOT/source file.bak.1" ]
        [ "$(find "$TEST_ROOT" -maxdepth 1 -type f | wc -l)" -eq 3 ]
        [[ "$output" == *"umask=0022"* ]]
        [[ "$output" == *"noclobber"*off* ]]
    }

    @test "bak rejects missing and symlink sources without artifacts" {
        ln -s missing "$TEST_ROOT/link"
        run env FUNCTIONS_FILE="$FUNCTIONS_FILE" TEST_ROOT="$TEST_ROOT" \
            bash -c 'source "$FUNCTIONS_FILE"; bak "$TEST_ROOT/missing"'
        [ "$status" -ne 0 ]
        run env FUNCTIONS_FILE="$FUNCTIONS_FILE" TEST_ROOT="$TEST_ROOT" \
            bash -c 'source "$FUNCTIONS_FILE"; bak "$TEST_ROOT/link"'
        [ "$status" -ne 0 ]
        [ ! -e "$TEST_ROOT/link.bak" ]
    }

Run: `bats tests/functions.bats`

Expected: FAIL; old code creates `.bak.0`, leaks a temporary file/state, and succeeds for a missing source.

- [ ] **Step 4: Replace strict mode, helpers, and `bak`**

Remove the sourced strict-mode block. Define:

    _dotfiles_warn() { printf 'dotfiles: %s: %s\n' "$1" "$2" >&2; }
    _dotfiles_error() { _dotfiles_warn "$1" "$2"; return 1; }

    bak() (
        if (($# != 1)); then printf 'Usage: bak <file>\n' >&2; return 2; fi
        local src=$1 base tmp dst error_file
        [[ -f $src && ! -L $src ]] ||
            { _dotfiles_error bak "'$src' is not a regular non-symlink file"; return 1; }
        [[ -r $src ]] || { _dotfiles_error bak "cannot read '$src'"; return 1; }
        base=$src.bak
        umask 077
        tmp=$(mktemp -- "${base}.tmp.XXXXXX") || return 1
        error_file=$(mktemp -- "${base}.error.XXXXXX") ||
            { rm -f -- "$tmp"; return 1; }
        trap 'rm -f -- "$tmp" "$error_file"' EXIT INT TERM
        command cp -a -- "$src" "$tmp" ||
            { _dotfiles_error bak "copy failed"; return 1; }
        local -i index=0
        while :; do
            ((index == 0)) && dst=$base || dst=$base.$index
            if command ln -T -- "$tmp" "$dst" 2>"$error_file"; then
                command rm -f -- "$tmp" "$error_file"
                trap - EXIT INT TERM
                printf 'Created %s\n' "$dst"
                return 0
            fi
            if [[ -e $dst || -L $dst ]]; then ((index++)); continue; fi
            _dotfiles_error bak "cannot create '$dst': $(<"$error_file")"
            return 1
        done
    )

Rename all current `_warn`/`_die` calls to the new private names; later tasks add their missing returns.

- [ ] **Step 5: Verify green and commit**

Run:

    bats tests/functions.bats
    bash -n .bashrc.d/general_functions.sh
    shellcheck .bashrc.d/general_functions.sh tests/functions.bats
    shfmt -d -i 4 -ci .bashrc.d/general_functions.sh scripts/check

Expected: all exit 0.

    git add scripts/check tests/functions.bats .bashrc.d/general_functions.sh
    git commit -m "fix(shell): make bak atomic and state-safe"

### Task 2: Repair `mkcd`

**Files:** Modify `tests/functions.bats` and `.bashrc.d/general_functions.sh`.

**Interfaces:** Produces `mkcd DIR` with immediate failure returns and no cleanup.

- [ ] **Step 1: Add tests**

    @test "mkcd creates and enters exactly one directory" {
        run env FUNCTIONS_FILE="$FUNCTIONS_FILE" TEST_ROOT="$TEST_ROOT" \
            bash -c 'source "$FUNCTIONS_FILE"; mkcd "$TEST_ROOT/new dir"; pwd'
        [ "$status" -eq 0 ]
        [[ "$output" == *"$TEST_ROOT/new dir"* ]]
    }

    @test "mkcd stops after the first error" {
        touch "$TEST_ROOT/existing"
        run env FUNCTIONS_FILE="$FUNCTIONS_FILE" TEST_ROOT="$TEST_ROOT" \
            bash -c 'source "$FUNCTIONS_FILE"; mkcd "$TEST_ROOT/existing"'
        [ "$status" -eq 1 ]
        [[ "$output" == *"is not a directory"* ]]
        [[ "$output" != *"mkdir failed"* && "$output" != *"cannot cd"* ]]
    }

    @test "mkcd requires one argument" {
        run bash -c 'source "$1"; mkcd' _ "$FUNCTIONS_FILE"; [ "$status" -eq 2 ]
        run bash -c 'source "$1"; mkcd a b' _ "$FUNCTIONS_FILE"; [ "$status" -eq 2 ]
    }

Run: `bats tests/functions.bats --filter mkcd`

Expected: FAIL with repeated errors from the old implementation.

- [ ] **Step 2: Replace `mkcd`**

    mkcd() {
        if (($# != 1)); then printf 'Usage: mkcd <directory>\n' >&2; return 2; fi
        local dir=$1
        if [[ -e $dir && ! -d $dir ]]; then
            _dotfiles_error mkcd "'$dir' exists and is not a directory"; return 1
        fi
        command mkdir -p -- "$dir" ||
            { _dotfiles_error mkcd "mkdir failed for '$dir'"; return 1; }
        builtin cd -P -- "$dir" ||
            { _dotfiles_error mkcd "cannot cd into '$dir'"; return 1; }
    }

- [ ] **Step 3: Verify and commit**

Run: `bats tests/functions.bats --filter mkcd`

Expected: 3 tests, 0 failures.

    git add tests/functions.bats .bashrc.d/general_functions.sh
    git commit -m "fix(shell): stop mkcd on first error"

### Task 3: Simplify `cl`

**Files:** Modify `tests/functions.bats` and `.bashrc.d/general_functions.sh`.

**Interfaces:** Produces `cl [DIR]` with eza → exa → GNU ls and direct counts.

- [ ] **Step 1: Add failing tests**

    @test "cl changes directory and counts direct entries" {
        mkdir -p "$TEST_ROOT/place/subdir"
        touch "$TEST_ROOT/place/file one" "$TEST_ROOT/place/.hidden"
        run env FUNCTIONS_FILE="$FUNCTIONS_FILE" TEST_ROOT="$TEST_ROOT" \
            bash -c 'source "$FUNCTIONS_FILE"; cl "$TEST_ROOT/place"; printf "pwd=%s\n" "$PWD"'
        [ "$status" -eq 0 ]
        [[ "$output" == *"(1 dir(s), 2 file(s))"* ]]
        [[ "$output" == *"pwd=$TEST_ROOT/place"* ]]
    }

    @test "cl rejects a missing directory" {
        run env FUNCTIONS_FILE="$FUNCTIONS_FILE" TEST_ROOT="$TEST_ROOT" \
            bash -c 'source "$FUNCTIONS_FILE"; cl "$TEST_ROOT/missing"'
        [ "$status" -eq 1 ]
        [[ "$output" == *"does not exist"* ]]
    }

Run: `bats tests/functions.bats --filter cl`

Expected: FAIL before replacement.

- [ ] **Step 2: Implement the documented GNU-only count**

Replace `cl` with argument validation, explicit `cd` returns, the eza/exa/ls fallback, and:

    local num_dirs num_files
    num_dirs=$(command find . -mindepth 1 -maxdepth 1 -type d -printf '\0' |
        command wc -c)
    num_files=$(command find . -mindepth 1 -maxdepth 1 ! -type d -printf '\0' |
        command wc -c)
    printf '(%d dir(s), %d file(s))\n' "$num_dirs" "$num_files"

The complete function returns 2 for more than one argument, 1 for `cd` failure, warns on listing failure, and still prints counts.

- [ ] **Step 3: Verify and commit**

Run: `bats tests/functions.bats --filter cl`

Expected: 2 tests, 0 failures.

    git add tests/functions.bats .bashrc.d/general_functions.sh
    git commit -m "refactor(shell): simplify cl for GNU userspace"

### Task 4: Repair `ch` and prove state safety

**Files:** Modify `tests/functions.bats` and `.bashrc.d/general_functions.sh`.

**Interfaces:** Produces `ch PATTERN` and proves source safety.

- [ ] **Step 1: Add interactive and state tests**

    @test "ch distinguishes match and no match" {
        run bash --noprofile --norc -ic \
            'source "$1"; history -s unique_history_value; ch unique_history_value' \
            _ "$FUNCTIONS_FILE"
        [ "$status" -eq 0 ]
        run bash --noprofile --norc -ic \
            'source "$1"; history -s unique_history_value; ch absent_value' \
            _ "$FUNCTIONS_FILE"
        [ "$status" -eq 1 ]
        [[ "$output" == *"no matches"* && "$output" != *"history search failed"* ]]
    }

    @test "sourcing helpers preserves options IFS and umask" {
        run bash -c '
            set +e +u; set +o pipefail; IFS=" "; umask 0022
            source "$1"
            set -o | grep -E "^(errexit|nounset|pipefail)"
            printf "ifs=%q umask=%s\n" "$IFS" "$(umask)"
        ' _ "$FUNCTIONS_FILE"
        [ "$status" -eq 0 ]
        [[ "$output" == *"ifs=\\  umask=0022"* ]]
        [[ "$output" != *$'\ton'* ]]
    }

Run: `bats tests/functions.bats --filter 'ch|sourcing'`

Expected: FAIL on the old negated-pipeline status and strict-mode block.

- [ ] **Step 2: Replace `ch`**

    ch() {
        if (($# != 1)); then printf 'Usage: ch <pattern>\n' >&2; return 2; fi
        local pattern=$1
        builtin fc -l 1 | command grep -F -- "$pattern"
        local -a statuses=("${PIPESTATUS[@]}")
        if ((statuses[0] != 0)); then
            _dotfiles_error ch "history search failed"; return "${statuses[0]}"
        fi
        case ${statuses[1]} in
            0) return 0 ;;
            1) _dotfiles_warn ch "no matches for '$pattern'"; return 1 ;;
            *) _dotfiles_error ch "grep failed"; return "${statuses[1]}" ;;
        esac
    }

- [ ] **Step 3: Verify and commit**

Run: `bats tests/functions.bats`

Expected: all helper tests pass.

    git add tests/functions.bats .bashrc.d/general_functions.sh
    git commit -m "fix(shell): preserve history status and caller state"

### Task 5: Introduce deterministic Bash modules

**Files:**
- Create: `tests/loading.bats`, `10-environment.sh`, `40-aliases-system.sh`, `70-tools.sh`, `90-local.sh.example`
- Rename: the four existing Bash modules to `20`, `30`, `50`, and `60` names
- Modify: `.bashrc` and `tests/functions.bats`

**Interfaces:** Produces lexical `*.sh` loading and final module paths.

- [ ] **Step 1: Write loader tests**

Create a temporary `HOME/.bashrc.d` with `10-first.sh`, `20-second.sh`, `15-ignore.bak`, and `90-local.sh.example`. Each writes its label to `ORDER_FILE`. Run:

    HOME="$TEST_HOME" ORDER_FILE="$TEST_HOME/order" \
        bash --noprofile --norc -ic 'source "$1"' _ "$REPO_ROOT/.bashrc"

Assert order is exactly `10` then `20`. Add a second test asserting `declare -p _dotfiles_rc_file` fails after loading.

Run: `bats tests/loading.bats`

Expected: FAIL because the current loader sources arbitrary regular files.

- [ ] **Step 2: Rename modules**

    git mv .bashrc.d/general_functions.sh .bashrc.d/20-functions.sh
    git mv .bashrc.d/general_aliases.sh .bashrc.d/30-aliases-core.sh
    git mv .bashrc.d/distro_aliases.sh .bashrc.d/50-distro-aliases.sh
    git mv .bashrc.d/flatpak_aliases.sh .bashrc.d/60-flatpak-aliases.sh

Update `FUNCTIONS_FILE` in `tests/functions.bats` to `20-functions.sh`.

- [ ] **Step 3: Create the new modules**

`10-environment.sh`:

    export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
    [[ -s $NVM_DIR/nvm.sh ]] && source "$NVM_DIR/nvm.sh"
    [[ -s $NVM_DIR/bash_completion ]] && source "$NVM_DIR/bash_completion"

Create `40-aliases-system.sh` and `70-tools.sh` with responsibility comments. Create `90-local.sh.example`:

    # Machine-specific overrides go in 90-local.sh.
    # The real file is ignored by Git and loaded last.

- [ ] **Step 4: Replace the loader**

Keep the interactive guard and prompt. Remove top-level NVM/Fastfetch and use:

    if [[ -r $HOME/.alias ]]; then source "$HOME/.alias"; fi
    if [[ -d $HOME/.bashrc.d ]]; then
        for _dotfiles_rc_file in "$HOME"/.bashrc.d/*.sh; do
            [[ -r $_dotfiles_rc_file ]] || continue
            source "$_dotfiles_rc_file"
        done
        unset _dotfiles_rc_file
    fi

- [ ] **Step 5: Verify and commit**

Run:

    bats tests/loading.bats
    bats tests/functions.bats
    bash -n .bashrc .bashrc.d/*.sh

Expected: all exit 0.

    git add .bashrc .bashrc.d tests/functions.bats tests/loading.bats
    git commit -m "refactor(shell): load numbered bash modules"

### Task 6: Replace core and system aliases

**Files:**
- Create: `tests/aliases.bats`
- Modify: `20-functions.sh`, `30-aliases-core.sh`, `40-aliases-system.sh`

**Interfaces:** Produces approved aliases and system helper functions.

- [ ] **Step 1: Write failing namespace tests**

Source every numbered `*.sh` in a clean interactive Bash. Assert `lns`, `..`, and `...` exist. Assert aliases `.`, `rd`, `md`, `nano`, `vim`, `count`, `myip`, `openports`, `wgup`, and `wgdown` do not. Assert these functions exist:

    count_files public_ip open_ports services_active services_all
    services_running wg_up wg_down system_reboot system_shutdown

Run: `bats tests/aliases.bats`

Expected: FAIL on old names and missing functions.

- [ ] **Step 2: Replace `30-aliases-core.sh`**

    alias ls='ls --color=auto'
    alias la='ls -A'
    alias ll='ls -l'
    alias lla='ls -lA'
    alias lt='ls --human-readable --size -1 -S --classify --group-directories-first'
    alias lns='ln -s --'
    alias cpv='rsync -ah --info=progress2'
    alias ..='cd ..'
    alias ...='cd ../..'
    alias ....='cd ../../..'
    alias tarc='tar -tvf'
    alias h='history'
    alias exe='chmod +x'
    alias grep='grep --color=auto'
    alias wget='wget -c'
    alias now='date +"%Y-%m-%d" && date +"%T"'
    alias x='exit'
    alias bye='exit'
    alias c='clear'

- [ ] **Step 3: Add command guard and system functions**

Append to `20-functions.sh`:

    _dotfiles_require_command() {
        command -v "$1" >/dev/null 2>&1 && return 0
        _dotfiles_error "$2" "required command not found: $1"
        return 127
    }

Replace `40-aliases-system.sh` with:

    count_files() {
        if (($# > 1)); then printf 'Usage: count_files [directory]\n' >&2; return 2; fi
        _dotfiles_require_command find count_files || return
        local dir=${1:-.}
        [[ -d $dir ]] || { _dotfiles_error count_files "'$dir' is not a directory"; return 1; }
        command find "$dir" -type f -printf '\0' | command wc -c
    }
    public_ip() {
        (($# == 0)) || return 2
        _dotfiles_require_command curl public_ip || return
        command curl --fail --silent --show-error https://ipinfo.io/ip
    }
    open_ports() {
        (($# == 0)) || return 2
        _dotfiles_require_command ss open_ports || return
        command ss -tulpen
    }
    services_active() {
        (($# == 0)) || return 2
        _dotfiles_require_command systemctl services_active || return
        command systemctl list-units --type=service --state=active
    }
    services_all() {
        (($# == 0)) || return 2
        _dotfiles_require_command systemctl services_all || return
        command systemctl list-units --type=service --all
    }
    services_running() {
        (($# == 0)) || return 2
        _dotfiles_require_command systemctl services_running || return
        command systemctl list-units --type=service --state=running
    }
    wg_up() {
        (($# <= 1)) || { printf 'Usage: wg_up [interface]\n' >&2; return 2; }
        _dotfiles_require_command sudo wg_up || return
        _dotfiles_require_command wg-quick wg_up || return
        local interface=${1:-wg0}; command sudo wg-quick up "$interface"
    }
    wg_down() {
        (($# <= 1)) || { printf 'Usage: wg_down [interface]\n' >&2; return 2; }
        _dotfiles_require_command sudo wg_down || return
        _dotfiles_require_command wg-quick wg_down || return
        local interface=${1:-wg0}; command sudo wg-quick down "$interface"
    }
    system_reboot() {
        (($# == 0)) || return 2
        _dotfiles_require_command sudo system_reboot || return
        command sudo reboot
    }
    system_shutdown() {
        (($# == 0)) || return 2
        _dotfiles_require_command sudo system_shutdown || return
        command sudo shutdown -h now
    }

- [ ] **Step 4: Verify and commit**

Run:

    bats tests/aliases.bats
    bats tests/functions.bats
    shellcheck .bashrc.d/{20-functions,30-aliases-core,40-aliases-system}.sh

Expected: all exit 0.

    git add tests/aliases.bats .bashrc.d/20-functions.sh \
        .bashrc.d/30-aliases-core.sh .bashrc.d/40-aliases-system.sh
    git commit -m "refactor(aliases): remove collisions and risky shortcuts"

### Task 7: Namespace package aliases

**Files:** Modify `tests/aliases.bats`, `50-distro-aliases.sh`, and `60-flatpak-aliases.sh`.

**Interfaces:** Produces active `apt-*` aliases and commented prefixed alternatives.

- [ ] **Step 1: Add failing assertions**

Assert these exist: `apt-update`, `apt-upgrade`, `apt-install`, `apt-remove`, `apt-autoremove`, `apt-search`, `apt-info`, `apt-list`, `apt-clean`. Assert generic `update upgrade install remove search info list clean` are not aliases.

Run: `bats tests/aliases.bats`

Expected: FAIL on current generic aliases.

- [ ] **Step 2: Replace the active block**

    alias apt-update='sudo apt update'
    alias apt-upgrade='sudo apt upgrade'
    alias apt-install='sudo apt install'
    alias apt-remove='sudo apt remove'
    alias apt-autoremove='sudo apt autoremove'
    alias apt-search='apt-cache search'
    alias apt-clean='sudo apt clean'
    alias apt-info='apt-cache show'
    alias apt-list='apt list --installed'

Prefix every commented alias with `pacman-`, `zypper-`, or `dnf-`. Keep all non-Debian lines commented. Use explicit `yay-` and `reflector-` prefixes. Normalize Flatpak quoting to single quotes without renaming its six `f*` aliases.

- [ ] **Step 3: Verify and commit**

Run:

    bats tests/aliases.bats
    bash -n .bashrc.d/{50-distro-aliases,60-flatpak-aliases}.sh

Expected: pass; `grep -n '^[^#].*dnf\|^[^#].*zypper\|^[^#].*pacman'` returns no definitions.

    git add tests/aliases.bats .bashrc.d/50-distro-aliases.sh \
        .bashrc.d/60-flatpak-aliases.sh
    git commit -m "refactor(aliases): namespace package commands"

### Task 8: Add guarded tool installers

**Files:** Create `tests/tools.bats`; modify `70-tools.sh`.

**Interfaces:** Produces `install_codex`, `install_opencode`, `install_pi`.

- [ ] **Step 1: Reverify primary documentation**

Expected commands on 2026-07-10:

    npm install -g @openai/codex
    npm install -g opencode-ai
    npm install -g --ignore-scripts @earendil-works/pi-coding-agent

If a primary source differs, stop and update the design and plan in a documentation commit before code.

- [ ] **Step 2: Write fake-npm tests**

Create `$TEST_ROOT/bin/npm` that prints `"$@"` to `$NPM_LOG`. Prepend it to `PATH`. Invoke each function and assert the three exact argument lines above. Add a no-npm test expecting status 127 and `required command not found: npm`.

Run: `bats tests/tools.bats`

Expected: FAIL because functions are undefined.

- [ ] **Step 3: Implement**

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

- [ ] **Step 4: Verify and commit**

Run: `bats tests/tools.bats`

Expected: pass without network.

    git add tests/tools.bats .bashrc.d/70-tools.sh
    git commit -m "feat(shell): add guarded tool installers"

### Task 9: Move Git identity to local config

**Files:** Create `tests/gitconfig.bats`; modify `.gitconfig`.

**Interfaces:** Produces tracked include `~/.gitconfig.local` while preserving effective identity.

- [ ] **Step 1: Write isolated include test**

With temporary HOME, create `.gitconfig.local` containing test name/email. Run:

    HOME="$TEST_HOME" git config --file "$REPO_ROOT/.gitconfig" \
        --includes --get-regexp '^user\.(name|email)$'

Assert local values appear and tracked `.gitconfig` contains no `name =`/`email =`.

Run: `bats tests/gitconfig.bats`

Expected: FAIL because identity is tracked directly.

- [ ] **Step 2: Protect real identity**

Run `test -e "$HOME/.gitconfig.local" && sed -n '1,120p' "$HOME/.gitconfig.local"`. Never overwrite an existing file. If absent, request approval, then:

    git config --file "$HOME/.gitconfig.local" user.name "Fredrik Siesing"
    git config --file "$HOME/.gitconfig.local" user.email \
        "4631265+siesing@users.noreply.github.com"

- [ ] **Step 3: Replace tracked config**

    [include]
        path = ~/.gitconfig.local

- [ ] **Step 4: Verify and commit**

Run:

    bats tests/gitconfig.bats
    git config --show-origin --get-regexp '^user\.(name|email)$'

Expected: pass; real identity comes from `/home/siesing/.gitconfig.local`.

    git add .gitconfig tests/gitconfig.bats
    git commit -m "refactor(git): move identity to local config"

### Task 10: Neutralize Fastfetch and remove terminal configs

**Files:**
- Create: `tests/repository.bats`
- Modify: `.config/fastfetch/config.jsonc`
- Delete: both terminal config files and `.bashrc.d/kitty.sh`

**Interfaces:** Produces network-free Fastfetch defaults and no terminal config.

- [ ] **Step 1: Write failing policy tests**

    @test "fastfetch is distro-neutral and network-free" {
        run grep -F '"source": "Fedora"' "$REPO_ROOT/.config/fastfetch/config.jsonc"
        [ "$status" -eq 1 ]
        run grep -F '"type": "publicip"' "$REPO_ROOT/.config/fastfetch/config.jsonc"
        [ "$status" -eq 1 ]
    }

    @test "terminal configuration is absent" {
        [ ! -e "$REPO_ROOT/.config/alacritty" ]
        [ ! -e "$REPO_ROOT/.config/kitty" ]
        [ ! -e "$REPO_ROOT/.bashrc.d/kitty.sh" ]
    }

Run: `bats tests/repository.bats`

Expected: FAIL on Fedora, public IP, and both terminal directories.

- [ ] **Step 2: Edit and delete**

Remove `logo.source` and the complete `publicip` object from Fastfetch; preserve logo padding and local modules and normalize indentation to two spaces.

    git rm .config/alacritty/alacritty.toml
    git rm .config/kitty/kitty.conf

The baseline already deletes `.bashrc.d/kitty.sh`; stage that explicit path.

- [ ] **Step 3: Verify and commit**

Run:

    bats tests/repository.bats
    fastfetch -c .config/fastfetch/config.jsonc >/dev/null

Expected: both exit 0.

    git add .config/fastfetch/config.jsonc .bashrc.d/kitty.sh tests/repository.bats
    git commit -m "chore(dotfiles): remove terminal configs"

### Task 11: Add Stow boundaries and complete `scripts/check`

**Files:** Create `tests/stow.bats` and `.stow-local-ignore`; modify `.gitignore` and `scripts/check`.

**Interfaces:** Produces safe `stow .` and canonical local verification.

- [ ] **Step 1: Write failing Stow test**

In a temporary target, run `stow --simulate --verbose=2 --target="$TEST_ROOT/target" .`. Assert output contains intended dotfiles but none of:

    docs scripts tests README.md LICENSE .git .gitignore
    .stow-local-ignore 90-local.sh.example

Expected before ignore file: FAIL.

- [ ] **Step 2: Create `.stow-local-ignore`**

    (^|/)\.git($|/)
    (^|/)\.gitignore$
    (^|/)\.stow-local-ignore$
    (^|/)docs($|/)
    (^|/)scripts($|/)
    (^|/)tests($|/)
    (^|/)README\.md$
    (^|/)LICENSE$
    (^|/)\.bashrc\.d/90-local\.sh\.example$

- [ ] **Step 3: Normalize `.gitignore`**

Retain generic OS/editor/temp/cache/backup patterns. Add `.bashrc.d/90-local.sh`. Remove the Kiro/Claude/OpenCode blocks and `AGENTS.md`/`CLAUDE.md` entries.

- [ ] **Step 4: Complete `scripts/check`**

Add `git stow fastfetch` to `required`. After Bats:

    git diff --check
    git config --file .gitconfig --list >/dev/null
    fastfetch -c .config/fastfetch/config.jsonc >/dev/null
    stow_output=$(mktemp)
    stow_target=$(mktemp -d)
    trap 'rm -f -- "$stow_output"; rm -rf -- "$stow_target"' EXIT
    stow --simulate --verbose=2 --target="$stow_target" . \
        >"$stow_output" 2>&1
    if grep -E '(^|/)(docs|scripts|tests)(/|$)|README\.md|LICENSE|90-local\.sh\.example' \
        "$stow_output"; then
        printf 'Project-only path would be stowed\n' >&2
        exit 1
    fi

- [ ] **Step 5: Verify and commit**

Run:

    bats tests/stow.bats
    scripts/check

Expected: both exit 0.

    git add .stow-local-ignore .gitignore scripts/check tests/stow.bats
    git commit -m "test(dotfiles): add verification and stow boundaries"

### Task 12: Rewrite README without losing its voice

**Files:** Modify `README.md` and `tests/repository.bats`.

**Interfaces:** Produces complete public onboarding and migration guidance.

- [ ] **Step 1: Add failing documentation assertions**

Assert README contains `stow --simulate --verbose .`, `~/.gitconfig.local`, `scripts/check`, `apt-install`, `mkcd`, and `stow --delete .`. Assert it does not instruct users to remove existing config files.

Run: `bats tests/repository.bats`

Expected: FAIL against current README.

- [ ] **Step 2: Replace README with this complete draft**

    # .dotfiles

    Behold: a small treasure trove of Bash helpers and Linux configuration,
    ready to make a Debian or Ubuntu terminal feel like home.

    > :heart: **Remember Sharing Is Caring**

    ## What is in the treasure chest?

    The repository contains a modular `.bashrc`, tested helper functions,
    Debian/Ubuntu and Flatpak aliases, Fastfetch configuration, and a public
    Git configuration. Other distro examples remain commented.

    ## Requirements

    Required at runtime: `bash`, `git`, and GNU `stow`.
    Verification uses `bats`, `shellcheck`, `shfmt`, and `fastfetch`.
    Optional helpers use `rsync`, `curl`, `iproute2`, `wireguard-tools`,
    `flatpak`, `nvm`, `npm`, `eza`, or `exa`.

    ## Safe installation

        git clone https://github.com/siesing/.dotfiles.git
        cd .dotfiles
        stow --simulate --verbose .

    Back up and inspect conflicts. If the preview looks right, give the
    dotfiles a high-five:

        stow .

    ## Give Git your own identity

        git config --file ~/.gitconfig.local user.name "Your Name"
        git config --file ~/.gitconfig.local user.email "you@example.com"

    ## Bash loading order

    `.bashrc` loads readable `~/.bashrc.d/*.sh` files in numeric order:
    environment, functions, core aliases, system helpers, package aliases,
    Flatpak aliases, tool installers, and finally a local override.

    ## Alias and function highlights

    Try `mkcd`, `cl`, `bak`, `ch`, `count_files`, `public_ip`,
    `open_ports`, `wg_up`, and `wg_down`. Debian commands use explicit
    names such as `apt-update`, `apt-install`, and `apt-autoremove`.

    ## Migrating from older aliases

    - Use `mkcd` instead of `md` and `lns` instead of `sl`.
    - Use `count_files`, `public_ip`, and `open_ports` instead of their old aliases.
    - Use `wg_up` and `wg_down` instead of `wgup` and `wgdown`.
    - Use `apt-*` names instead of generic package aliases.
    - The dangerous `rd` and root editor aliases are gone.
    - `..` now goes up one directory and `...` goes up two.

    ## Machine-local overrides

    Put local settings in `.bashrc.d/90-local.sh`. The file is ignored by
    Git and loads last; `90-local.sh.example` explains the boundary.

    ## Check everything

        ./scripts/check

    ## Uninstall

        stow --simulate --delete --verbose .
        stow --delete .

    ## Troubleshooting

    Start with `./scripts/check` and read the first failure. Optional tools
    are guarded, so missing NVM or Flatpak must not break startup.

    Ready for a joyride? Buckle up and open a new terminal! :tada:

- [ ] **Step 3: Verify and commit**

Run:

    bats tests/repository.bats
    grep -Ei 'treasure|sharing is caring|high-five|buckle up' README.md

Expected: tests pass and grep prints playful prose.

    git add README.md tests/repository.bats
    git commit -m "docs: expand safe setup and migration guide"

### Task 13: Final integration verification

**Files:** Verify every file in the map; modify only a file that fails a listed check.

**Interfaces:** Produces a clean implementation matching the design.

- [ ] **Step 1: Run canonical verification**

Run: `scripts/check`

Expected: exit 0; syntax, ShellCheck, shfmt, all Bats tests, Git config, Fastfetch, and Stow pass.

- [ ] **Step 2: Test startup without optional tools**

    temp_home=$(mktemp -d)
    cp .bashrc "$temp_home/.bashrc"
    cp -a .bashrc.d "$temp_home/.bashrc.d"
    HOME="$temp_home" bash --noprofile --norc -ic 'printf "startup-ok\n"'

Expected: `startup-ok` and no dotfiles warning.

- [ ] **Step 3: Verify identity, deletions, and network policy**

    git config --show-origin --get-regexp '^user\.(name|email)$'
    test ! -e .config/alacritty
    test ! -e .config/kitty
    test ! -e .bashrc.d/kitty.sh
    ! grep -R 'ipinfo.io\|publicip' .config/fastfetch .bashrc

Expected: Fredrik identity comes from `~/.gitconfig.local`; all commands exit 0.

- [ ] **Step 4: Review final worktree and history**

    git status --short
    git log --oneline --decorate -15
    git diff HEAD~12..HEAD --check

Expected: clean worktree, logical task commits, and no whitespace errors. Do not create an empty final commit.

## Execution Notes

- Design baseline: commit `6f47166`.
- If implementation reveals a design contradiction, stop and update the design and plan in a documentation commit.
- Never mutate `~/.gitconfig.local` without explicit approval and inspection of any existing file.

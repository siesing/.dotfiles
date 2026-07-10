setup() {
  REPO_ROOT=$(builtin cd -- "$BATS_TEST_DIRNAME/.." && pwd -P)
}

@test "fastfetch is distro-neutral and network-free" {
  run grep -zEq '"source"[[:space:]]*:' "$REPO_ROOT/.config/fastfetch/config.jsonc"
  [ "$status" -eq 1 ]
  run grep -zEq '"type"[[:space:]]*:[[:space:]]*"publicip"' \
    "$REPO_ROOT/.config/fastfetch/config.jsonc"
  [ "$status" -eq 1 ]
}

@test "terminal configuration is absent" {
  [ ! -e "$REPO_ROOT/.config/alacritty" ]
  [ ! -e "$REPO_ROOT/.config/kitty" ]
  [ ! -e "$REPO_ROOT/.bashrc.d/kitty.sh" ]
}

setup() {
    TEST_ROOT=$(mktemp -d)
    mkdir -- "$TEST_ROOT/target"
    REPO_ROOT=$(builtin cd -- "$BATS_TEST_DIRNAME/.." && pwd -P)
}

teardown() { rm -rf -- "$TEST_ROOT"; }

@test "stow includes dotfiles and excludes project-only paths" {
    run stow --simulate --verbose=2 --target="$TEST_ROOT/target" \
        --dir="$REPO_ROOT" .

    [ "$status" -eq 0 ]
    [[ "$output" == *".bashrc"* ]]
    [[ "$output" == *".config"* ]]

    run grep -E \
        '^LINK: ((docs|scripts|tests)(/|[[:space:]])|README\.md[[:space:]]|LICENSE[[:space:]]|\.git(/|[[:space:]])|\.gitignore[[:space:]]|\.stow-local-ignore[[:space:]]|.*90-local\.sh\.example)' \
        <<<"$output"
    [ "$status" -eq 1 ]
}

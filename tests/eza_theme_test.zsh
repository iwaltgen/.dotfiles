#!/bin/zsh
set -eu
repo_root=${0:A:h:h}
test_dir=$(mktemp -d)
trap 'rm -rf "$test_dir"' EXIT
mkdir -p "$test_dir/bin" "$test_dir/home"
cat > "$test_dir/bin/eza" <<'EOF'
#!/bin/zsh
print -r -- "${EZA_CONFIG_DIR:t}|${LS_COLORS-unset}|${EZA_COLORS-unset}|$*"
[[ -z ${TEST_STDIN:-} ]] || cat
EOF
cat > "$test_dir/bin/tmux" <<'EOF'
#!/bin/zsh
print -r -- "$TEST_THEME"
EOF
chmod +x "$test_dir/bin/eza" "$test_dir/bin/tmux"
export PATH="$test_dir/bin:/usr/bin:/bin" HOME="$test_dir/home" TMUX=test TMUX_PANE=%1
export LS_COLORS='di=31' EZA_COLORS='di=32'
for theme in light dark; do
  export TEST_THEME="$theme"
  actual=$(zsh "$repo_root/bin/eza-themed.sh" --tree)
  [[ "$actual" == "$theme|unset|unset|--tree" ]] || {
    print -u2 -- "테마 선택 실패: $actual"
    exit 1
  }
done
# 비터미널 stdin에서는 현재 디렉터리를 넘기고, --stdin을 지정하면 입력을 그대로 둡니다.
export TEST_STDIN=1
actual=$(zsh "$repo_root/bin/eza-themed.sh" --git </dev/null)
[[ "$actual" == *$'|--git\n.' ]] || {
  print -u2 -- "비터미널 stdin 처리 실패: $actual"
  exit 1
}
actual=$(print -- README.md | zsh "$repo_root/bin/eza-themed.sh" --stdin)
[[ "$actual" == *$'|--stdin\nREADME.md' ]] || {
  print -u2 -- "--stdin 전달 실패: $actual"
  exit 1
}
print -- 'PASS eza theme'

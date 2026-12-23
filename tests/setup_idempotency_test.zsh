#!/bin/zsh

set -eu

readonly repo_root="${0:A:h:h}"
typeset -g test_sandbox=""

cleanup() {
  [[ -z "$test_sandbox" ]] || rm -rf "$test_sandbox"
}
trap cleanup EXIT

fail() {
  print -u2 -- "FAIL: $1"
  return 1
}

write_executable() {
  local file_path="$1"
  local content="$2"

  mkdir -p "${file_path:h}"
  print -r -- "$content" > "$file_path"
  chmod +x "$file_path"
}

assert_symlink() {
  local link_path="$1"
  local expected="$2"

  [[ -L "$link_path" ]] || fail "$link_path is not a symbolic link"
  [[ "$(readlink "$link_path")" == "$expected" ]] || \
    fail "$link_path does not point to $expected"
}

assert_call_count() {
  local pattern="$1"
  local expected="$2"
  local actual

  actual="$(grep -Ec "$pattern" "$test_sandbox/calls.log" || true)"
  [[ "$actual" == "$expected" ]] || \
    fail "call count for '$pattern': expected $expected, got $actual"
}

prepare_setup_sandbox() {
  test_sandbox="$(mktemp -d)"

  local home="$test_sandbox/home"
  local dotfiles="$home/.dotfiles"
  local fake_bin="$test_sandbox/bin"

  mkdir -p \
    "$dotfiles/bin" \
    "$dotfiles/zsh" \
    "$dotfiles/nvim" \
    "$dotfiles/atuin" \
    "$dotfiles/herdr" \
    "$dotfiles/rex" \
    "$dotfiles/zed" \
    "$dotfiles/mise" \
    "$dotfiles/codex" \
    "$dotfiles/claude" \
    "$dotfiles/.gnupg" \
    "$home/.local/bin" \
    "$fake_bin"

  cp "$repo_root/bin/setup.sh" "$dotfiles/bin/setup.sh"
  cp "$repo_root/mise/config.toml" "$dotfiles/mise/config.toml"
  cp -R "$repo_root/themes" "$dotfiles/themes"

  touch \
    "$dotfiles/.zshrc" \
    "$dotfiles/zsh/cli.zsh" \
    "$dotfiles/zsh/darwin.zsh" \
    "$dotfiles/zsh/linux.zsh" \
    "$dotfiles/.starship.toml" \
    "$dotfiles/.tmux.conf" \
    "$dotfiles/.tmux.theme.conf" \
    "$dotfiles/.tmux.user.conf" \
    "$dotfiles/.gitconfig" \
    "$dotfiles/GLOBAL_AGENTS.md" \
    "$dotfiles/ghostty.conf" \
    "$dotfiles/codex/shared.config.toml" \
    "$dotfiles/claude/shared.settings.json" \
    "$dotfiles/atuin/config.toml" \
    "$dotfiles/herdr/config.toml" \
    "$dotfiles/rex/init.lua" \
    "$dotfiles/zed/settings.json" \
    "$dotfiles/zed/keymap.json" \
    "$dotfiles/.gnupg/gpg.conf" \
    "$dotfiles/.gnupg/gpg-agent.conf"

  ln -s "$dotfiles/.zshrc.cli" "$home/.zshrc.cli"
  ln -s "$dotfiles/.zshrc.darwin" "$home/.zshrc.os"
  mkdir -p "$home/.local/bin" "$dotfiles/docs"
  ln -s "$dotfiles/.ideavimrc" "$home/.ideavimrc"
  ln -s "$dotfiles/bin/idea.darwin.sh" "$home/.local/bin/idea"
  ln -s "$dotfiles/bin/ensure-superpowers-docs-link.darwin.sh" "$home/.local/bin/link-superpowers-docs"
  ln -s "$home/syncthing/agents/superpowers/dotfiles" "$dotfiles/docs/superpowers"

  write_executable "$dotfiles/bin/prelude.darwin.sh" '#!/bin/zsh
exit 0'
  write_executable "$dotfiles/bin/prelude.linux.sh" '#!/bin/zsh
exit 0'

  write_executable "$home/.local/bin/mise" '#!/bin/zsh
print -r -- "mise $*" >> "$CALLS_LOG"

if [[ "$1" == "-C" ]]; then
  print -r -- "mise install-context cd=$2 ceiling=${MISE_CEILING_PATHS:-}" >> "$CALLS_LOG"
  shift 2
fi

if [[ "$1 $2" == "latest elixir@1.20" ]]; then
  print -r -- "${MISE_FAKE_ELIXIR_LATEST:-1.20.2-otp-29}"
  exit 0
fi

if [[ "$1 $2" == "install --yes" ]]; then
  [[ "${MISE_FAKE_FAIL_INSTALL:-0}" != 1 ]]
  exit
fi

if [[ "$1" == exec ]]; then
  [[ "${MISE_FAKE_FAIL_EXEC:-0}" != 1 ]]
  exit
fi'

  write_executable "$fake_bin/date" '#!/bin/zsh
print 20260716'

  write_executable "$fake_bin/git" '#!/bin/zsh
print -r -- "git $*" >> "$CALLS_LOG"
if [[ "$1" == clone ]]; then
  target="${argv[-1]}"
  [[ ! -e "$target" ]] || exit 17
  mkdir -p "$target/.git"
fi'
}

run_setup() {
  local home="$test_sandbox/home"

  HOME="$home" \
    XDG_CONFIG_HOME="$home/.config" \
    CALLS_LOG="$test_sandbox/calls.log" \
    MISE_FAKE_ELIXIR_LATEST="${MISE_FAKE_ELIXIR_LATEST:-1.20.2-otp-29}" \
    MISE_FAKE_FAIL_INSTALL="${MISE_FAKE_FAIL_INSTALL:-0}" \
    MISE_FAKE_FAIL_EXEC="${MISE_FAKE_FAIL_EXEC:-0}" \
    PATH="$test_sandbox/bin:/usr/bin:/bin" \
    /bin/zsh "$home/.dotfiles/bin/setup.sh"
}

test_setup_runs_twice() {
  prepare_setup_sandbox

  local home="$test_sandbox/home"
  local clone_count
  local elixir_check_line
  local install_line

  mkdir -p "$home/.codex" "$home/.claude" \
    "$home/.aifiles/.agents/skills/wiki-recall" "$home/.aifiles/.claude/skills/wiki-recall"
  print -r -- '로컬 Codex 설정' > "$home/.codex/config.toml"
  print -r -- '로컬 Claude 설정' > "$home/.claude/settings.json"

  run_setup
  run_setup

  clone_count="$(grep -c '^git clone .*tmux-plugins/tpm' "$test_sandbox/calls.log")"
  elixir_check_line="$(grep -n -m1 '^mise latest elixir@1.20$' "$test_sandbox/calls.log" | cut -d: -f1 || true)"
  install_line="$(grep -n -m1 '^mise -C .*/home install --yes$' "$test_sandbox/calls.log" | cut -d: -f1 || true)"

  [[ "$clone_count" == 1 ]] || fail "TPM clone ran $clone_count times"
  [[ -n "$elixir_check_line" && -n "$install_line" ]] || \
    fail 'one or more required mise setup stages were not called'
  (( elixir_check_line < install_line )) || fail 'mise install ran before the Elixir compatibility check'
  assert_call_count '^mise latest elixir@1\.20$' 2
  assert_call_count '^mise -C .*/home install --yes$' 2
  assert_call_count '^mise -C .*/home exec -- codex features disable daemon_auto_start$' 2
  assert_call_count '^mise use ' 0
  assert_call_count '^mise settings set ' 0
  grep -Fxq "mise install-context cd=$home ceiling=$home" "$test_sandbox/calls.log" || \
    fail 'mise install does not isolate global config discovery from the caller directory'
  assert_symlink "$home/.config/mise/config.toml" "$home/.dotfiles/mise/config.toml"
  [[ ! -e "$home/.zshrc.cli" && ! -L "$home/.zshrc.cli" ]] || \
    fail "$home/.zshrc.cli legacy link was not removed"
  [[ ! -e "$home/.zshrc.os" && ! -L "$home/.zshrc.os" ]] || \
    fail "$home/.zshrc.os legacy link was not removed"
  local legacy_link
  for legacy_link in "$home/.ideavimrc" "$home/.local/bin/idea" \
    "$home/.local/bin/link-superpowers-docs" "$home/.dotfiles/docs/superpowers"; do
    [[ ! -L "$legacy_link" ]] || fail "$legacy_link legacy link was not removed"
  done
  [[ -d "$home/.ntfs" ]] || fail "$home/.ntfs was not created"
  assert_symlink "$home/.config/nvim" "$home/.dotfiles/nvim"
  assert_symlink "$home/.config/herdr/config.toml" "$home/.dotfiles/herdr/config.toml"
  assert_symlink "$home/.config/rex/init.lua" "$home/.dotfiles/rex/init.lua"
  assert_symlink "$home/.config/atuin/themes/catppuccin-terminal.toml" "$home/.dotfiles/themes/atuin.toml"
  assert_symlink "$home/.gdu.yaml" "$home/.dotfiles/themes/gdu.yaml"
  assert_symlink "$home/.claude/themes/catppuccin-mocha.json" "$home/.dotfiles/themes/claude/catppuccin-mocha.json"
  assert_symlink "$home/.claude/themes/catppuccin-latte.json" "$home/.dotfiles/themes/claude/catppuccin-latte.json"
  local app_config_home="$home/.config"
  [[ $OSTYPE == darwin* ]] && app_config_home="$home/Library/Application Support"
  assert_symlink "$app_config_home/lazygit/config.yml" "$home/.dotfiles/themes/lazygit.yml"
  assert_symlink "$app_config_home/lazydocker/config.yml" "$home/.dotfiles/themes/lazydocker.yml"
  assert_symlink "$home/.config/zed/settings.json" "$home/.dotfiles/zed/settings.json"
  assert_symlink "$home/.config/zed/keymap.json" "$home/.dotfiles/zed/keymap.json"
  assert_symlink "$home/.config/agents/AGENTS.md" "$home/.dotfiles/GLOBAL_AGENTS.md"
  assert_symlink "$home/.config/zed/AGENTS.md" "$home/.dotfiles/GLOBAL_AGENTS.md"
  assert_symlink "$home/.claude/CLAUDE.md" "$home/.dotfiles/GLOBAL_AGENTS.md"
  assert_symlink "$home/.codex/AGENTS.md" "$home/.dotfiles/GLOBAL_AGENTS.md"
  assert_symlink "$home/.codex/shared.config.toml" "$home/.dotfiles/codex/shared.config.toml"
  assert_symlink "$home/.claude/shared.settings.json" "$home/.dotfiles/claude/shared.settings.json"
  assert_symlink "$home/.agents/skills/wiki-recall" "$home/.aifiles/.agents/skills/wiki-recall"
  assert_symlink "$home/.claude/skills/wiki-recall" "$home/.aifiles/.claude/skills/wiki-recall"
  [[ "$(<"$home/.codex/config.toml")" == '로컬 Codex 설정' ]] || fail '로컬 Codex 설정이 변경되었습니다'
  [[ "$(<"$home/.claude/settings.json")" == '로컬 Claude 설정' ]] || fail '로컬 Claude 설정이 변경되었습니다'
  [[ ! -e "$home/.dotfiles/nvim/nvim" ]] || fail "nested nvim link was created"
}

test_setup_does_not_source_shell_config() {
  prepare_setup_sandbox

  local home="$test_sandbox/home"
  local output
  print 'return 42' > "$home/.dotfiles/.zshrc"

  if ! output="$(run_setup)"; then
    fail 'setup sourced the interactive shell config'
  fi
  [[ "$output" == *'설치를 마쳤습니다. 새 터미널을 열어 셸 설정을 다시 읽으세요.'* ]] || \
    fail 'setup does not tell the user to open a new terminal'
}

test_setup_skips_wiki_skill_without_aifiles() {
  prepare_setup_sandbox

  local home="$test_sandbox/home"

  run_setup

  [[ ! -e "$home/.agents/skills/wiki-recall" && ! -L "$home/.agents/skills/wiki-recall" ]] || \
    fail 'wiki-recall skill was linked without ~/.aifiles'
  [[ ! -e "$home/.claude/skills/wiki-recall" && ! -L "$home/.claude/skills/wiki-recall" ]] || \
    fail 'Claude wiki-recall skill was linked without ~/.aifiles'
}

test_setup_rejects_missing_link_source() {
  prepare_setup_sandbox

  local home="$test_sandbox/home"
  rm "$home/.dotfiles/mise/config.toml"

  if run_setup 2>/dev/null; then
    fail 'setup succeeded with a missing mise config source'
  fi
  [[ ! -L "$home/.config/mise/config.toml" ]] || \
    fail 'setup created a dangling mise config link'
  assert_call_count '^mise latest elixir@1\.20$' 0
  assert_call_count '^mise -C .*/home install --yes$' 0
}

test_setup_stops_after_mise_install_failure() {
  prepare_setup_sandbox

  if MISE_FAKE_FAIL_INSTALL=1 run_setup; then
    fail 'setup succeeded after mise install failed'
  fi
  assert_call_count '^mise latest elixir@1\.20$' 1
  assert_call_count '^mise -C .*/home install --yes$' 1
}

test_setup_continues_when_codex_daemon_flag_fails() {
  prepare_setup_sandbox

  local output
  output="$(MISE_FAKE_FAIL_EXEC=1 run_setup 2>&1)" || \
    fail 'Codex 데몬 설정 실패로 setup이 중단되었습니다'
  [[ "$output" == *'Codex 데몬 자동 시작을 끄지 못했습니다'* ]] || \
    fail 'Codex 데몬 설정 실패를 알리지 않았습니다'
}

test_setup_rejects_incompatible_elixir_build() {
  prepare_setup_sandbox

  if MISE_FAKE_ELIXIR_LATEST=1.20.2-otp-28 run_setup 2>/dev/null; then
    fail 'setup accepted an Elixir build that was not compiled for OTP 29'
  fi

  assert_call_count '^mise latest elixir@1\.20$' 1
  assert_call_count '^mise -C .*/home install --yes$' 0
}

test_setup_backs_up_existing_mise_config() {
  prepare_setup_sandbox

  local home="$test_sandbox/home"
  mkdir -p "$home/.config/mise"
  print 'personal mise config' > "$home/.config/mise/config.toml"

  run_setup
  run_setup

  [[ "$(< "$home/.config/mise/config.toml.bak-20260716")" == 'personal mise config' ]] || \
    fail 'existing mise config content was not backed up'
  assert_symlink "$home/.config/mise/config.toml" "$home/.dotfiles/mise/config.toml"
  [[ ! -e "$home/.config/mise/config.toml.bak-20260716-1" ]] || \
    fail 're-running setup created an extra mise config backup'
}

test_mise_config_preserves_default_settings() {
  local config="$repo_root/mise/config.toml"
  [[ -f "$config" ]] || fail 'mise 설정 파일이 없습니다'

  ! grep -Eq '^\[settings' "$config" || \
    fail 'mise 설정은 기본 보호 설정을 유지하도록 [settings] 블록을 두지 않아야 합니다'
}

test_brewfile_contains_only_approved_formulae() {
  local brewfile="$repo_root/brew/Brewfile"
  local actual_formulae
  local expected_formulae
  actual_formulae="$(sed -n 's/^brew "\([^"]*\)".*/\1/p' "$brewfile" | LC_ALL=C sort)"
  expected_formulae="$(print -l \
    cocoapods coreutils docker-credential-helper git gnupg ideviceinstaller ios-deploy mas mingw-w64 mole \
    pinentry-mac ssh-copy-id syncthing wget | LC_ALL=C sort)"

  [[ "$actual_formulae" == "$expected_formulae" ]] || \
    fail "Brewfile formulae differ from the approved set:\n$actual_formulae"
  grep -Fxq 'brew "syncthing", restart_service: :changed' "$brewfile" || \
    fail 'Syncthing service restart policy changed'
}

test_setup_backs_up_existing_file() {
  prepare_setup_sandbox

  local home="$test_sandbox/home"
  print 'personal config' > "$home/.gitconfig"

  run_setup
  run_setup

  [[ "$(< "$home/.gitconfig.bak-20260716")" == 'personal config' ]] || \
    fail 'existing file content was not backed up'
  assert_symlink "$home/.gitconfig" "$home/.dotfiles/.gitconfig"
  [[ ! -e "$home/.gitconfig.bak-20260716-1" ]] || \
    fail 're-running setup created an extra backup'
}

test_setup_numbers_conflicting_backup() {
  prepare_setup_sandbox

  local home="$test_sandbox/home"
  print 'personal config' > "$home/.gitconfig"
  print 'older backup' > "$home/.gitconfig.bak-20260716"

  run_setup

  [[ "$(< "$home/.gitconfig.bak-20260716")" == 'older backup' ]] || \
    fail 'existing backup content changed'
  [[ "$(< "$home/.gitconfig.bak-20260716-1")" == 'personal config' ]] || \
    fail 'numbered backup did not preserve existing content'
  assert_symlink "$home/.gitconfig" "$home/.dotfiles/.gitconfig"
}

test_setup_restores_existing_file_when_link_fails() {
  prepare_setup_sandbox

  local home="$test_sandbox/home"
  print 'personal config' > "$home/.gitconfig"
  write_executable "$test_sandbox/bin/ln" '#!/bin/zsh
if [[ "${argv[-1]}" == "$HOME/.gitconfig" ]]; then
  exit 19
fi
/bin/ln "$@"'

  if run_setup; then
    fail 'setup succeeded after link creation failed'
  fi

  [[ -f "$home/.gitconfig" && ! -L "$home/.gitconfig" ]] || \
    fail 'existing file was not restored'
  [[ "$(< "$home/.gitconfig")" == 'personal config' ]] || \
    fail 'restored file content changed'
  [[ ! -e "$home/.gitconfig.bak-20260716" ]] || \
    fail 'backup remained after successful restore'
}

prepare_prelude_sandbox() {
  test_sandbox="$(mktemp -d)"

  local home="$test_sandbox/home"
  local dotfiles="$home/.dotfiles"
  local fake_bin="$test_sandbox/bin"
  local zdotdir="$test_sandbox/zdot"

  mkdir -p "$dotfiles/bin" "$dotfiles/brew" "$fake_bin" "$zdotdir"
  cp "$repo_root/bin/prelude.darwin.sh" "$dotfiles/bin/prelude.darwin.sh"
  cp "$repo_root/bin/prelude.linux.sh" "$dotfiles/bin/prelude.linux.sh"
  touch "$test_sandbox/calls.log" "$test_sandbox/fonts.list"

  write_executable "$fake_bin/brew" '#!/bin/zsh
print -r -- "brew-bin $*" >> "$CALLS_LOG"'
  write_executable "$fake_bin/zsh" '#!/bin/zsh
exit 0'

  print -r -- 'brew() {
  print -r -- "brew $*" >> "$CALLS_LOG"
}

curl() {
  print ':'
}

git() {
  print -r -- "git $*" >> "$CALLS_LOG"
  if [[ "$1" == clone ]]; then
    local target="${argv[-1]}"
    [[ ! -e "$target" ]] || return 17
    mkdir -p "$target/.git"
  fi
}

zsh() {
  print -r -- "zinit install" >> "$CALLS_LOG"
  mkdir -p "$HOME/.local/share/zinit/zinit.git"
  touch "$HOME/.local/share/zinit/zinit.git/zinit.zsh"
}

chsh() {
  print -r -- "chsh $*" >> "$CALLS_LOG"
}

dscl() {
  print -r -- "UserShell: /bin/zsh"
}

getent() {
  print -r -- "$USER:x:501:20::${HOME}:${commands[zsh]}"
}

defaults() {
  print -r -- "defaults $*" >> "$CALLS_LOG"
}

sudo() {
  print -r -- "sudo $*" >> "$CALLS_LOG"
}

wget() {
  print -r -- "wget $*" >> "$CALLS_LOG"
  if [[ "$*" == *Hack.zip* ]]; then
    touch Hack.zip
  elif [[ "$*" == *D2Coding.zip* ]]; then
    touch D2Coding.zip
  elif [[ "$*" == *JetBrainsMono.zip* ]]; then
    touch JetBrainsMono.zip
  elif [[ "$*" == *Jetendard.zip* ]]; then
    touch Jetendard.zip
  elif [[ "$*" == *YeomilMono.zip* ]]; then
    touch YeomilMono.zip
  fi
}

unzip() {
  print -r -- "unzip $*" >> "$CALLS_LOG"
  if [[ "$*" == *Hack.zip* ]]; then
    print "Hack Nerd Font" >> "$FONTS_LIST"
  elif [[ "$*" == *D2Coding.zip* ]]; then
    print "D2CodingLigature Nerd Font" >> "$FONTS_LIST"
  elif [[ "$*" == *JetBrainsMono.zip* ]]; then
    print "JetBrainsMono Nerd Font" >> "$FONTS_LIST"
  elif [[ "$*" == *Jetendard.zip* ]]; then
    print "Jetendard" >> "$FONTS_LIST"
    touch Jetendard-Regular.ttf
  elif [[ "$*" == *YeomilMono.zip* ]]; then
    print "YeomilMono Nerd Font" >> "$FONTS_LIST"
    touch YeomilMonoNerdFont-Regular.ttf
  fi
}

fc-list() {
  command cat "$FONTS_LIST"
}

lsb_release() {
  print -r -- "$LSB_ID"
}

shasum() {
  print -r -- "shasum $*" >> "$CALLS_LOG"
  return "$CHECKSUM_STATUS"
}

sha256sum() {
  print -r -- "sha256sum $*" >> "$CALLS_LOG"
  return "$CHECKSUM_STATUS"
}

fc-cache() {
  print -r -- "fc-cache $*" >> "$CALLS_LOG"
}' > "$zdotdir/.zshenv"
}

run_prelude() {
  local platform="$1"
  local home="$test_sandbox/home"

  HOME="$home" \
    USER=tester \
    CALLS_LOG="$test_sandbox/calls.log" \
    FONTS_LIST="$test_sandbox/fonts.list" \
    LSB_ID="${LSB_ID:-Ubuntu}" \
    CHECKSUM_STATUS="${CHECKSUM_STATUS:-0}" \
    ZDOTDIR="$test_sandbox/zdot" \
    PATH="$test_sandbox/bin:/usr/bin:/bin" \
    /bin/zsh "$home/.dotfiles/bin/prelude.$platform.sh"
}

test_darwin_prelude_runs_twice() {
  prepare_prelude_sandbox

  run_prelude darwin
  run_prelude darwin

  assert_call_count '^git clone .*ohmyzsh' 1
  assert_call_count '^zinit install$' 1
  assert_call_count '^chsh ' 0
  assert_call_count '^brew install git$' 2
  assert_call_count '^brew install --cask font-' 0
  assert_call_count '^brew install zsh ' 0
  assert_call_count '^wget .*Jetendard.zip' 1
  assert_call_count '^wget .*YeomilMono.zip' 1
  assert_call_count '^shasum -a 256 --check --status$' 2
  assert_call_count '^defaults write ' 8
}

test_darwin_prelude_rejects_font_checksum_mismatch() {
  prepare_prelude_sandbox

  if CHECKSUM_STATUS=1 run_prelude darwin 2>/dev/null; then
    fail 'prelude succeeded with a font checksum mismatch'
  fi

  assert_call_count '^unzip .*Jetendard.zip' 0
  [[ ! -e "$test_sandbox/home/Library/Fonts/Jetendard.zip" ]] || fail 'mismatched font archive was left behind'
}

test_linux_prelude_runs_twice() {
  prepare_prelude_sandbox

  run_prelude linux
  run_prelude linux

  assert_call_count '^git clone .*ohmyzsh' 1
  assert_call_count '^zinit install$' 1
  assert_call_count '^chsh ' 0
  assert_call_count '^wget .*Hack.zip' 1
  assert_call_count '^wget .*D2Coding.zip' 1
  assert_call_count '^wget .*JetBrainsMono.zip' 1
  assert_call_count '^wget .*Jetendard.zip' 1
  assert_call_count '^wget .*YeomilMono.zip' 1
  assert_call_count '^sudo add-apt-repository --yes ppa:git-core/ppa$' 2
  local apt_install_call
  apt_install_call="$(grep -m1 '^sudo apt-get install --yes ' "$test_sandbox/calls.log" || true)"
  [[ " $apt_install_call " == *' libnss3-tools '* ]] || fail 'Ubuntu does not install libnss3-tools'
  [[ " $apt_install_call " != *' tree '* ]] || fail 'Ubuntu still installs tree'
  assert_call_count '^sudo apt-get update$' 2
  assert_call_count '^sudo apt-get install --yes libfuse2$' 2
  assert_call_count '^sha256sum --check --status$' 5
  assert_call_count '^sudo add-apt-repository --yes universe$' 2
  assert_call_count '^sudo apt ' 0
}

test_debian_prelude_skips_ubuntu_repositories() {
  prepare_prelude_sandbox

  LSB_ID=Debian run_prelude linux

  assert_call_count '^sudo add-apt-repository ' 0
  assert_call_count '^sudo apt-get update$' 1
  assert_call_count '^sudo apt-get install --yes libfuse2$' 1
}

test_herdr_config_supports_cjk_prefix() {
  local config="$repo_root/herdr/config.toml"

  [[ -f "$config" ]] || fail 'Herdr config does not exist'
  grep -Fxq 'prefix = "ctrl+b"' "$config" || fail 'Herdr prefix is not ctrl+b'
  grep -Fxq 'switch_ascii_input_source_in_prefix = true' "$config" || \
    fail 'Herdr does not switch to an ASCII input source in prefix mode'
}

test_herdr_config_focuses_agents_by_number() {
  local config="$repo_root/herdr/config.toml"

  grep -Fxq 'focus_agent = "cmd+ctrl+1..9"' "$config" || \
    fail 'Herdr does not bind Cmd-Ctrl-1..9 to agent focus'
  ! grep -Fxq 'switch_tab = "cmd+ctrl+1..9"' "$config" || \
    fail 'Herdr still binds Cmd-Ctrl-1..9 to tab switching'
}

test_herdr_config_opens_lazygit_popup() {
  local config="$repo_root/herdr/config.toml"

  grep -Fxq 'key = "cmd+ctrl+g"' "$config" || fail 'Herdr does not bind Cmd-Ctrl-G'
  grep -Fxq 'type = "popup"' "$config" || fail 'Herdr does not open lazygit in a popup'
  grep -Fxq 'command = "lazygit"' "$config" || fail 'Herdr does not run lazygit'
}

test_herdr_config_uses_95_percent_popups() {
  local config="$repo_root/herdr/config.toml"
  local popup_count

  popup_count="$(grep -Fxc 'type = "popup"' "$config")"
  (( popup_count > 0 )) || fail 'Herdr does not configure any popups'
  [[ "$(grep -Fxc 'width = "95%"' "$config")" == "$popup_count" ]] || \
    fail 'Herdr popup widths are not all 95%'
  [[ "$(grep -Fxc 'height = "95%"' "$config")" == "$popup_count" ]] || \
    fail 'Herdr popup heights are not all 95%'
}

test_herdr_config_opens_neovim_file_picker() {
  local config="$repo_root/herdr/config.toml"

  grep -Fxq 'key = "cmd+ctrl+e"' "$config" || fail 'Herdr does not bind Cmd-Ctrl-E'
  grep -Fxq 'command = "exec nvim -c \"lua require('\''snacks'\'').picker.files { hidden = vim.fn.isdirectory('\''.git'\'') == 1 }\""' \
    "$config" || fail 'Herdr does not open the Neovim file picker'
  ! grep -Fq 'Neotree show' "$config" || fail 'Herdr still opens Neo-tree from Cmd-Ctrl-E'
}

test_ghostty_maps_physical_herdr_keys() {
  local config="$repo_root/ghostty.conf"
  local ghostty_bin=/Applications/Ghostty.app/Contents/MacOS/ghostty

  grep -Fxq 'keybind = ctrl+KeyB=text:\x02' "$config" || \
    fail 'Ghostty does not map the physical B key to Ctrl-B'
  grep -Fxq 'keybind = ctrl+KeyS=text:\x13' "$config" || \
    fail 'Ghostty does not map the physical S key to Ctrl-S'
  grep -Fxq 'keybind = cmd+ctrl+KeyG=csi:103;13u' "$config" || \
    fail 'Ghostty does not map the physical G key to Cmd-Ctrl-G'
  grep -Fxq 'keybind = cmd+ctrl+KeyE=csi:101;13u' "$config" || \
    fail 'Ghostty does not map the physical E key to Cmd-Ctrl-E'
  grep -Fxq 'keybind = cmd+ctrl+KeyT=csi:116;13u' "$config" || \
    fail 'Ghostty does not map the physical T key to Cmd-Ctrl-T'
  if [[ -x "$ghostty_bin" ]]; then
    "$ghostty_bin" +validate-config --config-file="$config"
  fi
}

prepare_zshrc_herdr_sandbox() {
  test_sandbox="$(mktemp -d)"

  local home="$test_sandbox/home"
  local fake_bin="$test_sandbox/bin"

  mkdir -p "$home/.local/share/zinit/zinit.git" "$home/.dotfiles/zsh" "$fake_bin"
  ln -s "$repo_root/zsh/cli.zsh" "$home/.dotfiles/zsh/cli.zsh"

  print 'typeset -g ZSHRC_OS_FRAGMENT=darwin' > "$home/.dotfiles/zsh/darwin.zsh"
  print 'typeset -g ZSHRC_OS_FRAGMENT=linux' > "$home/.dotfiles/zsh/linux.zsh"

  write_executable "$home/.local/share/zinit/zinit.git/zinit.zsh" '#!/bin/zsh
zinit() { :; }
zi() { :; }'

}

test_zshrc_loads_fragment_for_current_os() {
  prepare_zshrc_herdr_sandbox

  local expected_os
  if [[ $OSTYPE == darwin* ]]; then
    expected_os=darwin
  elif [[ $OSTYPE == linux* ]]; then
    expected_os=linux
  else
    fail "unsupported test OS: $OSTYPE"
  fi

  local actual
  actual="$(
    HOME="$test_sandbox/home" \
      PATH="$test_sandbox/bin:/usr/bin:/bin" \
      ZSHRC_UNDER_TEST="$repo_root/.zshrc" \
      /bin/zsh -c 'source "$ZSHRC_UNDER_TEST"; print -r -- "$ZSHRC_OS_FRAGMENT"'
  )"

  [[ "$actual" == "$expected_os" ]] || \
    fail "OS fragment: expected '$expected_os', got '$actual'"
}

prepare_zshrc_cli_sandbox() {
  test_sandbox="$(mktemp -d)"

  local fake_bin="$test_sandbox/bin"
  mkdir -p "$fake_bin"
  mkdir -p "$test_sandbox/home"
  ln -s "$repo_root" "$test_sandbox/home/.dotfiles"
  touch "$test_sandbox/calls.log"

  ln -s "${commands[jq]}" "$fake_bin/jq"
  write_executable "$fake_bin/defaults" '#!/bin/zsh
print Dark'
  write_executable "$fake_bin/gsettings" '#!/bin/zsh
print "\"prefer-dark\""'

  write_executable "$fake_bin/bat" '#!/bin/zsh
print -r -- "bat" >> "$CALLS_LOG"
for arg in "$@"; do
  print -r -- "arg=$arg" >> "$CALLS_LOG"
done'

  write_executable "$fake_bin/eza" '#!/bin/zsh
print -r -- "eza $*" >> "$CALLS_LOG"'

  write_executable "$fake_bin/btm" '#!/bin/zsh
print -r -- "btm $*" >> "$CALLS_LOG"'

  write_executable "$fake_bin/duf" '#!/bin/zsh
print -r -- "duf $*" >> "$CALLS_LOG"'

  write_executable "$fake_bin/xh" '#!/bin/zsh
print -r -- "xh compat=${XH_HTTPIE_COMPAT_MODE:-} $*" >> "$CALLS_LOG"'

  write_executable "$fake_bin/claude" '#!/bin/zsh
print -r -- "claude env=${CLAUDE_CODE_NO_FLICKER:-}" >> "$CALLS_LOG"
for arg in "$@"; do
  print -r -- "arg=$arg" >> "$CALLS_LOG"
done'

  write_executable "$fake_bin/codex" '#!/bin/zsh
print -r -- "codex" >> "$CALLS_LOG"
for arg in "$@"; do
  print -r -- "arg=$arg" >> "$CALLS_LOG"
done'

  write_executable "$fake_bin/brew" '#!/bin/zsh
print -r -- "brew $*" >> "$CALLS_LOG"
if [[ "$1 $2" == "upgrade -y" && "${BREW_FAKE_FAIL_UPGRADE:-0}" == 1 ]]; then
  exit 1
fi'

  write_executable "$fake_bin/mise" '#!/bin/zsh
print -r -- "mise $*" >> "$CALLS_LOG"'

  write_executable "$fake_bin/nvim" '#!/bin/zsh
print -r -- "nvim $*" >> "$CALLS_LOG"'

  write_executable "$fake_bin/git" '#!/bin/zsh
[[ "$1" == -C ]] && shift 2
print -r -- "git $*" >> "$CALLS_LOG"
if [[ "$1" == status && "${GIT_FAKE_DIRTY:-0}" == 1 ]]; then
  print -r -- " M nvim/lazy-lock.json"
fi'
}

run_zshrc_cli() {
  local command_text="$1"
  local prelude_text="${2:-}"

  HOME="$test_sandbox/home" \
    CALLS_LOG="$test_sandbox/calls.log" \
    CODEX_HOME="$test_sandbox/home/.codex" \
    CLAUDE_CONFIG_DIR="$test_sandbox/home/.claude" \
    PATH="$test_sandbox/bin:/usr/bin:/bin" \
    ZSHRC_CLI_UNDER_TEST="$repo_root/zsh/cli.zsh" \
    ZSHRC_CLI_COMMAND="$command_text" \
    ZSHRC_CLI_PRELUDE="$prelude_text" \
    BREW_FAKE_FAIL_UPGRADE="${BREW_FAKE_FAIL_UPGRADE:-0}" \
    GIT_FAKE_DIRTY="${GIT_FAKE_DIRTY:-0}" \
    /bin/zsh -c 'eval "$ZSHRC_CLI_PRELUDE"; source "$ZSHRC_CLI_UNDER_TEST"; eval "$ZSHRC_CLI_COMMAND"'
}

test_zshrc_cli_tree_aliases_default_to_depth_two() {
  prepare_zshrc_cli_sandbox

  run_zshrc_cli 'lt; tree --level=4 --icons=never'

  local actual="$(<"$test_sandbox/calls.log")"
  local expected='eza --tree --level=2
eza --tree --level=2 --level=4 --icons=never'
  [[ "$actual" == "$expected" ]] || \
    fail "eza tree aliases: expected '$expected', got '$actual'"
}

test_zshrc_cli_btm_preserves_explicit_theme() {
  prepare_zshrc_cli_sandbox
  run_zshrc_cli 'btm --theme gruvbox'
  [[ "$(<"$test_sandbox/calls.log")" == 'btm --theme gruvbox' ]] || \
    fail 'btm wrapper did not preserve the explicit theme'
}

test_zshrc_cli_duf_uses_terminal_palette() {
  prepare_zshrc_cli_sandbox
  run_zshrc_cli 'duf /; duf -theme light /'
  local expected='duf -theme ansi /
duf -theme ansi -theme light /'
  [[ "$(<"$test_sandbox/calls.log")" == "$expected" ]] || \
    fail 'duf did not use the terminal palette'
}

test_zshrc_cli_http_aliases_enable_httpie_compat_mode() {
  prepare_zshrc_cli_sandbox

  run_zshrc_cli 'http example.com/get; https example.com/get'

  local actual="$(<"$test_sandbox/calls.log")"
  local expected='xh compat=1 example.com/get
xh compat=1 --https example.com/get'
  [[ "$actual" == "$expected" ]] || \
    fail "xh http aliases: expected '$expected', got '$actual'"
}

test_zshrc_cli_myip_alias_uses_plaintext_endpoint() {
  prepare_zshrc_cli_sandbox

  run_zshrc_cli 'myip'

  local actual="$(<"$test_sandbox/calls.log")"
  local expected='xh compat= --ignore-stdin --body https://ifconfig.me/ip'
  [[ "$actual" == "$expected" ]] || \
    fail "myip alias: expected '$expected', got '$actual'"
}

test_zshrc_cli_ipwho_defaults_to_own_address() {
  prepare_zshrc_cli_sandbox

  run_zshrc_cli 'ipwho; ipwho 8.8.8.8'

  local actual="$(<"$test_sandbox/calls.log")"
  local expected='xh compat= --ignore-stdin --body https://ipwho.is/
xh compat= --ignore-stdin --body https://ipwho.is/8.8.8.8'
  [[ "$actual" == "$expected" ]] || \
    fail "ipwho function: expected '$expected', got '$actual'"
}

test_zshrc_cli_bat_themes_are_exported() {
  prepare_zshrc_cli_sandbox

  local actual="$(run_zshrc_cli 'print -r -- "$BAT_THEME_LIGHT|$BAT_THEME_DARK"')"
  [[ "$actual" == 'Catppuccin Latte|Catppuccin Mocha' ]] || \
    fail "bat themes: expected 'Catppuccin Latte|Catppuccin Mocha', got '$actual'"
}

test_zshrc_cli_exports_claude_autoupdater_opt_out() {
  prepare_zshrc_cli_sandbox

  local actual="$(run_zshrc_cli '/usr/bin/printenv DISABLE_AUTOUPDATER' 'unset DISABLE_AUTOUPDATER')"
  [[ "$actual" == 1 ]] || \
    fail "DISABLE_AUTOUPDATER: expected '1', got '$actual'"
}

test_zshrc_cli_less_uses_bat_pager_at_end_of_input() {
  prepare_zshrc_cli_sandbox

  run_zshrc_cli 'less notes.md'

  local actual="$(<"$test_sandbox/calls.log")"
  local expected='bat
arg=--paging=always
arg=--pager=less -R +G
arg=notes.md'
  [[ "$actual" == "$expected" ]] || \
    fail "less wrapper: expected '$expected', got '$actual'"
}

test_zshrc_cli_replaces_existing_less_alias_with_wrapper() {
  prepare_zshrc_cli_sandbox

  run_zshrc_cli 'less notes.md' 'alias less=bat'

  local actual="$(<"$test_sandbox/calls.log")"
  local expected='bat
arg=--paging=always
arg=--pager=less -R +G
arg=notes.md'
  [[ "$actual" == "$expected" ]] || \
    fail "less alias migration: expected '$expected', got '$actual'"
}

test_zshrc_cli_agent_wrappers_apply_default_options_and_support_opt_outs() {
  prepare_zshrc_cli_sandbox

  run_zshrc_cli 'claude "review this" --model opus; claude "review safely" --safe; codex "fix it"; codex "inspect" --safe; codex "use daemon" --on-daemon; codex --on-daemon "use daemon safely" --safe'

  local actual="$(<"$test_sandbox/calls.log")"
  local expected='claude env=1
arg=--dangerously-skip-permissions
arg=review this
arg=--model
arg=opus
claude env=1
arg=review safely
codex
arg=--dangerously-bypass-approvals-and-sandbox
arg=--no-daemon
arg=fix it
codex
arg=--no-daemon
arg=inspect
codex
arg=--dangerously-bypass-approvals-and-sandbox
arg=use daemon
codex
arg=use daemon safely'
  [[ "$actual" == "$expected" ]] || \
    fail "agent wrappers: expected '$expected', got '$actual'"
}

prepare_shared_agent_configs() {
  mkdir -p "$test_sandbox/home/.codex" "$test_sandbox/home/.claude"
  touch "$test_sandbox/home/.codex/shared.config.toml"
  print -r -- '{}' > "$test_sandbox/home/.claude/shared.settings.json"
  ln -s "$repo_root/themes/claude" "$test_sandbox/home/.claude/themes"
}

test_zshrc_cli_agents_load_shared_configs() {
  prepare_zshrc_cli_sandbox
  prepare_shared_agent_configs

  run_zshrc_cli 'claude --safe "검토"; codex --safe "검토"'

  local actual="$(<"$test_sandbox/calls.log")"
  local expected="claude env=1
arg=--settings
arg={\"theme\":\"custom:catppuccin-mocha\"}
arg=검토
codex
arg=--no-daemon
arg=-c
arg=tui.theme=\"catppuccin-mocha\"
arg=--profile
arg=shared
arg=검토"
  [[ "$actual" == "$expected" ]] || fail "공통 에이전트 설정이 로드되지 않았습니다: $actual"
}

test_zshrc_cli_agents_select_latte_for_light_terminals() {
  prepare_zshrc_cli_sandbox
  prepare_shared_agent_configs
  write_executable "$test_sandbox/bin/tmux" '#!/bin/zsh
print light'
  run_zshrc_cli 'claude --safe "검토"; codex --safe "검토"' 'export TMUX=test TMUX_PANE=%1'
  grep -Fxq 'arg={"theme":"custom:catppuccin-latte"}' "$test_sandbox/calls.log" || fail 'Claude Latte 테마 선택 실패'
  grep -Fxq 'arg=tui.theme="catppuccin-latte"' "$test_sandbox/calls.log" || fail 'Codex Latte 테마 선택 실패'
}

test_zshrc_cli_agents_preserve_explicit_configs_and_option_terminator() {
  prepare_zshrc_cli_sandbox
  prepare_shared_agent_configs

  run_zshrc_cli 'claude --safe --settings custom.json; claude --safe --settings="{}"; codex --safe --profile work; codex --safe --profile=work; codex --safe -p work; codex --safe -pwork'

  ! grep -Fq 'shared' "$test_sandbox/calls.log" || fail '명시적인 설정을 공통 설정으로 덮어썼습니다'
  assert_call_count '^arg=--settings$' 1
  assert_call_count '^arg=--settings=\{\}$' 1
  assert_call_count '^arg=--profile$' 1
  assert_call_count '^arg=--profile=work$' 1
  assert_call_count '^arg=-p$' 1
  assert_call_count '^arg=-pwork$' 1

  : > "$test_sandbox/calls.log"
  run_zshrc_cli 'claude --safe -- --settings; codex --safe -- --profile'
  assert_call_count '^arg=--settings$' 2
  assert_call_count '^arg=--profile$' 2
  assert_call_count '^arg=--$' 2
}

test_zshrc_cli_codex_management_commands_skip_shared_profile() {
  prepare_zshrc_cli_sandbox
  prepare_shared_agent_configs

  run_zshrc_cli 'codex --safe features list; codex --safe --on-daemon completion zsh; codex --safe -C /tmp features list; codex --safe --config model="other" doctor'
  ! grep -Fq 'arg=--profile' "$test_sandbox/calls.log" || fail '관리 명령에 지원하지 않는 프로필을 전달했습니다'
  assert_call_count '^arg=features$' 2
  assert_call_count '^arg=completion$' 1
  assert_call_count '^arg=doctor$' 1

  : > "$test_sandbox/calls.log"
  run_zshrc_cli 'codex --safe -C /tmp exec "검토"; codex --safe --model other "검토"; codex --safe -- "features"'
  assert_call_count '^arg=shared$' 3
}

test_zshrc_cli_agents_respect_custom_config_directories() {
  prepare_zshrc_cli_sandbox
  prepare_shared_agent_configs

  run_zshrc_cli 'claude --safe "검토"; codex --safe "검토"' \
    'export CODEX_HOME="$HOME/custom codex" CLAUDE_CONFIG_DIR="$HOME/custom claude"'
  ! grep -Fq 'shared' "$test_sandbox/calls.log" || fail '사용자 지정 설정 경로에서 기본 경로 설정을 읽었습니다'

  mkdir -p "$test_sandbox/home/custom codex" "$test_sandbox/home/custom claude"
  touch "$test_sandbox/home/custom codex/shared.config.toml"
  print -r -- '{}' > "$test_sandbox/home/custom claude/shared.settings.json"
  : > "$test_sandbox/calls.log"
  run_zshrc_cli 'claude --safe "검토"; codex --safe "검토"' \
    'export CODEX_HOME="$HOME/custom codex" CLAUDE_CONFIG_DIR="$HOME/custom claude"'
  grep -Fxq 'arg={"theme":"dark-ansi"}' "$test_sandbox/calls.log" || fail 'Claude 사용자 지정 설정 경로의 ANSI 폴백이 적용되지 않았습니다'
  assert_call_count '^arg=shared$' 1
}

test_zshrc_cli_updates_tools() {
  prepare_zshrc_cli_sandbox

  run_zshrc_cli 'update-cli-tools'

  local actual="$(<"$test_sandbox/calls.log")"
  local expected='brew upgrade -y
brew cleanup --prune=all
mise self-update --yes
mise upgrade --minimum-release-age 0s --interactive
mise prune --yes
nvim --headless +Lazy! sync +qa
nvim --headless +Lazy! sync +qa
nvim --headless +lua require("nvim-treesitter").update():wait(300000) +qa
git status --porcelain -- nvim/lazy-lock.json'
  [[ "$actual" == "$expected" ]] || \
    fail "CLI update order: expected '$expected', got '$actual'"
}

test_zshrc_cli_update_stops_after_brew_failure() {
  prepare_zshrc_cli_sandbox

  if BREW_FAKE_FAIL_UPGRADE=1 run_zshrc_cli 'update-cli-tools'; then
    fail 'CLI update succeeded after brew upgrade failed'
  fi

  local actual="$(<"$test_sandbox/calls.log")"
  [[ "$actual" == 'brew upgrade -y' ]] || \
    fail "CLI update continued after brew failure: $actual"
}

test_zshrc_cli_update_restarts_docker_stopped_by_brew() {
  prepare_zshrc_cli_sandbox
  # brew upgrade 전까지만 응답하는 docker: cask 교체로 엔진이 꺼진 상황
  write_executable "$test_sandbox/bin/docker" '#!/bin/zsh
! grep -q "^brew upgrade" "$CALLS_LOG"'
  write_executable "$test_sandbox/bin/open" '#!/bin/zsh
print -r -- "open $*" >> "$CALLS_LOG"'

  run_zshrc_cli 'update-cli-tools'

  assert_call_count '^open -ga Kiri$' 1
}

test_zshrc_cli_update_keeps_stopped_docker_stopped() {
  prepare_zshrc_cli_sandbox
  write_executable "$test_sandbox/bin/docker" '#!/bin/zsh
exit 1'
  write_executable "$test_sandbox/bin/open" '#!/bin/zsh
print -r -- "open $*" >> "$CALLS_LOG"'

  run_zshrc_cli 'update-cli-tools'

  assert_call_count '^open ' 0
}

test_zshrc_cli_update_supports_hosts_without_homebrew() {
  prepare_zshrc_cli_sandbox
  rm "$test_sandbox/bin/brew"

  run_zshrc_cli 'update-cli-tools'

  local actual="$(<"$test_sandbox/calls.log")"
  local expected='mise self-update --yes
mise upgrade --minimum-release-age 0s --interactive
mise prune --yes
nvim --headless +Lazy! sync +qa
nvim --headless +Lazy! sync +qa
nvim --headless +lua require("nvim-treesitter").update():wait(300000) +qa
git status --porcelain -- nvim/lazy-lock.json'
  [[ "$actual" == "$expected" ]] || \
    fail "CLI update without Homebrew: expected '$expected', got '$actual'"
}

test_zshrc_cli_update_commits_lockfile_when_confirmed() {
  prepare_zshrc_cli_sandbox

  print y | GIT_FAKE_DIRTY=1 run_zshrc_cli 'update-cli-tools'

  grep -Fxq 'git commit -m chore: Neovim 플러그인 lockfile 갱신 -- nvim/lazy-lock.json' "$test_sandbox/calls.log" || \
    fail 'CLI update did not commit the lockfile after confirmation'
}

test_zshrc_cli_update_keeps_lockfile_when_declined() {
  prepare_zshrc_cli_sandbox

  print n | GIT_FAKE_DIRTY=1 run_zshrc_cli 'update-cli-tools'

  grep -q '^git --no-pager diff --stat' "$test_sandbox/calls.log" || \
    fail 'CLI update did not show the lockfile change before asking'
  ! grep -q '^git commit' "$test_sandbox/calls.log" || \
    fail 'CLI update committed the lockfile without confirmation'
}

test_zshrc_cli_update_skips_neovim_when_missing() {
  prepare_zshrc_cli_sandbox
  rm "$test_sandbox/bin/nvim"

  run_zshrc_cli 'update-cli-tools'

  ! grep -q '^nvim ' "$test_sandbox/calls.log" || \
    fail 'CLI update ran Neovim sync without nvim installed'
}

run_test() {
  local name="$1"

  case "$name" in
    setup)
      test_setup_runs_twice
      cleanup
      test_sandbox=""
      test_setup_does_not_source_shell_config
      cleanup
      test_sandbox=""
      test_setup_skips_wiki_skill_without_aifiles
      cleanup
      test_sandbox=""
      test_setup_rejects_missing_link_source
      cleanup
      test_sandbox=""
      test_setup_stops_after_mise_install_failure
      cleanup
      test_sandbox=""
      test_setup_continues_when_codex_daemon_flag_fails
      cleanup
      test_sandbox=""
      test_setup_rejects_incompatible_elixir_build
      cleanup
      test_sandbox=""
      test_setup_backs_up_existing_mise_config
      cleanup
      test_sandbox=""
      test_setup_backs_up_existing_file
      cleanup
      test_sandbox=""
      test_setup_numbers_conflicting_backup
      cleanup
      test_sandbox=""
      test_setup_restores_existing_file_when_link_fails
      test_mise_config_preserves_default_settings
      test_brewfile_contains_only_approved_formulae
      ;;
    darwin)
      test_darwin_prelude_runs_twice
      cleanup
      test_sandbox=""
      test_darwin_prelude_rejects_font_checksum_mismatch
      ;;
    linux)
      test_linux_prelude_runs_twice
      cleanup
      test_sandbox=""
      test_debian_prelude_skips_ubuntu_repositories
      ;;
    herdr)
      test_zshrc_loads_fragment_for_current_os
      test_herdr_config_supports_cjk_prefix
      test_herdr_config_focuses_agents_by_number
      test_herdr_config_opens_lazygit_popup
      test_herdr_config_uses_95_percent_popups
      test_herdr_config_opens_neovim_file_picker
      ;;
    cli)
      test_zshrc_cli_duf_uses_terminal_palette
      cleanup
      test_sandbox=""
      test_zshrc_cli_btm_preserves_explicit_theme
      cleanup
      test_sandbox=""
      test_zshrc_cli_exports_claude_autoupdater_opt_out
      cleanup
      test_sandbox=""
      test_zshrc_cli_bat_themes_are_exported
      cleanup
      test_sandbox=""
      test_zshrc_cli_tree_aliases_default_to_depth_two
      cleanup
      test_sandbox=""
      test_zshrc_cli_http_aliases_enable_httpie_compat_mode
      cleanup
      test_sandbox=""
      test_zshrc_cli_myip_alias_uses_plaintext_endpoint
      cleanup
      test_sandbox=""
      test_zshrc_cli_ipwho_defaults_to_own_address
      cleanup
      test_sandbox=""
      test_zshrc_cli_less_uses_bat_pager_at_end_of_input
      cleanup
      test_sandbox=""
      test_zshrc_cli_replaces_existing_less_alias_with_wrapper
      cleanup
      test_sandbox=""
      test_zshrc_cli_agent_wrappers_apply_default_options_and_support_opt_outs
      cleanup
      test_sandbox=""
      test_zshrc_cli_agents_select_latte_for_light_terminals
      cleanup
      test_sandbox=""
      test_zshrc_cli_agents_load_shared_configs
      cleanup
      test_sandbox=""
      test_zshrc_cli_agents_preserve_explicit_configs_and_option_terminator
      cleanup
      test_sandbox=""
      test_zshrc_cli_codex_management_commands_skip_shared_profile
      cleanup
      test_sandbox=""
      test_zshrc_cli_agents_respect_custom_config_directories
      cleanup
      test_sandbox=""
      test_zshrc_cli_updates_tools
      cleanup
      test_sandbox=""
      test_zshrc_cli_update_stops_after_brew_failure
      cleanup
      test_sandbox=""
      test_zshrc_cli_update_restarts_docker_stopped_by_brew
      cleanup
      test_sandbox=""
      test_zshrc_cli_update_keeps_stopped_docker_stopped
      cleanup
      test_sandbox=""
      test_zshrc_cli_update_supports_hosts_without_homebrew
      cleanup
      test_sandbox=""
      test_zshrc_cli_update_skips_neovim_when_missing
      cleanup
      test_sandbox=""
      test_zshrc_cli_update_commits_lockfile_when_confirmed
      cleanup
      test_sandbox=""
      test_zshrc_cli_update_keeps_lockfile_when_declined
      cleanup
      test_sandbox=""
      ;;
    ghostty)
      test_ghostty_maps_physical_herdr_keys
      ;;
    *)
      fail "unknown test: $name"
      ;;
  esac
  print "PASS $name"
}

case "${1:-all}" in
  all)
    for test_name in setup darwin linux herdr cli ghostty; do
      run_test "$test_name"
      cleanup
      test_sandbox=""
    done
    ;;
  setup | darwin | linux | herdr | cli | ghostty)
    run_test "$1"
    ;;
  *)
    fail "unknown test: $1"
    ;;
esac

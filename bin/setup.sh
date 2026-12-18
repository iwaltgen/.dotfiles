#!/bin/zsh

if [[ $OSTYPE == darwin* ]]; then
  "$HOME/.dotfiles/bin/prelude.darwin.sh" || exit 1
elif [[ $OSTYPE == linux* ]]; then
  "$HOME/.dotfiles/bin/prelude.linux.sh" || exit 1
fi

config_home="${XDG_CONFIG_HOME:-$HOME/.config}"

link_dotfile() {
  local source_path="$1"
  local target_path="$2"

  if [[ ! -e "$source_path" ]]; then
    print -u2 -- "링크 원본이 없습니다: $source_path"
    return 1
  fi

  if [[ -e "$target_path" && ! -L "$target_path" ]]; then
    local backup_date
    local backup_path
    local backup_number=0

    backup_date="$(date +%Y%m%d)" || return 1
    backup_path="${target_path}.bak-${backup_date}"
    while [[ -e "$backup_path" || -L "$backup_path" ]]; do
      (( backup_number += 1 ))
      backup_path="${target_path}.bak-${backup_date}-${backup_number}"
    done

    mv "$target_path" "$backup_path" || return 1
    if ! ln -sfn "$source_path" "$target_path"; then
      if ! mv "$backup_path" "$target_path"; then
        print -u2 -- "기존 경로를 복구하지 못했습니다: $target_path"
      fi
      return 1
    fi
    print "기존 경로를 백업했습니다: $target_path -> $backup_path"
    return 0
  fi

  ln -sfn "$source_path" "$target_path"
}

remove_managed_legacy_link() {
  local target_path="$1"
  shift

  [[ -L "$target_path" ]] || return 0

  local current_source
  current_source="$(readlink "$target_path")" || return 1

  local managed_source
  for managed_source in "$@"; do
    if [[ "$current_source" == "$managed_source" ]]; then
      rm "$target_path"
      return
    fi
  done

  return 0
}

# tmux plugin manager
tpm_dir="$HOME/.tmux/plugins/tpm"
if [[ ! -d "$tpm_dir/.git" ]]; then
  if [[ -e "$tpm_dir" || -L "$tpm_dir" ]]; then
    print -u2 -- "TPM 경로가 Git 저장소가 아닙니다: $tpm_dir"
    exit 1
  fi
  mkdir -p "${tpm_dir:h}" || exit 1
  git clone --depth 1 https://github.com/tmux-plugins/tpm "$tpm_dir" || exit 1
fi

# mise
if [[ ! -x "$HOME/.local/bin/mise" ]]; then
  curl --fail --show-error --silent --location https://mise.run | sh
fi
if [[ ! -x "$HOME/.local/bin/mise" ]]; then
  print -u2 -- "mise 설치에 실패했습니다"
  exit 1
fi

mkdir -p "$config_home/mise" || exit 1
link_dotfile "$HOME/.dotfiles/mise/config.toml" "$config_home/mise/config.toml" || exit 1

elixir_version="$("$HOME/.local/bin/mise" latest elixir@1.20)" || exit 1
case "$elixir_version" in
  1.20.<->-otp-29) ;;
  *)
    print -u2 -- "OTP 29 기반 Elixir 1.20.x 가 필요합니다. 확인된 버전: $elixir_version"
    exit 1
    ;;
esac

MISE_CEILING_PATHS="$HOME" \
  "$HOME/.local/bin/mise" -C "$HOME" install --yes || exit 1

# dotfiles
mkdir -p \
  "$config_home/atuin" \
  "$config_home/ghostty" \
  "$config_home/herdr" \
  "$config_home/rex" \
  "$config_home/zed" \
  "$config_home/agents" \
  "$HOME/.local/bin" \
  "$HOME/.claude" \
  "$HOME/.codex" || exit 1

link_dotfile "$HOME/.dotfiles/.zshrc" "$HOME/.zshrc" || exit 1
remove_managed_legacy_link \
  "$HOME/.zshrc.cli" \
  "$HOME/.dotfiles/.zshrc.cli" || exit 1
remove_managed_legacy_link \
  "$HOME/.zshrc.os" \
  "$HOME/.dotfiles/.zshrc.darwin" \
  "$HOME/.dotfiles/.zshrc.linux" || exit 1
# 더 이상 관리하지 않는 도구의 링크를 다른 머신에서도 지운다
remove_managed_legacy_link "$HOME/.ideavimrc" "$HOME/.dotfiles/.ideavimrc" || exit 1
remove_managed_legacy_link "$HOME/.local/bin/idea" "$HOME/.dotfiles/bin/idea.darwin.sh" || exit 1
remove_managed_legacy_link \
  "$HOME/.local/bin/link-superpowers-docs" \
  "$HOME/.dotfiles/bin/ensure-superpowers-docs-link.darwin.sh" || exit 1
remove_managed_legacy_link \
  "$HOME/.dotfiles/docs/superpowers" \
  "$HOME/syncthing/agents/superpowers/dotfiles" || exit 1
link_dotfile "$HOME/.dotfiles/nvim" "$config_home/nvim" || exit 1
link_dotfile "$HOME/.dotfiles/atuin/config.toml" "$config_home/atuin/config.toml" || exit 1
link_dotfile "$HOME/.dotfiles/ghostty.conf" "$config_home/ghostty/config" || exit 1
link_dotfile "$HOME/.dotfiles/herdr/config.toml" "$config_home/herdr/config.toml" || exit 1
link_dotfile "$HOME/.dotfiles/rex/init.lua" "$config_home/rex/init.lua" || exit 1
link_dotfile "$HOME/.dotfiles/.starship.toml" "$HOME/.starship.toml" || exit 1

# CLI 테마: 앱별 기본 경로를 유지합니다.
app_config_home="$config_home"
[[ $OSTYPE == darwin* ]] && app_config_home="$HOME/Library/Application Support"
mkdir -p "$config_home/atuin/themes" "$HOME/.claude/themes" \
  "$app_config_home/lazygit" "$app_config_home/lazydocker" || exit 1
link_dotfile "$HOME/.dotfiles/themes/atuin.toml" "$config_home/atuin/themes/catppuccin-terminal.toml" || exit 1
link_dotfile "$HOME/.dotfiles/themes/gdu.yaml" "$HOME/.gdu.yaml" || exit 1
link_dotfile "$HOME/.dotfiles/themes/lazygit.yml" "$app_config_home/lazygit/config.yml" || exit 1
link_dotfile "$HOME/.dotfiles/themes/lazydocker.yml" "$app_config_home/lazydocker/config.yml" || exit 1
for flavour in mocha latte; do
  link_dotfile "$HOME/.dotfiles/themes/claude/catppuccin-$flavour.json" \
    "$HOME/.claude/themes/catppuccin-$flavour.json" || exit 1
done

# zed (config_home 은 macOS 와 Linux 가 같아 OS 분기가 필요 없다)
link_dotfile "$HOME/.dotfiles/zed/settings.json" "$config_home/zed/settings.json" || exit 1
link_dotfile "$HOME/.dotfiles/zed/keymap.json" "$config_home/zed/keymap.json" || exit 1

link_dotfile "$HOME/.dotfiles/GLOBAL_AGENTS.md" "$config_home/agents/AGENTS.md" || exit 1
link_dotfile "$HOME/.dotfiles/GLOBAL_AGENTS.md" "$config_home/zed/AGENTS.md" || exit 1
link_dotfile "$HOME/.dotfiles/GLOBAL_AGENTS.md" "$HOME/.claude/CLAUDE.md" || exit 1
link_dotfile "$HOME/.dotfiles/GLOBAL_AGENTS.md" "$HOME/.codex/AGENTS.md" || exit 1
link_dotfile "$HOME/.dotfiles/claude/shared.settings.json" "$HOME/.claude/shared.settings.json" || exit 1
link_dotfile "$HOME/.dotfiles/codex/shared.config.toml" "$HOME/.codex/shared.config.toml" || exit 1

# 공유 프로필은 셸 함수로 실행할 때만 적용되므로 머신별 config.toml 에도 기록한다.
# 문서에 없는 플래그라 이름이 바뀔 수 있어, 실패해도 설치는 계속한다.
MISE_CEILING_PATHS="$HOME" \
  "$HOME/.local/bin/mise" -C "$HOME" exec -- codex features disable daemon_auto_start || \
  print -u2 -- "Codex 데몬 자동 시작을 끄지 못했습니다"

# 개인 Wiki(~/.aifiles)가 동기화된 머신에서만 전역 조회 스킬을 연결한다
if [[ -d "$HOME/.aifiles/.agents/skills/wiki-recall" ]]; then
  mkdir -p "$HOME/.agents/skills" "$HOME/.claude/skills" || exit 1
  link_dotfile "$HOME/.aifiles/.agents/skills/wiki-recall" "$HOME/.agents/skills/wiki-recall" || exit 1
  link_dotfile "$HOME/.aifiles/.claude/skills/wiki-recall" "$HOME/.claude/skills/wiki-recall" || exit 1
fi

link_dotfile "$HOME/.dotfiles/.tmux.conf" "$HOME/.tmux.conf" || exit 1
link_dotfile "$HOME/.dotfiles/.tmux.theme.conf" "$HOME/.tmux.theme.conf" || exit 1
link_dotfile "$HOME/.dotfiles/.tmux.user.conf" "$HOME/.tmux.user.conf" || exit 1

# git
link_dotfile "$HOME/.dotfiles/.gitconfig" "$HOME/.gitconfig" || exit 1

# gpg
mkdir -p "$HOME/.gnupg" || exit 1
chmod 700 "$HOME/.gnupg" || exit 1
link_dotfile "$HOME/.dotfiles/.gnupg/gpg.conf" "$HOME/.gnupg/gpg.conf" || exit 1
link_dotfile "$HOME/.dotfiles/.gnupg/gpg-agent.conf" "$HOME/.gnupg/gpg-agent.conf" || exit 1

# ntfs
mkdir -p "$HOME/.ntfs" || exit 1

print "설치를 마쳤습니다. 새 터미널을 열어 셸 설정을 다시 읽으세요."

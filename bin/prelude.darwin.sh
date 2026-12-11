#!/bin/zsh

# homebrew
brew_bin="${commands[brew]:-/opt/homebrew/bin/brew}"
if [[ ! -x "$brew_bin" ]]; then
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" || exit 1
  brew_bin=/opt/homebrew/bin/brew
fi
if [[ ! -x "$brew_bin" ]]; then
  print -u2 -- "Homebrew 설치에 실패했습니다"
  exit 1
fi
eval "$("$brew_bin" shellenv)"

brew install git || exit 1

# zsh
oh_my_zsh_dir="$HOME/.oh-my-zsh"
if [[ ! -d "$oh_my_zsh_dir/.git" ]]; then
  if [[ -e "$oh_my_zsh_dir" || -L "$oh_my_zsh_dir" ]]; then
    print -u2 -- "Oh My Zsh 경로가 Git 저장소가 아닙니다: $oh_my_zsh_dir"
    exit 1
  fi
  git clone https://github.com/ohmyzsh/ohmyzsh.git "$oh_my_zsh_dir" || exit 1
fi

zsh_path=/bin/zsh
current_shell="$(dscl . -read "/Users/$USER" UserShell | awk '{print $2}')"
if [[ -z "$current_shell" ]]; then
  print -u2 -- "현재 로그인 셸을 확인할 수 없습니다"
  exit 1
fi
if [[ "$current_shell" != "$zsh_path" ]]; then
  chsh -s "$zsh_path" || exit 1
fi

# zinit
zinit_script="$HOME/.local/share/zinit/zinit.git/zinit.zsh"
if [[ ! -f "$zinit_script" ]]; then
  zsh -c "$(curl --fail --show-error --silent --location https://raw.githubusercontent.com/zdharma-continuum/zinit/HEAD/scripts/install.sh)" || exit 1
  if [[ ! -f "$zinit_script" ]]; then
    print -u2 -- "Zinit 설치에 실패했습니다"
    exit 1
  fi
fi

# homebrew bundle
pushd "$HOME/.dotfiles/brew" || exit 1
brew bundle || exit 1
popd || exit 1

# 내려받은 파일의 SHA-256이 기대값과 다르면 파일을 지우고 실패합니다.
download_verified() {
  local url="$1" file="$2" sha256="$3"
  wget --output-document "$file" "$url" || return 1
  if ! print -r -- "$sha256  $file" | shasum -a 256 --check --status; then
    print -u2 -- "체크섬이 일치하지 않습니다: $url"
    rm -f "$file"
    return 1
  fi
}

# 폰트 (상위 Homebrew cask 없음)
fonts_dir="$HOME/Library/Fonts"
mkdir -p "$fonts_dir" || exit 1
pushd "$fonts_dir" || exit 1

# jetendard: JetBrainsMono Nerd Font Mono + Pretendard 한글 글리프
if [[ ! -f Jetendard-Regular.ttf ]]; then
  download_verified https://github.com/kuskhan/jetendard/releases/download/v0.1.0/Jetendard-TTF.zip Jetendard.zip \
    399ab416895c01ddc1d43db509d7aa7cede4ad209f597ae8639c6d0194c2b133 || exit 1
  unzip -oqj Jetendard.zip 'ttf/*' -d . || exit 1
  rm Jetendard.zip || exit 1
fi

# yeomil mono nerd font: Geist Mono + Pretendard, Nerd Fonts 패치
if [[ ! -f YeomilMonoNerdFont-Regular.ttf ]]; then
  download_verified https://github.com/taevel02/yeomil-mono/releases/download/v1.1.2/YeomilMono-NerdFont-TTF.zip YeomilMono.zip \
    4f006ef6cdb1b1eaa2288907da2336078ecb19b61e2c4d59d5230e487e7abb40 || exit 1
  unzip -oq YeomilMono.zip -d . || exit 1
  rm YeomilMono.zip || exit 1
fi

popd || exit 1

# 키 반복
defaults write -g ApplePressAndHoldEnabled -bool false || exit 1
defaults write -g InitialKeyRepeat -int 10 || exit 1 # 일반 최솟값은 15 (225 ms)
defaults write -g KeyRepeat -int 1 || exit 1 # 일반 최솟값은 2 (30 ms)

# Look Up(cmd+ctrl+D, 심볼릭 핫키 70)을 꺼서 rex lazydocker 팝업이 키를 받게 합니다.
# {...} 표기는 값을 문자열로 저장하므로 XML로 bool 타입을 지정합니다.
defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 70 '<dict><key>enabled</key><false/></dict>' || exit 1
# 비공개 도구라 없을 수 있습니다. 없으면 다시 로그인한 뒤에 적용됩니다.
activate_settings=/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings
if [[ -x "$activate_settings" ]]; then
  "$activate_settings" -u
fi

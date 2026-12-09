#!/bin/zsh

# PPA와 universe 저장소는 Ubuntu에만 있습니다. lsb_release가 없는 최소 Debian은 Ubuntu가 아닌 것으로 봅니다.
is_ubuntu=false
[[ "$(lsb_release -is 2>/dev/null)" == Ubuntu ]] && is_ubuntu=true

# 내려받은 파일의 SHA-256이 기대값과 다르면 파일을 지우고 실패합니다.
download_verified() {
  local url="$1" file="$2" sha256="$3"
  wget --output-document "$file" "$url" || return 1
  if ! print -r -- "$sha256  $file" | sha256sum --check --status; then
    print -u2 -- "체크섬이 일치하지 않습니다: $url"
    rm -f "$file"
    return 1
  fi
}

# 필수 CLI 도구
if [[ "$is_ubuntu" == true ]]; then
  sudo add-apt-repository --yes ppa:git-core/ppa || exit 1
fi
sudo apt-get update || exit 1
sudo apt-get install --yes \
	zsh ca-certificates lsb-release gnupg \
	fontconfig curl wget unzip htop git libnss3-tools \
	build-essential make || exit 1

oh_my_zsh_dir="$HOME/.oh-my-zsh"
if [[ ! -d "$oh_my_zsh_dir/.git" ]]; then
  if [[ -e "$oh_my_zsh_dir" || -L "$oh_my_zsh_dir" ]]; then
    print -u2 -- "Oh My Zsh 경로가 Git 저장소가 아닙니다: $oh_my_zsh_dir"
    exit 1
  fi
  git clone https://github.com/ohmyzsh/ohmyzsh.git "$oh_my_zsh_dir" || exit 1
fi

zsh_path="${commands[zsh]}"
current_shell="$(getent passwd "$USER" | cut -d: -f7)"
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

# 폰트
fonts_dir="$HOME/.local/share/fonts"
mkdir -p "$fonts_dir" || exit 1
pushd "$fonts_dir" || exit 1

fonts_changed=false
if ! fc-list : family | grep -Fqi 'Hack Nerd Font'; then
  download_verified https://github.com/ryanoasis/nerd-fonts/releases/download/v3.1.1/Hack.zip Hack.zip \
    5cffb9dab5aeba7294cab8b32a8d50c8263f63d6083b38411e4003d13424068e || exit 1
  unzip -oq Hack.zip -d . || exit 1
  rm Hack.zip || exit 1
  fonts_changed=true
fi

if ! fc-list : family | grep -Eqi 'D2Coding.*Nerd Font'; then
  download_verified https://github.com/ryanoasis/nerd-fonts/releases/download/v3.1.1/D2Coding.zip D2Coding.zip \
    621c418c0728500c73a45a6ba81ee949ee4ac65ef66d87c9b73dee1471941015 || exit 1
  unzip -oq D2Coding.zip -d . || exit 1
  rm D2Coding.zip || exit 1
  fonts_changed=true
fi

if ! fc-list : family | grep -Fqi 'JetBrainsMono Nerd Font'; then
  download_verified https://github.com/ryanoasis/nerd-fonts/releases/download/v3.1.1/JetBrainsMono.zip JetBrainsMono.zip \
    6481301aaeab1d537c7eef436698a7511e74090cad90a4a7ef6879e2848d21aa || exit 1
  unzip -oq JetBrainsMono.zip -d . || exit 1
  rm JetBrainsMono.zip || exit 1
  fonts_changed=true
fi

# jetendard: JetBrainsMono Nerd Font Mono + Pretendard 한글 글리프 (nerd-fonts 릴리스 없음. 개인 빌드)
if ! fc-list : family | grep -Fqi 'Jetendard'; then
  download_verified https://github.com/kuskhan/jetendard/releases/download/v0.1.0/Jetendard-TTF.zip Jetendard.zip \
    399ab416895c01ddc1d43db509d7aa7cede4ad209f597ae8639c6d0194c2b133 || exit 1
  unzip -oqj Jetendard.zip 'ttf/*' -d . || exit 1
  rm Jetendard.zip || exit 1
  fonts_changed=true
fi

# yeomil mono nerd font: Geist Mono + Pretendard, Nerd Fonts 심볼 패치
if ! fc-list : family | grep -Fqi 'YeomilMono Nerd Font'; then
  download_verified https://github.com/taevel02/yeomil-mono/releases/download/v1.1.2/YeomilMono-NerdFont-TTF.zip YeomilMono.zip \
    4f006ef6cdb1b1eaa2288907da2336078ecb19b61e2c4d59d5230e487e7abb40 || exit 1
  unzip -oq YeomilMono.zip -d . || exit 1
  rm YeomilMono.zip || exit 1
  fonts_changed=true
fi

if [[ "$fonts_changed" == true ]]; then
  fc-cache -fv || exit 1
fi

popd || exit 1

# AppImage
if [[ "$is_ubuntu" == true ]]; then
  sudo add-apt-repository --yes universe || exit 1
fi
sudo apt-get install --yes libfuse2 || exit 1

# Homebrew

CLI 도구는 mise([`mise/config.toml`](../mise/config.toml))가 우선입니다. Brewfile에는 다음만 남깁니다.

- mise 설치 전에 필요한 부트스트랩 도구: `git`, 폰트를 내려받는 `wget`
- 서비스와 시스템 통합: `syncthing`(launchd 서비스), `gnupg`·`pinentry-mac`
- 네이티브 라이브러리: `efl`, `wxwidgets`, `mingw-w64`
- mise 레지스트리에 동등한 백엔드가 없는 CLI
- 그래픽 애플리케이션(`cask`)과 App Store 앱(`mas`)

mise 백엔드가 있어도 다음은 Brewfile에 둡니다.

- `ffmpeg`, `sqlite`: `efl`이 의존하므로 mise로 옮겨도 Homebrew 설치본이 남습니다.
- `coreutils`: mise 백엔드는 uutils(Rust 재구현)라 GNU 동작과 다릅니다.
- `mole`: mise 백엔드가 `github`뿐이라 `aqua`·`core`·`conda` 기준에 맞지 않습니다.
- `cocoapods`: mise 백엔드가 `gem`이라 Ruby 런타임이 따로 필요합니다.

## 적용

`bin/setup.sh`가 macOS에서 `brew bundle`을 실행합니다. 따로 적용하려면 다음을 실행합니다.

```sh
brew bundle --file="$HOME/.dotfiles/brew/Brewfile"
```

## 도구 추가

먼저 mise 레지스트리에 백엔드가 있는지 확인합니다. 결과가 있으면 `mise/config.toml`에 추가합니다.

```sh
mise registry <도구>
```

결과가 없을 때만 Brewfile에 직접 한 줄을 추가합니다. Brewfile은 손으로 정리한 목록이므로 `brew bundle dump`로 덮어쓰지 않습니다.

## 정리

setup은 Brewfile에서 빠진 항목을 지우지 않습니다. 먼저 지울 대상 목록을 확인합니다.

```sh
brew bundle cleanup --file="$HOME/.dotfiles/brew/Brewfile"
```

이 목록에는 장비별로 설치한 앱도 포함됩니다. 그래서 `--force`로 한 번에 지우지 않고, 필요 없는 항목만 하나씩 지웁니다. mise로 옮긴 도구는 mise 설치본이 잡히는지 확인한 뒤 Homebrew 설치본을 지웁니다.

```sh
mise which <도구> && brew uninstall <formula>
```

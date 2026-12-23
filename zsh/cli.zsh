# 공통 명령줄 alias 와 래퍼.

# 독립 실행형 CLI 도구는 mise 로 설치한다
(( $+commands[bat] && $+aliases[less] )) && unalias less

if (( $+commands[bat] )); then
  export BAT_THEME_LIGHT="Catppuccin Latte"
  export BAT_THEME_DARK="Catppuccin Mocha"
  alias cat=bat

  less() {
    command bat --paging=always --pager='less -R +G' "$@"
  }
fi
if (( $+commands[delta] )); then
  delta() {
    "$HOME/.dotfiles/bin/delta-themed.sh" "$@"
  }
  alias diff=delta
fi

# ANSI 색상은 Ghostty의 Mocha/Latte 팔레트를 따릅니다.
export JQ_COLORS='0;90:0;33:0;33:0;36:0;32:1;39:1;39:1;34'
(( $+commands[duf] )) && alias duf='duf -theme ansi'
(( $+commands[gping] )) && alias ping=gping
(( $+commands[lazygit] )) && alias lg=lazygit
(( $+commands[lazydocker] )) && alias ld=lazydocker

if (( $+commands[btm] )); then
  btm() {
    "$HOME/.dotfiles/bin/bottom-themed.sh" "$@"
  }
fi

# xh는 argv[0]으로 HTTPie 호환 모드를 판별하므로 alias로는 켜지지 않는다.
if (( $+commands[xh] )); then
  alias http='XH_HTTPIE_COMPAT_MODE=1 xh'
  alias https='XH_HTTPIE_COMPAT_MODE=1 xh --https'

  # ifconfig.me 루트는 User-Agent로 평문/HTML을 가르므로 전용 엔드포인트를 쓴다.
  alias myip='xh --ignore-stdin --body https://ifconfig.me/ip'

  # 인자를 주면 그 IP를, 없으면 내 IP를 조회한다.
  # ip-api.com은 무료 티어가 HTTP 전용이라 제외했다.
  ipwho() {
    xh --ignore-stdin --body "https://ipwho.is/${1:-}"
  }
fi

if (( $+commands[eza] )); then
  eza() {
    "$HOME/.dotfiles/bin/eza-themed.sh" "$@"
  }

  eza_params=('--git' '--icons' '--classify' '--group-directories-first' '--time-style=long-iso' '--group')

  alias ls='eza ${eza_params}'
  alias ll='eza --header --long ${eza_params}'
  alias l='eza --all --header --long ${eza_params}'
  alias lm='eza --all --header --long --sort=modified ${eza_params}'
  alias la='eza -lbhHigUmuSa'
  alias lt='eza --tree --level=2'
  alias tree='eza --tree --level=2'
fi

(( $+commands[nvim] )) && alias vi=nvim

# 에이전트 CLI 는 기본적으로 호스트 전체 접근으로 실행한다. --safe 를 주면 자체 보호 장치를 켠 채 실행한다.
if (( $+commands[claude] )); then
  # 셸 함수를 거치지 않는 실행에서도 mise 밖에 설치본이 생기지 않게 한다
  export DISABLE_AUTOUPDATER=1

  claude() {
    local -a args=()
    local arg
    local safe=0
    local explicit_settings=0
    local shared_settings="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/shared.settings.json"
    local parse_options=1

    for arg in "$@"; do
      if (( parse_options )) && [[ "$arg" == --safe ]]; then
        safe=1
        continue
      fi
      if (( parse_options )) && [[ "$arg" == --settings || "$arg" == --settings=* ]]; then
        explicit_settings=1
      fi
      args+=("$arg")
      [[ "$arg" == -- ]] && parse_options=0
    done

    if (( ! explicit_settings )) && [[ -f "$shared_settings" ]]; then
      local theme detected
      source "$HOME/.dotfiles/bin/terminal-theme.zsh"
      local flavour=mocha
      [[ "$theme" == light ]] && flavour=latte
      local selected_theme="$theme-ansi"
      if [[ -f "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/themes/catppuccin-$flavour.json" ]]; then
        selected_theme="custom:catppuccin-$flavour"
      fi
      local settings
      settings=$(command jq -c --arg theme "$selected_theme" '.theme = $theme' "$shared_settings") || return 1
      args=(--settings "$settings" "${args[@]}")
    fi

    if (( safe )); then
      CLAUDE_CODE_NO_FLICKER=1 command claude "${args[@]}"
    else
      CLAUDE_CODE_NO_FLICKER=1 command claude --dangerously-skip-permissions "${args[@]}"
    fi
  }
fi

if (( $+commands[codex] )); then
  codex() {
    local -a args=()
    local arg
    local on_daemon=0
    local safe=0
    local explicit_profile=0
    local shared_config="${CODEX_HOME:-$HOME/.codex}/shared.config.toml"
    local parse_options=1

    for arg in "$@"; do
      if (( parse_options )) && [[ "$arg" == --safe ]]; then
        safe=1
        continue
      elif (( parse_options )) && [[ "$arg" == --on-daemon ]]; then
        on_daemon=1
        continue
      fi
      if (( parse_options )) && [[ "$arg" == --profile || "$arg" == --profile=* || "$arg" == -p || "$arg" == -p?* ]]; then
        explicit_profile=1
      fi
      args+=("$arg")
      [[ "$arg" == -- ]] && parse_options=0
    done

    # 프로필을 지원하지 않는 관리 명령은 기존 사용자 설정으로 실행합니다.
    local option_value=0
    for arg in "${args[@]}"; do
      if (( option_value )); then
        option_value=0
        continue
      fi
      case "$arg" in
        --) break ;;
        -c | --config | --enable | --disable | --remote | --remote-auth-token-env | -i | --image | -m | --model | --local-provider | -p | --profile | -s | --sandbox | -C | --cd | --add-dir | -a | --ask-for-approval)
          option_value=1 ;;
        agents | login | logout | plugin | app-server | remote-control | app | completion | update | doctor | debug | apply | a | migrate-rollouts | cloud | exec-server | features | help)
          explicit_profile=1
          break ;;
        -*) ;;
        *) break ;;
      esac
    done
    if (( ! explicit_profile )) && [[ -f "$shared_config" ]]; then
      local theme detected
      source "$HOME/.dotfiles/bin/terminal-theme.zsh"
      local flavour=mocha
      [[ "$theme" == light ]] && flavour=latte
      args=(-c "tui.theme=\"catppuccin-$flavour\"" --profile shared "${args[@]}")
    fi
    (( on_daemon )) || args=(--no-daemon "${args[@]}")

    if (( safe )); then
      command codex "${args[@]}"
    else
      command codex --dangerously-bypass-approvals-and-sandbox "${args[@]}"
    fi
  }
fi

update-cli-tools() {
  if (( $+commands[brew] )); then
    # brew는 cask 교체 시 Kiri를 종료시키고 다시 띄우지 않으므로, 켜져 있었으면 upgrade 성패와 무관하게 되살린다
    local docker_was_up=0 brew_status=0
    command docker info >/dev/null 2>&1 && docker_was_up=1
    command brew upgrade -y || brew_status=$?
    if (( docker_was_up )) && ! command docker info >/dev/null 2>&1; then
      command open -ga Kiri || return
    fi
    (( brew_status == 0 )) || return $brew_status
    command brew cleanup --prune=all || return
  fi

  if (( ! $+commands[mise] )); then
    print -u2 -- 'mise 가 설치되어 있지 않습니다'
    return 127
  fi

  command mise self-update --yes || return
  command mise upgrade --minimum-release-age 0s --interactive || return
  # upgrade는 이전 버전을 남기므로 어떤 설정도 참조하지 않는 버전을 지운다
  command mise prune --yes || return

  if (( $+commands[nvim] )); then
    # AstroNvim이 갱신되면 새 버전 고정 목록은 다음 실행에서 적용되므로 두 번 동기화한다
    command nvim --headless '+Lazy! sync' +qa || return
    command nvim --headless '+Lazy! sync' +qa || return
    # build 훅의 :TSUpdate는 비동기라 headless 종료 전에 끝나지 않으므로 기다린다
    command nvim --headless '+lua require("nvim-treesitter").update():wait(300000)' +qa || return

    # 갱신으로 바뀌는 저장소 파일은 lockfile뿐이므로 그 파일만 확인 후 커밋한다
    local repo="$HOME/.dotfiles" lockfile=nvim/lazy-lock.json
    if [[ -n "$(command git -C "$repo" status --porcelain -- "$lockfile" 2>/dev/null)" ]]; then
      command git -C "$repo" --no-pager diff --stat -- "$lockfile"
      local answer
      read -r -u 0 "answer?$lockfile 변경을 커밋할까요? [y/N] "
      if [[ "$answer" == [yY]* ]]; then
        command git -C "$repo" commit -m 'chore: Neovim 플러그인 lockfile 갱신' -- "$lockfile" || return
      fi
    fi
  fi
}

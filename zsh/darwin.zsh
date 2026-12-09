# Docs: https://zsh.sourceforge.io/Doc/Release/

# gpg-agent는 GnuPG 2.1부터 필요할 때 자동으로 시작합니다. pinentry가 현재 터미널을 쓰도록 TTY만 알립니다.
export GPG_TTY=$(tty)

# Tailscale
alias tailscale=/Applications/Tailscale.app/Contents/MacOS/Tailscale

# Nix
if [ -e '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh' ]; then
  source '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh'
fi

# Rex는 Home/End를 일반 모드에서 CSI(^[[H, ^[[F)로 보냅니다. Ghostty는 SS3(^[OH, ^[OF)로 보냅니다.
bindkey "^[[H" beginning-of-line
bindkey "^[[F" end-of-line

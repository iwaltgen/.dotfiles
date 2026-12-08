# Docs: https://zsh.sourceforge.io/Doc/Release/

# gpg-agent (https://gnupg.org/documentation/manuals/gnupg-2.0/Invoking-GPG_002dAGENT.html)
# gpgconf --kill gpg-agent
# gpg-connect-agent updatestartuptty /bye
gpg-agent --daemon --enable-ssh-support > /dev/null 2>&1
export GPG_AGENT_INFO=$HOME/.gnupg/S.gpg-agent:0:1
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

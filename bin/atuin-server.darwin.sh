#!/bin/zsh

# 이 Mac에서 Atuin 동기화 서버를 구동하고 Tailscale 네트워크(tailnet) 안에만 HTTPS로 공개합니다.
# 여러 번 실행해도 결과가 같습니다. 계정 생성과 각 머신 연결은 atuin/README.md를 따릅니다.

[[ "$(uname -s)" == Darwin ]] || exit 0

readonly mise_bin="$HOME/.local/bin/mise"
readonly tailscale_bin="/Applications/Tailscale.app/Contents/MacOS/Tailscale"
readonly config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
readonly server_config="$config_home/atuin/server.toml"
readonly sync_address_file="$config_home/atuin/sync_address"
readonly db_dir="$HOME/.local/share/atuin-server"
readonly label="local.atuin-server"
readonly plist="$HOME/Library/LaunchAgents/$label.plist"
readonly log_file="$HOME/Library/Logs/atuin-server.log"
readonly port=8888
readonly managed_marker="bin/atuin-server.darwin.sh가 생성합니다."

fail() {
  print -u2 -- "$1"
  exit 1
}

[[ -x "$mise_bin" ]] || fail "mise가 설치되어 있지 않습니다: $mise_bin"
[[ -x "$tailscale_bin" ]] || fail "Tailscale 앱이 설치되어 있지 않습니다: $tailscale_bin"
(( ${+commands[jq]} )) || fail "jq가 필요합니다. mise install을 먼저 실행하세요."

# 내용이 다를 때만 파일을 씁니다. 이 스크립트가 만들지 않은 파일은 덮어쓰지 않습니다.
# 파일을 바꿨으면 0, 그대로 두었으면 1을 반환합니다.
write_managed() {
  local target="$1" content="$2"
  [[ -f "$target" && "$(<"$target")" == "$content" ]] && return 1
  if [[ -e "$target" ]] && ! grep -Fq -- "$managed_marker" "$target"; then
    fail "직접 관리하는 파일이 있어 덮어쓰지 않습니다: $target"
  fi
  print -r -- "$content" > "$target" || fail "파일을 쓰지 못했습니다: $target"
  return 0
}

# 1. atuin-server 바이너리: 서버 머신에만 mise 설정 조각을 연결해 설치합니다.
mkdir -p "$config_home/mise/conf.d" "$config_home/atuin" "$db_dir" "${plist:h}" "${log_file:h}" ||
  fail "디렉터리를 만들지 못했습니다."
ln -sfn "$HOME/.dotfiles/mise/atuin-server.toml" "$config_home/mise/conf.d/atuin-server.toml" ||
  fail "mise 설정을 연결하지 못했습니다."
MISE_CEILING_PATHS="$HOME" "$mise_bin" -C "$HOME" install --yes github:atuinsh/atuin ||
  fail "atuin-server를 설치하지 못했습니다."
install_dir="$("$mise_bin" -C "$HOME" where github:atuinsh/atuin)" || fail "atuin-server 설치 경로를 찾지 못했습니다."
# 버전 경로 대신 latest 링크를 써서 업그레이드 후에도 LaunchAgent를 고치지 않습니다.
readonly server_bin="${install_dir:h}/latest/atuin-server"
[[ -x "$server_bin" ]] || fail "atuin-server 실행 파일이 없습니다: $server_bin"

# 2. 서버 설정: 루프백에만 바인딩하고 가입을 닫습니다. 계정은 atuin-server admin으로 만듭니다.
# SQLite 경로가 절대 경로여야 해서 저장소에 링크하지 않고 생성합니다.
write_managed "$server_config" "# $managed_marker
host = \"127.0.0.1\"
port = $port
open_registration = false
db_uri = \"sqlite://$db_dir/atuin.db\""
config_changed=$?

# 3. LaunchAgent: 로그인하면 서버를 띄우고, 종료되면 다시 띄웁니다.
write_managed "$plist" "<?xml version=\"1.0\" encoding=\"UTF-8\"?>
<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">
<!-- $managed_marker -->
<plist version=\"1.0\">
<dict>
  <key>Label</key>
  <string>$label</string>
  <key>ProgramArguments</key>
  <array>
    <string>$server_bin</string>
    <string>start</string>
  </array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>ATUIN_CONFIG_DIR</key>
    <string>${server_config:h}</string>
  </dict>
  <key>WorkingDirectory</key>
  <string>$HOME</string>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>StandardOutPath</key>
  <string>$log_file</string>
  <key>StandardErrorPath</key>
  <string>$log_file</string>
</dict>
</plist>"
plist_changed=$?

if ! launchctl print "gui/$UID/$label" &> /dev/null; then
  launchctl bootstrap "gui/$UID" "$plist" || fail "LaunchAgent를 등록하지 못했습니다: $plist"
elif (( plist_changed == 0 )); then
  launchctl bootout "gui/$UID/$label" || fail "LaunchAgent를 내리지 못했습니다: $label"
  # bootout은 비동기로 끝나므로 서비스가 사라진 뒤 다시 등록합니다.
  for _ in {1..20}; do
    launchctl print "gui/$UID/$label" &> /dev/null || break
    sleep 0.5
  done
  launchctl bootstrap "gui/$UID" "$plist" || fail "LaunchAgent를 등록하지 못했습니다: $plist"
elif (( config_changed == 0 )); then
  launchctl kickstart -k "gui/$UID/$label" || fail "서버를 다시 시작하지 못했습니다: $label"
fi

for _ in {1..20}; do
  curl --fail --silent --output /dev/null "http://127.0.0.1:$port/" && break
  sleep 0.5
done
curl --fail --silent --output /dev/null "http://127.0.0.1:$port/" ||
  fail "서버가 응답하지 않습니다. 로그를 확인하세요: $log_file"

# 4. tailnet 공개: tailscale serve가 MagicDNS 이름으로 HTTPS 인증서를 받아 tailnet 안에만 프록시합니다.
# serve가 꺼진 tailnet이면 활성화 링크를 출력하고 기다리므로 출력을 숨기지 않습니다.
"$tailscale_bin" serve --bg "http://127.0.0.1:$port" ||
  fail "tailscale serve를 설정하지 못했습니다. 관리 콘솔에서 MagicDNS와 HTTPS 인증서를 켜세요."
dns_name="$("$tailscale_bin" status --json | jq -er '.Self.DNSName')" || fail "Tailscale 이름을 읽지 못했습니다."
readonly sync_address="https://${dns_name%.}"

# 5. 이 Mac도 클라이언트로 같은 주소를 씁니다. 주소는 공개 저장소에 두지 않습니다.
print -r -- "$sync_address" > "$sync_address_file" || fail "동기화 주소를 저장하지 못했습니다: $sync_address_file"

print -- "Atuin 서버를 구동했습니다: $sync_address"
print -- "계정이 없으면 atuin/README.md의 '서버 구성' 2단계로 계정을 만드세요."

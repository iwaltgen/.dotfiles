# Atuin 셀프 호스팅 동기화

Atuin 셸 기록을 공개 서버(`api.atuin.sh`) 대신 tailnet 안의 전용 서버로 동기화합니다.

- **서버:** macOS 한 대에서 `atuin-server`를 LaunchAgent로 구동합니다.
- **노출 범위:** 서버는 `127.0.0.1:8888`에만 바인딩합니다. `tailscale serve`가 `https://<머신>.<tailnet>.ts.net`으로 tailnet 안에만 HTTPS 프록시합니다.
- **설치:** `atuin-server`는 mise `github:` 백엔드로 서버 머신에만 설치합니다([`mise/atuin-server.toml`](../mise/atuin-server.toml)).
- **주소 관리:** 동기화 주소는 공개 저장소에 두지 않습니다. 머신마다 `~/.config/atuin/sync_address`에 저장하고 `.zshrc`가 `ATUIN_SYNC_ADDRESS`로 읽습니다.
- **암호화:** 기록은 클라이언트에서 암호화한 뒤 올라갑니다. 서버는 명령 내용을 읽을 수 없습니다. 단, 머신 ID·기록 개수·시각·크기는 서버에 남습니다.

## 사전 준비

- 모든 머신이 같은 tailnet에 로그인되어 있어야 합니다.
- Tailscale 관리 콘솔의 DNS 설정에서 **MagicDNS**와 **HTTPS Certificates**를 켭니다.
- 서버 Mac은 잠자기에 들어가면 동기화를 받지 못합니다. 상시 켜 두는 Mac을 쓰세요.

## 서버 구성 (서버 Mac에서 한 번)

1. 서버를 구동합니다. 여러 번 실행해도 결과가 같습니다.

   ```sh
   ~/.dotfiles/bin/atuin-server.darwin.sh
   ```

   스크립트가 하는 일:

   | 대상 | 경로 |
   |---|---|
   | mise 설정 조각 링크 후 설치 | `~/.config/mise/conf.d/atuin-server.toml` |
   | 서버 설정 생성 | `~/.config/atuin/server.toml` (가입 닫힘, SQLite) |
   | DB | `~/.local/share/atuin-server/atuin.db` |
   | LaunchAgent 등록 | `~/Library/LaunchAgents/local.atuin-server.plist` |
   | 로그 | `~/Library/Logs/atuin-server.log` |
   | tailnet 공개 | `tailscale serve --bg http://127.0.0.1:8888` |
   | 이 Mac의 동기화 주소 저장 | `~/.config/atuin/sync_address` |

2. 계정을 만듭니다(`open_registration = false`라 서버에서 직접 만듭니다). 비밀번호를 묻습니다.

   ```sh
   ATUIN_CONFIG_DIR=~/.config/atuin mise x github:atuinsh/atuin -- \
     atuin-server admin user create --email <EMAIL> <USERNAME>
   ```

## 각 머신 연결

**서버 Mac(첫 머신)**: 동기화 주소는 서버 구성 스크립트가 이미 저장했습니다.

1. 새 터미널을 엽니다.
2. Atuin Cloud에 로그인되어 있으면 로그아웃합니다. `atuin status`의 `Address`로 확인합니다.

   ```sh
   atuin logout
   ```
3. 로그인합니다. 키를 물으면 **빈칸으로 Enter**를 눌러 기존 키 파일을 씁니다.

   ```sh
   atuin login -u <USERNAME>
   ```
4. `atuin sync`로 기존 기록을 올립니다. 로컬 레코드 저장소에 다른 머신에서 받은 기록도 있으므로 모두 올라갑니다.
5. `atuin key`로 키를 출력해 비밀번호 관리자에 보관합니다. 잃어버리면 복구할 수 없습니다.

**다른 머신 (macOS·Linux)**: `bin/setup.sh`로 `.zshrc`가 연결되어 있어야 합니다.

1. Atuin Cloud에 로그인되어 있으면 `atuin logout`을 실행합니다.
2. 동기화 주소를 저장하고 새 터미널을 엽니다.

   ```sh
   mkdir -p ~/.config/atuin
   print -r -- https://<서버 머신>.<tailnet>.ts.net > ~/.config/atuin/sync_address
   ```
3. 로그인합니다. 키를 물으면 첫 머신의 `atuin key` 출력값을 붙여넣습니다. 로컬 기록은 그 키로 다시 암호화됩니다.

   ```sh
   atuin login -u <USERNAME>
   ```
4. `atuin sync`로 기록을 받습니다. 이후에는 셸이 `sync_frequency` 간격으로 자동 동기화합니다(`atuin status`로 확인).

`atuin setup --only --sync <URL>`은 쓰지 않습니다. 이 명령은 저장소에 연결된 `config.toml`에 주소를 써 넣습니다.

## 확인

```sh
atuin status                                   # 로그인한 서버와 계정
curl -fsS https://<서버 머신>.<tailnet>.ts.net/  # 다른 머신에서 서버 응답
tailscale serve status                         # 서버 Mac의 공개 설정
```

## 운영

- **업그레이드:** 서버 Mac에서 `mise up github:atuinsh/atuin` 후 `launchctl kickstart -k gui/$UID/local.atuin-server`를 실행합니다. LaunchAgent는 `latest` 링크를 실행하므로 다시 등록하지 않아도 됩니다.
- **중지:** `launchctl bootout gui/$UID/local.atuin-server`와 `tailscale serve reset`을 실행합니다. `serve reset`은 이 머신의 다른 serve 설정도 지웁니다.
- **백업:** `~/.local/share/atuin-server/atuin.db`를 백업합니다. 데이터가 암호화되어 있어 복원하려면 키가 필요합니다.
- **Atuin Cloud 데이터 삭제:** 모든 머신을 옮긴 뒤 클라우드 기록을 지우려면, 셸 변수를 비운 상태로 다시 로그인한 뒤 `atuin account delete`를 실행합니다. 로컬 기록은 지워지지 않습니다.
- **packfile 미지원:** packfile 묶음 전송은 공식 클라우드에만 있습니다. 셀프 서버는 레코드를 페이지 단위로 주고받습니다.

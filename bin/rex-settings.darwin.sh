#!/bin/zsh

# Ghostty 설정에서 옮긴 Rex 앱 설정을 적용합니다. 여러 번 실행해도 결과가 같습니다.
# 앱 설정은 Rex 앱(UserDefaults)이 저장하므로 init.lua로 관리할 수 없고, 앱이 실행 중이어야 합니다.
# 이 Mac에서 실행 중인 앱에 적용합니다. 다른 대상은 REX_CLIENT로 지정합니다.

[[ "$(uname -s)" == Darwin ]] || exit 0

readonly rex_bin="/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex"
readonly ghostty_themes="/Applications/Ghostty.app/Contents/Resources/ghostty/themes"

fail() {
  print -u2 -- "$1"
  exit 1
}

rex_do() {
  "$rex_bin" do "$@" > /dev/null
}

# 이미 등록된 테마는 이름으로 선택하고, 없을 때만 Ghostty 테마 파일을 가져옵니다.
set_theme() {
  local appearance="$1" name="$2"
  rex_do "client.setting.themes.$appearance.palette" value="$name" 2> /dev/null && return
  [[ -f "$ghostty_themes/$name" ]] || fail "Ghostty 테마 파일이 없습니다: $ghostty_themes/$name"
  rex_do client.theme.import path="$ghostty_themes/$name" || fail "테마를 가져오지 못했습니다: $name"
  rex_do "client.setting.themes.$appearance.palette" value="$name" || fail "테마를 선택하지 못했습니다: $name"
}

[[ -x "$rex_bin" ]] || fail "Rex가 설치되어 있지 않습니다: $rex_bin"
# 원격 앱도 같은 서버에 연결될 수 있으므로, 로컬 앱 프로세스의 PID로 client를 고릅니다.
if [[ -z "$REX_CLIENT" ]]; then
  app_pid="$(pgrep -fx /Applications/Rex.app/Contents/MacOS/Rex)" || fail "Rex 앱을 실행한 뒤 다시 실행하세요."
  REX_CLIENT="$("$rex_bin" client list --json | jq -r --argjson pid "$app_pid" \
    'first(.clients[] | select(.info.kind == "app" and .principal.pid == $pid) | .client_id)')"
  [[ -n "$REX_CLIENT" ]] || fail "로컬 Rex 앱이 서버에 연결되어 있지 않습니다."
  export REX_CLIENT
fi

# 터미널 폰트(Terminal Font): 터미널 글꼴입니다. 값은 설치된 폰트 이름입니다.
#   **Jetendard**  JetBrainsMono Nerd Font Mono에 Pretendard 한글 글리프를 더한 글꼴입니다. prelude.darwin.sh가 설치합니다.
rex_do client.setting.terminal.typography.font value="Jetendard" || fail "폰트를 설정하지 못했습니다."

# 터미널 폰트 크기(Terminal Font Size): 터미널 글자의 시작 크기입니다. 값은 포인트입니다.
#   **14**
rex_do client.setting.terminal.typography.size value=14 || fail "폰트 크기를 설정하지 못했습니다."

# 커서 모양(Cursor Style): 터미널 커서의 모양입니다.
#   **block**  칸 전체를 채웁니다.
#   bar        세로 막대로 그립니다.
#   underline  밑줄로 그립니다.
rex_do client.setting.terminal.cursor.style value=block || fail "커서 모양을 설정하지 못했습니다."

# 선택 시 복사(Copy on Selection): 터미널 텍스트를 선택하면 클립보드로 복사할지 정합니다.
#   **true**  선택하면 바로 복사합니다.
#   false     복사하지 않습니다.
rex_do client.setting.terminal.selection.copy_on_select value=true || fail "copy-on-select를 설정하지 못했습니다."

# Option 키(Option Key): Option 키가 Alt로 동작할지, 특수 문자를 입력할지 정합니다.
#   automatic            Rex가 자동으로 정합니다.
#   composes_characters  특수 문자를 입력합니다.
#   **sends_alt**        양쪽 Option 키가 Alt로 동작합니다.
#   left_sends_alt       왼쪽 Option 키만 Alt로 동작합니다.
#   right_sends_alt      오른쪽 Option 키만 Alt로 동작합니다.
rex_do client.setting.terminal.keyboard.option value=sends_alt || fail "Option 키를 설정하지 못했습니다."

# 테마(Light/Dark Theme): 화면 모드별 터미널 테마입니다. Ghostty와 같은 테마를 씁니다.
#   **Catppuccin Latte**  라이트 모드
#   **Catppuccin Mocha**  다크 모드
set_theme light "Catppuccin Latte"
set_theme dark "Catppuccin Mocha"

# 테마 색 입히기(Tint with Theme): 선택한 테마의 색을 인터페이스 표면에도 적용합니다.
#   **true**  적용합니다.
#   false     적용하지 않습니다.
rex_do client.setting.interface.appearance.tint value=true || fail "테마 색 입히기를 설정하지 못했습니다."

# 툴바 위치(Toolbar Layout): 툴바와 탭을 놓는 위치입니다.
#   above     pane 위에 가로로 놓습니다.
#   **left**  왼쪽에 세로로 놓습니다.
#   right     오른쪽에 세로로 놓습니다.
rex_do client.setting.interface.toolbar.layout value=left || fail "툴바 위치를 설정하지 못했습니다."

# pane 스타일(Pane Style): pane 표면과 간격의 밀도입니다.
#   comfortable  여백을 넉넉하게 둡니다.
#   **compact**  여백을 줄여 촘촘하게 둡니다.
rex_do client.setting.interface.panes.density value=compact || fail "pane 밀도를 설정하지 못했습니다."

# 애니메이션 스타일(Animation Style): pane이 이동하고 열리고 닫힐 때의 움직임입니다.
#   **snappy**  빠르게 움직입니다.
#   natural     자연스럽게 움직입니다.
#   off         애니메이션을 끕니다.
rex_do client.setting.interface.animation.style value=snappy || fail "애니메이션 스타일을 설정하지 못했습니다."

# 부드러운 스크롤(Smooth Scrolling): 터미널 기록을 스크롤하는 단위입니다.
#   **true**  픽셀 단위로 스크롤합니다.
#   false     줄 단위로 스크롤합니다.
rex_do client.setting.terminal.scrolling.smooth value=true || fail "부드러운 스크롤을 설정하지 못했습니다."

# 텍스트에 테마 팔레트 강제(Force Theme Palette for Text): 프로그램이 지정한 색의 처리 방식입니다.
#   true       RGB·확장 색을 가장 가까운 테마 색으로 바꿉니다.
#   **false**  프로그램이 지정한 색을 그대로 씁니다.
rex_do client.setting.terminal.colors.palette value=false || fail "테마 팔레트 강제를 설정하지 못했습니다."

# Display P3 색 공간(Use Display P3 Color Space): 테마와 프로그램 색을 해석하는 색 공간입니다.
#   true       Display P3로 해석합니다.
#   **false**  Display P3로 해석하지 않습니다.
rex_do client.setting.terminal.colors.display_p3 value=false || fail "Display P3를 설정하지 못했습니다."

print -- "Rex 앱 설정을 적용했습니다."

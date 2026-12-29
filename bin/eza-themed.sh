#!/bin/zsh

source "${0:A:h}/terminal-theme.zsh"

# eza는 경로 없이 비터미널 stdin을 만나면 EOF까지 경로 목록을 읽으므로 현재 디렉터리를 넘깁니다.
[[ -t 0 ]] || (( ${argv[(Ie)--stdin]} )) || exec <<< .
env -u LS_COLORS -u EZA_COLORS EZA_CONFIG_DIR="${0:A:h:h}/eza/$theme" eza "$@"

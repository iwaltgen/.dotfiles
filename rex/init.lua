-- Migrated from tmux (~/.tmux.conf), Herdr and Ghostty.

-- tmux: repeat mode stands in for `bind -r`
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+[KeyB]>ctrl+[KeyR]", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")

-- tmux
rex.bind("ctrl+[KeyB]>ctrl+[KeyA]", "pane.send_key", { key = "ctrl+b" })
rex.bind("ctrl+[KeyB]>[KeyE]", "client.tab.new")
rex.bind("ctrl+[KeyB]>[KeyR]", "client.config.reload")
rex.bind("ctrl+[KeyB]>ctrl+[KeyC]", "session.new")
rex.bind("ctrl+[KeyB]>-", "pane.split", { direction = "down" })
rex.bind("ctrl+[KeyB]>shift+-", "pane.split", { direction = "right" })
rex.bind("ctrl+[KeyB]>[KeyZ]", "pane.zoom")
rex.bind("ctrl+[KeyB]>[KeyH]", "pane.focus", { direction = "left" })
rex.bind("repeat/[KeyH]", "pane.focus", { direction = "left" })
rex.bind("ctrl+[KeyB]>[KeyJ]", "pane.focus", { direction = "down" })
rex.bind("repeat/[KeyJ]", "pane.focus", { direction = "down" })
rex.bind("ctrl+[KeyB]>[KeyK]", "pane.focus", { direction = "up" })
rex.bind("repeat/[KeyK]", "pane.focus", { direction = "up" })
rex.bind("ctrl+[KeyB]>[KeyL]", "pane.focus", { direction = "right" })
rex.bind("repeat/[KeyL]", "pane.focus", { direction = "right" })
rex.bind("ctrl+[KeyB]>shift+[KeyH]", "pane.resize", { amount = 2, direction = "left" })
rex.bind("repeat/shift+[KeyH]", "pane.resize", { amount = 2, direction = "left" })
rex.bind("ctrl+[KeyB]>shift+[KeyJ]", "pane.resize", { amount = 2, direction = "down" })
rex.bind("repeat/shift+[KeyJ]", "pane.resize", { amount = 2, direction = "down" })
rex.bind("ctrl+[KeyB]>shift+[KeyK]", "pane.resize", { amount = 2, direction = "up" })
rex.bind("repeat/shift+[KeyK]", "pane.resize", { amount = 2, direction = "up" })
rex.bind("ctrl+[KeyB]>shift+[KeyL]", "pane.resize", { amount = 2, direction = "right" })
rex.bind("repeat/shift+[KeyL]", "pane.resize", { amount = 2, direction = "right" })

-- alt+h/j/k/l: 해당 방향의 pane과 자리를 바꿉니다.
rex.bind("ctrl+[KeyB]>alt+[KeyH]", "pane.move", { direction = "left" })
rex.bind("repeat/alt+[KeyH]", "pane.move", { direction = "left" })
rex.bind("ctrl+[KeyB]>alt+[KeyJ]", "pane.move", { direction = "down" })
rex.bind("repeat/alt+[KeyJ]", "pane.move", { direction = "down" })
rex.bind("ctrl+[KeyB]>alt+[KeyK]", "pane.move", { direction = "up" })
rex.bind("repeat/alt+[KeyK]", "pane.move", { direction = "up" })
rex.bind("ctrl+[KeyB]>alt+[KeyL]", "pane.move", { direction = "right" })
rex.bind("repeat/alt+[KeyL]", "pane.move", { direction = "right" })

-- Ghostty: cmd+left/right send Home/End
rex.bind("cmd+left", "pane.send_key", { key = "home" })
rex.bind("cmd+right", "pane.send_key", { key = "end" })

-- Herdr: cmd+ctrl+g/d/e/t 팝업을 플로팅 pane으로 엽니다. 명령이 끝나면 pane도 닫힙니다.
local terminal = "com.superlogical.terminal"
-- pwd 메서드는 셸이 OSC 7을 보고해야 채워지므로 프로세스의 cwd를 씁니다.
local function current_dir()
  local p = rex.block.call(terminal, "process", {})
  return (p.foreground or p.child or {}).cwd
end

local function popup(name, title, key, command)
  rex.action {
    name  = name,
    title = title,
    run   = function()
      local _, err = rex.session.new_layer {
        bounds = { 0.025, 0.025, 0.95, 0.95 },
        layout = rex.layout.block {
          flavor  = "com.superlogical.terminal.shell",
          -- 바깥 셸은 .zshrc(fastfetch, 플러그인)가 화면에 보이지 않도록 비대화형으로 실행하고, PATH는 mise x로 잡습니다.
          -- 프로세스 종료로 닫히면 Rex가 나중에 만든 pane에 포커스를 주므로, cmd+w와 같은 닫기 요청으로 닫아 이전 포커스 pane으로 돌아갑니다.
          options = {
            command = { "zsh", "-lc", 'export LANG=en_US.UTF-8 EDITOR=nvim; "$HOME/.local/bin/mise" x -- ' .. command .. '; "$REX_BIN_DIR/rex" block close "$REX_BLOCK"' },
            shell = "none",
            cwd = current_dir(),
          },
        },
        focus  = true,
      }
      if err ~= nil then error(err, 0) end
    end,
  }
  rex.bind(key, name)
end

popup("popup_lazygit", "Lazygit Popup", "cmd+ctrl+[KeyG]", "lazygit")
popup("popup_lazydocker", "Lazydocker Popup", "cmd+ctrl+[KeyD]", "lazydocker")
popup("popup_files", "File Picker Popup", "cmd+ctrl+[KeyE]",
  [[nvim -c "lua require('snacks').picker.files { hidden = vim.fn.isdirectory('.git') == 1 }"]])
-- 대화형 셸이라 .zshrc를 읽습니다.
popup("popup_shell", "Shell Popup", "cmd+ctrl+[KeyT]", "zsh -i")

-- 팝업을 축별로 절반 크기로 줄여 한쪽으로 붙입니다. 두 축을 모두 줄이면 1/4 크기가 됩니다.
-- 같은 방향 키를 다시 누르면 그 축만 원래 크기로 돌아갑니다. 포커스된 floating layer만 바꿉니다.
local margin, span = 0.025, 0.95

-- 키를 누른 block이 있는 창의 floating layer들(뒤→앞 순서)과 그 block이 속한 floating layer를 찾습니다.
-- active_window_id는 세션 공용이라 클라이언트가 여럿이면 보고 있는 창과 다를 수 있어 ctx.block_id로 찾습니다.
local function floating_layers_of(block_id)
  local view = rex.session.view {}
  for _, w in ipairs(view.windows) do
    local floats, current, found = {}, nil, false
    for _, l in ipairs(w.layers) do
      for _, b in ipairs(l.blocks) do
        if b.block_id == block_id then
          found = true
          if l.kind == "floating" then current = l end
        end
      end
      if l.kind == "floating" then table.insert(floats, l) end
    end
    if found then return floats, current end
  end
  return {}
end

-- 축 하나의 (위치, 크기)를 "full" / "first" / "second"로 해석합니다.
local function axis_state(pos, size)
  if size > span / 2 + 0.01 then return "full" end
  return pos < 0.5 - 0.01 and "first" or "second"
end

local function axis_bounds(state)
  if state == "full" then return margin, span end
  return state == "first" and margin or margin + span / 2, span / 2
end

-- 팝업에서는 그 방향으로 팝업을 붙이고, 타일 pane에서는 그 방향의 pane으로 포커스를 옮깁니다.
local function snap_or_focus(name, title, key, direction, axis, side)
  rex.action {
    name  = name,
    title = title,
    run   = function(ctx)
      local _, l = floating_layers_of(ctx.block_id)
      if not l then
        local _, err = rex.session.focus_direction { direction = direction }
        if err ~= nil then error(err, 0) end
        return
      end
      local b = l.bounds
      local i = axis == "x" and 1 or 2
      local cur = axis_state(b[i], b[i + 2])
      b[i], b[i + 2] = axis_bounds(cur == side and "full" or side)
      local _, err = rex.session.resize_layer { layer_id = l.layer_id, bounds = b }
      if err ~= nil then error(err, 0) end
    end,
  }
  rex.bind(key, name)
end

-- cmd+ctrl+hjkl은 Karabiner Vim Mode(ctrl+hjkl → 화살표)에 가로채이고, shift+cmd+화살표는 Rex 기본 Split Pane이라 cmd+shift+hjkl을 씁니다.
snap_or_focus("snap_or_focus_left", "Popup Snap / Focus Pane Left", "cmd+shift+[KeyH]", "left", "x", "first")
snap_or_focus("snap_or_focus_right", "Popup Snap / Focus Pane Right", "cmd+shift+[KeyL]", "right", "x", "second")
snap_or_focus("snap_or_focus_up", "Popup Snap / Focus Pane Up", "cmd+shift+[KeyK]", "up", "y", "first")
snap_or_focus("snap_or_focus_down", "Popup Snap / Focus Pane Down", "cmd+shift+[KeyJ]", "down", "y", "second")

local function focus_layer(l)
  local _, err = rex.session.set_layer_state { layer_id = l.layer_id, state = "normal", focus = true }
  if err ~= nil then error(err, 0) end
end

-- 같은 창의 팝업을 순환합니다. 타일 pane에 포커스가 있으면 맨 앞 팝업으로 갑니다. 최소화된 팝업은 복원됩니다.
local function cycle(name, title, key, forward)
  rex.action {
    name  = name,
    title = title,
    run   = function(ctx)
      local floats, current = floating_layers_of(ctx.block_id)
      if #floats == 0 then return end
      if not current then return focus_layer(floats[#floats]) end
      if #floats == 1 then return end
      -- 다음: 맨 뒤 팝업을 올립니다. 포커스된 팝업이 맨 뒤에 있으면 그 위 팝업을 올립니다.
      if forward then return focus_layer(floats[floats[1] == current and 2 or 1]) end
      -- 이전: 현재 팝업을 맨 뒤로 보내고 그 아래 있던 팝업에 포커스를 줍니다.
      local _, err = rex.session.lower_layer { layer_id = current.layer_id }
      if err ~= nil then error(err, 0) end
      for i = #floats, 1, -1 do
        if floats[i].layer_id ~= current.layer_id then return focus_layer(floats[i]) end
      end
    end,
  }
  rex.bind(key, name)
end

cycle("popup_next", "Next Popup", "cmd+ctrl+[BracketRight]", true)
cycle("popup_previous", "Previous Popup", "cmd+ctrl+[BracketLeft]", false)

-- 창 제목에는 ID 끝 8자리만 보이므로, 세션·창·pane 전체 ID를 골라 클립보드에 복사합니다.
-- 우클릭 메뉴는 Lua로 확장할 수 없어 명령 팔레트 목록을 씁니다.
rex.action {
  name  = "copy_id",
  title = "Copy Session/Window/Pane ID",
  run   = function(ctx)
    local view = rex.session.view {}
    local items = { { id = view.session_id, title = "Session: " .. (view.label or ""), subtitle = view.session_id } }
    for _, w in ipairs(view.windows) do
      for _, l in ipairs(w.layers) do
        for _, b in ipairs(l.blocks) do
          if b.block_id == ctx.block_id then
            table.insert(items, { id = w.window_id, title = "Window: " .. (w.label or ""), subtitle = w.window_id })
            table.insert(items, { id = b.block_id, title = "Pane: " .. (b.label or ""), subtitle = b.block_id })
          end
        end
      end
    end
    local id = rex.ui.pick { title = "Copy ID", items = items }
    if not id then return end
    local r, err = rex.exec({ "pbcopy" }, { stdin = id })
    if not r then error(err, 0) end
  end,
}
rex.bind("ctrl+[KeyB]>[KeyI]", "copy_id")

-- srv(로컬 rex 또는 rex.server 핸들)의 모든 세션 pane을 items에 넣습니다. host가 있으면 원격 서버입니다.
-- seen에 이미 있는 block은 건너뜁니다. 원격 세션에서 실행하면 로컬 rex 목록에도 그 원격 세션이 잡히기 때문입니다.
local function collect_panes(items, srv, host, seen)
  local list, err = srv.call("session.list")
  if not list then
    if host then return end -- 응답하지 않는 호스트는 건너뜁니다.
    error(err, 0)
  end
  for _, s in ipairs(list.sessions) do
    -- 원격 세션은 attach하지 않으면 view를 409로 거부합니다.
    -- rex.server 핸들은 앱의 원격 연결을 공유하므로, 앱이 보고 있는 세션을 detach하면 그 화면이 끊깁니다. 직접 attach한 세션만 detach합니다.
    local view = srv.session.view { session_id = s.session_id }
    local attached = false
    if not view and host then
      attached = srv.call("session.attach", { session_id = s.session_id }) ~= nil
      view = srv.session.view { session_id = s.session_id }
    end
    for _, w in ipairs(view and view.windows or {}) do
      for _, l in ipairs(w.layers) do
        for _, b in ipairs(l.blocks) do
          if not seen[b.block_id] then
            seen[b.block_id] = true
            -- 사이드바와 같은 터미널 제목을 씁니다. 터미널이 아니거나 제목이 없으면 pane 라벨로 대신합니다.
            local t = srv.block.call(terminal, "title", { block_id = b.block_id, session_id = host and s.session_id or nil })
            local title = t and t.title ~= "" and t.title or b.label or ""
            local path = { s.label or "", w.label or "", b.block_id }
            if host then table.insert(path, 1, host) end
            table.insert(items, {
              id       = b.block_id,
              title    = title,
              subtitle = table.concat(path, " / "),
              detail   = l.kind == "floating" and "popup" or nil,
            })
          end
        end
      end
    end
    if attached then srv.call("session.detach", { session_id = s.session_id }) end
  end
end

-- 로컬과 등록된 원격 호스트(rex hosts)의 모든 pane(팝업 포함)을 "제목 + [호스트 /] 세션 / 창 / ID" 목록으로 보여 주고, 고른 pane의 ID를 복사합니다.
rex.action {
  name  = "list_panes",
  title = "List All Panes",
  run   = function()
    -- 원격을 먼저 모아 중복 pane에 호스트 라벨이 붙게 하고, 목록에는 로컬 pane을 위에 둡니다.
    local items, remote, seen = {}, {}, {}
    for _, host in ipairs(rex.servers()) do
      local ok, srv = pcall(rex.server, host)
      if ok and srv then collect_panes(remote, srv, host, seen) end
    end
    collect_panes(items, rex, nil, seen)
    for _, item in ipairs(remote) do table.insert(items, item) end
    local id = rex.ui.pick { title = "All Panes", items = items }
    if not id then return end
    local r, e = rex.exec({ "pbcopy" }, { stdin = id })
    if not r then error(e, 0) end
  end,
}
rex.bind("ctrl+[KeyB]>shift+[KeyI]", "list_panes")

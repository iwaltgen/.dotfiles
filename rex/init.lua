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

-- Herdr: cmd+ctrl+g/e/t 팝업을 플로팅 pane으로 엽니다. 명령이 끝나면 pane도 닫힙니다.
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
          -- .zshrc(fastfetch, 플러그인)가 화면에 보이지 않도록 비대화형으로 실행하고, PATH는 mise x로 잡습니다.
          options = {
            command = command and { "zsh", "-lc", 'export LANG=en_US.UTF-8 EDITOR=nvim; exec "$HOME/.local/bin/mise" x -- ' .. command },
            shell = command and "none",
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
popup("popup_files", "File Picker Popup", "cmd+ctrl+[KeyE]",
  [[nvim -c "lua require('snacks').picker.files { hidden = vim.fn.isdirectory('.git') == 1 }"]])
popup("popup_shell", "Shell Popup", "cmd+ctrl+[KeyT]", nil)

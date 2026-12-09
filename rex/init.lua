-- Migrated from tmux (~/.tmux.conf), Herdr and Ghostty.

-- tmux: repeat mode stands in for `bind -r`
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+b>ctrl+r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")

-- tmux
rex.bind("ctrl+b>ctrl+a", "pane.send_key", { key = "ctrl+b" })
rex.bind("ctrl+b>e", "client.tab.new")
rex.bind("ctrl+b>r", "client.config.reload")
rex.bind("ctrl+b>ctrl+c", "session.new")
rex.bind("ctrl+b>-", "pane.split", { direction = "down" })
rex.bind("ctrl+b>shift+-", "pane.split", { direction = "right" })
rex.bind("ctrl+b>z", "pane.zoom")
rex.bind("ctrl+b>h", "pane.focus", { direction = "left" })
rex.bind("repeat/h", "pane.focus", { direction = "left" })
rex.bind("ctrl+b>j", "pane.focus", { direction = "down" })
rex.bind("repeat/j", "pane.focus", { direction = "down" })
rex.bind("ctrl+b>k", "pane.focus", { direction = "up" })
rex.bind("repeat/k", "pane.focus", { direction = "up" })
rex.bind("ctrl+b>l", "pane.focus", { direction = "right" })
rex.bind("repeat/l", "pane.focus", { direction = "right" })
rex.bind("ctrl+b>shift+h", "pane.resize", { amount = 2, direction = "left" })
rex.bind("repeat/shift+h", "pane.resize", { amount = 2, direction = "left" })
rex.bind("ctrl+b>shift+j", "pane.resize", { amount = 2, direction = "down" })
rex.bind("repeat/shift+j", "pane.resize", { amount = 2, direction = "down" })
rex.bind("ctrl+b>shift+k", "pane.resize", { amount = 2, direction = "up" })
rex.bind("repeat/shift+k", "pane.resize", { amount = 2, direction = "up" })
rex.bind("ctrl+b>shift+l", "pane.resize", { amount = 2, direction = "right" })
rex.bind("repeat/shift+l", "pane.resize", { amount = 2, direction = "right" })

-- alt+h/j/k/l: 해당 방향의 pane과 자리를 바꿉니다.
rex.bind("ctrl+b>alt+h", "pane.move", { direction = "left" })
rex.bind("repeat/alt+h", "pane.move", { direction = "left" })
rex.bind("ctrl+b>alt+j", "pane.move", { direction = "down" })
rex.bind("repeat/alt+j", "pane.move", { direction = "down" })
rex.bind("ctrl+b>alt+k", "pane.move", { direction = "up" })
rex.bind("repeat/alt+k", "pane.move", { direction = "up" })
rex.bind("ctrl+b>alt+l", "pane.move", { direction = "right" })
rex.bind("repeat/alt+l", "pane.move", { direction = "right" })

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

popup("popup_lazygit", "Lazygit Popup", "cmd+ctrl+g", "lazygit")
popup("popup_files", "File Picker Popup", "cmd+ctrl+e",
  [[nvim -c "lua require('snacks').picker.files { hidden = vim.fn.isdirectory('.git') == 1 }"]])
popup("popup_shell", "Shell Popup", "cmd+ctrl+t", nil)

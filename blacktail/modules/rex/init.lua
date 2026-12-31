rex.bind("ctrl+x>ctrl+x", "pane.send_key", { key = "ctrl+x" })
rex.bind("ctrl+x>x", "pane.split", { direction = "down" })
rex.bind("ctrl+x>v", "pane.split", { direction = "right" })
rex.bind("alt+k", "pane.focus", { direction = "up" })
rex.bind("alt+h", "pane.focus", { direction = "left" })
rex.bind("alt+j", "pane.focus", { direction = "down" })
rex.bind("alt+l", "pane.focus", { direction = "right" })
rex.bind("alt+cmd+[", "pane.resize", { direction = "left" })
rex.bind("alt+cmd+]", "pane.resize", { direction = "right" })
rex.bind("shift+alt+cmd+[", "pane.resize", { direction = "up" })
rex.bind("shift+alt+cmd+]", "pane.resize", { direction = "down" })
rex.bind("cmd+k", "session.switch")
rex.bind("shift+cmd+k", "com.superlogical.terminal.clear")

rex.plugin({ name = "com.junr03.agents", module = "agents" })
require("agents.bindings")
require("agents.return").setup({ shortcut = "cmd+shift+a" })

local function tui_window(label, command)
  return {
    window_label = label,
    layout = {
      block = {
        flavor = "com.superlogical.terminal.shell",
        options = { command = command, login = true, interactive = true },
      },
    },
  }
end

rex.action({
  name = "open_tuis",
  title = "Open local TUIs",
  run = function()
    -- rex.call targets the active server, which may be remote. Use the Mac's CLI.
    local result = rex.exec({
      require("agents.settings").rex_executable,
      "--autostart=false", "api", "call", "session.create",
      rex.json.encode({
        label = "TUIs",
        initial_windows = {
          tui_window("slack", { "slack-rex" }),
          tui_window("gh", { "gh", "dash" }),
          tui_window("email", { "postal" }),
        },
      }),
    }, { timeout = 10 })
    assert(result and result.code == 0, "Could not create the local TUIs session.")
    local session = rex.json.decode(result.stdout)
    rex.client.queue("session.select", {
      session_id = session.session_id,
      window_id = session.initial_windows[1].window_id,
    })
  end,
})
rex.bind("ctrl+x>t", "open_tuis")

-- Run in a fresh process after restore, so loaded Lua matches the restored files.
if not require("lazy.core.config").plugins["blink.cmp"] then
  return
end

-- lazy.nvim schedules config errors instead of propagating them to the caller.
local util = require("lazy.core.util")
local report_error = util.error
local errors = {}
util.error = function(message)
  errors[#errors + 1] = type(message) == "table" and table.concat(message, "\n") or tostring(message)
end

local ok, err = pcall(function()
  require("lazy").load({ plugins = { "blink.cmp" } })
  local drained = false
  vim.schedule(function()
    drained = true
  end)
  assert(vim.wait(1000, function()
    return drained
  end), "Timed out checking completion configuration")
  assert(#errors == 0, table.concat(errors, "\n"))
  assert(type(require("blink.cmp").get_lsp_capabilities()) == "table", "Completion capabilities unavailable")
end)
util.error = report_error

if not ok then
  vim.api.nvim_err_writeln("Completion verification failed: " .. tostring(err))
  vim.cmd("cquit 1")
end

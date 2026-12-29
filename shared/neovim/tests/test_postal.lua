vim.o.loadplugins = true
vim.opt.rtp:prepend(arg[1])
require("lazy").setup(dofile(arg[2]), {
  install = { missing = false },
  change_detection = { enabled = false },
})

local plugin = require("lazy.core.config").plugins.postal
assert(plugin and not plugin.url, "Postal must stay outside lazy-lock.json")
assert(vim.fn.system({ "postal", "--version" }) == "postal " .. require("postal.version") .. "\n")

-- Postal sets this when it opens a draft for editing.
vim.env.POSTAL_SEND_STATUS = "42"
vim.cmd.edit(vim.env.HOME .. "/postal/drafts/test.eml")
assert(vim.fn.exists(":PostalSend") == 2)

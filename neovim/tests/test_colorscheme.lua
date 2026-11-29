local schemes = vim.fn.getcompletion("ember", "color")
assert(vim.tbl_contains(schemes, "ember-hollow"), "Ember Hollow is not available")

vim.cmd.colorscheme("ember-hollow")
assert(vim.g.colors_name == "ember-hollow")

local normal = vim.api.nvim_get_hl(0, { name = "Normal" })
assert(normal.bg == 0x171210 and normal.fg == 0xe0cfc4)
assert(vim.g.terminal_color_1 == "#e06c4f")
assert(vim.g.terminal_color_15 == "#f3e8e0")

vim.cmd.colorscheme("habamax")
assert(vim.g.colors_name == "habamax")
vim.cmd.colorscheme("ember-hollow")
assert(vim.g.colors_name == "ember-hollow")

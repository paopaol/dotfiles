vim.bo.shiftwidth = 2
vim.opt_local.tabstop = 2
vim.bo.expandtab = true

vim.treesitter.start()

local utils = require("base.utils")

require("which-key").add({
  { "<localleader>,", utils.format_buffer, desc = "formatting", buffer = true },
  { "<localleader>r", utils.command("luafile %"), desc = "run current file", buffer = true },
})

vim.api.nvim_create_autocmd("TextYankPost", {
  desc = "复制后高亮显示内容",
  group = vim.api.nvim_create_augroup("highlight-yank-group", { clear = true }),
  callback = function()
    vim.hl.hl_op({
      higroup = "IncSearch",
      timeout = 200,
    })
  end,
})

vim.api.nvim_create_autocmd({ "BufRead", "BufNewFile" }, {
  pattern = "*.gitlab-ci*.{yml,yaml}",
  callback = function()
    vim.bo.filetype = "yaml.gitlab"
  end,
})

vim.api.nvim_create_autocmd("TermOpen", {
  group = vim.api.nvim_create_augroup("toggleterm-group", { clear = true }),
  pattern = "term://*",
  callback = function(args)
    local buf = args.buf
    local opts = { buffer = buf }

    vim.keymap.set("n", "<A-h>", [[]], opts)
    vim.keymap.set("n", "<A-j>", [[]], opts)
    vim.keymap.set("n", "<A-k>", [[]], opts)
    vim.keymap.set("n", "<A-l>", [[]], opts)
    vim.keymap.set("t", "<C-j>", [[<Down>]], opts)
    vim.keymap.set("t", "<C-k>", [[<Up>]], opts)
    vim.keymap.set("n", "<C-o>", [[]], opts)
    vim.keymap.set("n", "<C-i>", [[]], opts)
  end,
})

-- 超大文件（>10000 行）关闭语法高亮，避免打开和滚动时卡顿
local big_file = function(bufnr)
  return vim.api.nvim_buf_line_count(bufnr) > 10000
end

-- treesitter 高亮由 after/ftplugin/*.lua 启动，且 ftplugin 先于本 autocmd 执行，故此处直接关掉
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("big-file-highlight-group", { clear = true }),
  callback = function(args)
    if big_file(args.buf) then
      vim.treesitter.stop(args.buf)
    end
  end,
})

-- nvim-bufferline.lua 没有监听 BufDelete：批量删除 buffer 后 tabline 保持旧内容，
-- 直到下一次输入才刷新（:redraw 刷不动它，必须 :redrawtabline）。合并成一次延迟刷新。
local tabline_refresh_pending = false
vim.api.nvim_create_autocmd({ "BufDelete", "BufWipeout" }, {
  group = vim.api.nvim_create_augroup("bufferline-refresh-group", { clear = true }),
  callback = function()
    if tabline_refresh_pending then
      return
    end
    tabline_refresh_pending = true
    vim.schedule(function()
      tabline_refresh_pending = false
      vim.cmd("redrawtabline")
    end)
  end,
})

vim.api.nvim_create_autocmd("User", {
  pattern = "visual_multi_exit",
  callback = function()
    vim.keymap.set("i", "<CR>", function()
      local cmp = require("blink.cmp")
      if cmp.is_visible() then
        cmp.select_and_accept()
        return ""
      else
        return vim.api.nvim_replace_termcodes("<CR>", true, false, true)
      end
    end, { expr = true, silent = true })
  end,
})

vim.api.nvim_create_autocmd("User", {
  pattern = "TSUpdate",
  callback = function()
    require("nvim-treesitter.parsers").fbs = {
      install_info = {
        url = "https://github.com/smpanaro/tree-sitter-flatbuffers",
        branch = "main",
        queries = "queries", -- 同步仓库中的高亮规则文件夹
      },
    }
  end,
})

-- K：clice 的 hover 卡片较长（完整成员列表，Size/Alignment 在末尾），
-- Neovim 默认把浮窗高度限制在光标上下的可用空间，末尾内容会被截断、需要翻页。
-- 这里在 hover 浮窗出现后把它放大到接近整屏并保持贴近光标；内容本来放得下时不动。
local function big_hover()
  vim.lsp.buf.hover({ max_width = math.min(160, vim.o.columns - 4) })
end

vim.api.nvim_create_autocmd("WinNew", {
  group = vim.api.nvim_create_augroup("big-hover-resize-group", { clear = true }),
  callback = function()
    vim.schedule(function()
      local win
      for _, w in ipairs(vim.api.nvim_list_wins()) do
        if vim.w[w]["textDocument/hover"] then
          win = w
          break
        end
      end
      if not win then
        return
      end

      local cfg = vim.api.nvim_win_get_config(win)
      local needed = vim.api.nvim_win_text_height(win, {}).all
      if needed <= cfg.height then
        return
      end

      local border = (cfg.border and cfg.border ~= "none" and cfg.border ~= "") and 2 or 0
      local height = math.min(needed, vim.o.lines - 2 - border)
      local srow = vim.fn.screenrow()
      local top = (vim.o.lines - srow >= height + 1) and srow or (srow - 1 - height)
      top = math.max(0, math.min(top, vim.o.lines - height - 1 - border))
      local scol = vim.fn.screencol()
      local left = math.max(0, math.min(scol - 1, vim.o.columns - cfg.width - 1 - border))

      vim.api.nvim_win_set_config(
        win,
        vim.tbl_extend("force", cfg, {
          relative = "editor",
          anchor = "NW",
          row = top,
          col = left,
          height = height,
        })
      )
    end)
  end,
})

vim.api.nvim_create_autocmd("LspAttach", {
  group = vim.api.nvim_create_augroup("big-hover-keymap-group", { clear = true }),
  callback = function(args)
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if client and client:supports_method("textDocument/hover") then
      vim.keymap.set("n", "K", big_hover, { buffer = args.buf, desc = "LSP hover（大窗口）" })
    end
  end,
})

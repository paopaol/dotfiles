--- 在 vsplit 中用 Neogit 自己的 diff 渲染器打开单个文件的 diff。
--- 只依赖 Neogit 内部模块，不改 fork 源码；上游重构这些模块时需跟着调整。
---@param item table status buffer 光标下的文件条目（item.diff 是懒加载的）
local function open_diff_vsplit(item)
  local diff = item.diff -- 懒加载：第一次访问时才执行 git diff
  if not diff then
    return
  end

  local config = require("neogit.config")
  local Buffer = require("neogit.lib.buffer")
  local DiffView = require("neogit.buffers.diff.ui").DiffView

  local additions = (diff.stats and diff.stats.additions) or 0
  local deletions = (diff.stats and diff.stats.deletions) or 0
  -- untracked 文件的 raw_stats 为空，Neogit 解析出来就是 0/0，此时省略统计行
  local has_stats = additions + deletions > 0
  local summary = has_stats and ("1 file changed, %d insertions(+), %d deletions(-)"):format(additions, deletions)
    or "1 file changed"
  local files = has_stats
      and {
        {
          path = item.name,
          changes = tostring(additions + deletions),
          insertions = ("+"):rep(additions),
          deletions = ("-"):rep(deletions),
        },
      }
    or {}

  local buffer
  buffer = Buffer.create({
    name = "NeogitDiffView",
    filetype = "NeogitDiffView",
    kind = "vsplit",
    status_column = not config.values.disable_signs and "" or nil,
    context_highlight = not config.values.disable_context_highlighting,
    mappings = {
      n = {
        ["<tab>"] = function()
          pcall(vim.cmd, "normal! za")
        end,
        ["q"] = function()
          buffer:close()
        end,
      },
    },
    render = function()
      return DiffView(item.name, { summary = summary, files = files }, { diff })
    end,
    after = function()
      vim.cmd("normal! zR")
    end,
  })
end

return {
  {
    "NeogitOrg/neogit",
    -- 本地性能分支；删除下一行即回到上游版本
    dir = "/home/jz/workspace/jz/neogit",
    event = "VeryLazy",
    -- 只留必需依赖：diffview/asyncrun 是可选集成，
    -- 声明成依赖会让 lazy 在打开 neogit 时连带加载它们（实测多 ~30-50ms）
    dependencies = { "nvim-lua/plenary.nvim" },
    cmd = "Neogit",
    opts = {
      disable_signs = false,
      disable_hint = false,
      disable_context_highlighting = false,
      disable_commit_confirmation = false,
      auto_refresh = false,
      disable_builtin_notifications = false,
      use_magit_keybindings = false,
      commit_popup = {
        kind = "split",
      },
      kind = "tab",
      -- <tab> 不再展开 inline diff，而是在 vsplit 里打开该文件的 diff
      mappings = {
        status = {
          ["<tab>"] = function()
            local status = require("neogit").status
            local instance = status.instance(vim.fn.getcwd(0)) or status.instance()
            local ui = instance and instance.buffer and instance.buffer.ui
            local item = ui and ui:get_item_under_cursor()

            if item and item.diff then
              open_diff_vsplit(item)
            elseif instance then
              -- 非文件行保留原来的折叠行为
              require("neogit.buffers.status.actions").n_toggle(instance)()
            end
          end,
        },
      },
      signs = {
        section = { ">", "v" },
        item = { ">", "v" },
        hunk = { "", "" },
      },
      integrations = {
        diffview = false,
      },
      section = {
        untracked = {
          folded = true,
        },
        unstaged = {
          folded = true,
        },
        staged = {
          folded = true,
        },
        stashes = {
          folded = true,
        },
        unpulled = {
          folded = true,
        },
        unmerged = {
          folded = true,
        },
        recent = {
          folded = true,
        },
      },
    },
    config = function(_, opts)
      require("neogit").setup(opts)
    end,
  },
}

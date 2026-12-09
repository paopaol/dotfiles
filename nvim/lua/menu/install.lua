return {
  { "nanotee/zoxide.vim", event = "VeryLazy" },

  {
    "folke/snacks.nvim",
    -- snacks 官方要求：不能懒加载（VeryLazy 会在 VimEnter 之后 setup），且 priority 要高
    lazy = false,
    priority = 1000,
    opts = require("menu.setup.snacks"),
    config = function(_, opts)
      require("snacks").setup(opts)
      -- 终端是 Windows 侧的 Rio，读不了 WSL 的 /mnt 路径，且没有实现 kitty 的
      -- Unicode placeholder：强制图片数据直传（remote），并用直接 placement 渲染。
      local terminal = require("snacks.image.terminal")
      for _, env in ipairs(terminal.envs()) do
        if env.name == "kitty" then
          env.remote = true
          env.placeholders = false
        end
      end
      terminal._env = nil
    end,
  },

  {
    "JonLD/snacks-file-browser.nvim",
    event = "VeryLazy",
    dependencies = { "folke/snacks.nvim" },
    -- C-w 回上级/删词在 menu/setup/snacks.lua 里注入，详见 setup_file_browser
    opts = {
      keymaps = { enter = "<Tab>" },
    },
  },
}

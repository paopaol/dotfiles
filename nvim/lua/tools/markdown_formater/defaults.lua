local M = {}
local lang_conf = {}

lang_conf["markdown"] = { "```", "```" }
lang_conf["vimwiki"] = { "{{{", "}}}" }
lang_conf["norg"] = { "@code", "@end" }
lang_conf["org"] = { "#+BEGIN_SRC", "#+END_SRC" }
lang_conf["markdown.pandoc"] = { "```", "```" }

M.lang_conf = lang_conf

-- 调用 usercmd.lua 里按行范围定义的格式化命令
local function format_command(name)
  return function(opts)
    vim.cmd(("%d,%d%s"):format(opts.line1, opts.line2, name))
  end
end

M.format_options = {
  c = {
    format = format_command("ClangFormatRegion"),
    language_code = "c",
  },
  cpp = {
    format = format_command("ClangFormatRegion"),
    language_code = "cpp",
  },
  json = {
    format = format_command("JsonFormatRegion"),
    language_code = "json",
  },
  xml = {
    format = format_command("XmlFormatRegion"),
    language_code = "xml",
  },
}

return M

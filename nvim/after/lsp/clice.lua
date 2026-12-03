-- https://github.com/clice-io/clice
---@param client vim.lsp.Client
---@param bufnr integer
---@param method string
---@param params table
---@param on_result fun(result: any)
local function request(client, bufnr, method, params, on_result)
  local sent = client:request(method, params, function(err, result)
    if err then
      vim.notify(("%s: %s"):format(method, err.message), vim.log.levels.ERROR)
    else
      on_result(result)
    end
  end, bufnr)
  if not sent then
    vim.notify(("%s: clice is not running"):format(method), vim.log.levels.ERROR)
  end
end

---@param client vim.lsp.Client
---@param bufnr integer
---@param on_contexts fun(contexts: table[], epoch: integer)
local function query_contexts(client, bufnr, on_contexts)
  local uri = vim.uri_from_bufnr(bufnr)
  local contexts, epoch = {}, nil
  local function fetch()
    request(client, bufnr, "clice/queryContext", { uri = uri, offset = #contexts }, function(page)
      if epoch and page.epoch ~= epoch then
        contexts, epoch = {}, nil
        return fetch()
      end
      epoch = page.epoch
      vim.list_extend(contexts, page.contexts)

      if #page.contexts > 0 and #contexts < page.total then
        fetch()
      else
        on_contexts(contexts, epoch)
      end
    end)
  end
  fetch()
end

---@param client vim.lsp.Client
---@param bufnr integer
local function show_context(client, bufnr)
  request(client, bufnr, "clice/currentContext", { uri = vim.uri_from_bufnr(bufnr) }, function(current)
    local context = current.context
    if context == nil or context == vim.NIL then
      return vim.notify("clice: no compilation context for this file")
    end
    local chosen = current.automatic and "picked automatically" or "chosen"
    vim.notify(("clice: %s, %s (%s)"):format(context.label, context.description, chosen))
  end)
end

---@param client vim.lsp.Client
---@param bufnr integer
local function reset_context(client, bufnr)
  request(client, bufnr, "clice/resetContext", { uri = vim.uri_from_bufnr(bufnr) }, function() end)
end

---@param client vim.lsp.Client
---@param bufnr integer
local function switch_context(client, bufnr)
  local uri = vim.uri_from_bufnr(bufnr)
  query_contexts(client, bufnr, function(contexts, epoch)
    request(client, bufnr, "clice/currentContext", { uri = uri }, function(current)
      if current.epoch ~= epoch then
        return switch_context(client, bufnr)
      elseif #contexts == 0 then
        return vim.notify("clice: no compilation contexts for this file")
      end
      local active = current.context ~= vim.NIL and current.context or {}
      if not current.automatic then
        table.insert(contexts, 1, { automatic = true })
      end
      vim.ui.select(contexts, {
        prompt = "Compilation context",
        format_item = function(item)
          if item.automatic then
            return "Automatic"
          end
          local same = item.uri == active.uri
            and item.occurrence == active.occurrence
            and item.commandHash == active.commandHash
          return ("%s  %s%s"):format(item.label, item.description, same and " (in use)" or "")
        end,
      }, function(choice)
        if not choice then
          return
        elseif choice.automatic then
          return reset_context(client, bufnr)
        end
        request(client, bufnr, "clice/switchContext", {
          uri = uri,

          contextUri = choice.uri,
          occurrence = choice.occurrence,
          commandHash = choice.commandHash,
          epoch = epoch,
        }, function(result)
          if result.stale then
            vim.notify("clice: the contexts changed meanwhile, pick again", vim.log.levels.WARN)
          elseif not result.success then
            vim.notify("clice: failed to switch the compilation context", vim.log.levels.WARN)
          end
        end)
      end)
    end)
  end)
end

---@param client vim.lsp.Client
---@param bufnr integer
local function switch_configuration(client, bufnr)
  local uri = vim.uri_from_bufnr(bufnr)
  request(client, bufnr, "clice/listConfigurations", { uri = uri }, function(list)
    if #list.configurations == 0 then
      return vim.notify("clice: the rules declare no build configurations")
    end
    vim.ui.select(list.configurations, {
      prompt = "Build configuration",
      format_item = function(name)
        local notes = {}
        if name == list.active then
          table.insert(notes, "active")
        elseif name == list.selected then
          table.insert(notes, "selected for the next start")
        end
        if name == list.defaultConfiguration then
          table.insert(notes, "default")
        end
        return #notes == 0 and name or ("%s (%s)"):format(name, table.concat(notes, ", "))
      end,
    }, function(name)
      if not name then
        return
      end
      request(client, bufnr, "clice/switchConfiguration", { name = name, uri = uri }, function(result)
        if not result.success then
          vim.notify("clice: failed to switch the build configuration", vim.log.levels.WARN)
        elseif name ~= list.active then
          vim.notify(("clice: %s applies once clice restarts"):format(name))
        end
      end)
    end)
  end)
end

---@param client vim.lsp.Client
---@param bufnr integer
local function switch_source_header(client, bufnr)
  request(client, bufnr, "clice/counterparts", { uri = vim.uri_from_bufnr(bufnr) }, function(result)
    local function open(uri)
      vim.cmd.edit(vim.fn.fnameescape(vim.uri_to_fname(uri)))
    end
    if result.preferred and result.preferred ~= vim.NIL then
      return open(result.preferred)
    elseif #result.candidates == 0 then
      return vim.notify("clice: no counterpart of this file found")
    end

    vim.ui.select(result.candidates, {
      prompt = "File to open",
      format_item = function(candidate)
        local name = vim.fn.fnamemodify(vim.uri_to_fname(candidate.uri), ":~:.")
        return ("%s  (%s)"):format(name, table.concat(candidate.reasons, ", "))
      end,
    }, function(choice)
      if choice then
        open(choice.uri)
      end
    end)
  end)
end

---@type vim.lsp.Config
return {
  -- taskset 绑 0、1 核，worker 子进程继承亲和性，CPU 上限 2 核
  -- Windows 没有 taskset（clice 本身也不在 Windows 启用）
  cmd = vim.fn.has("win32") == 1 and { "clice", "serve" } or { "taskset", "-c", "0,1", "clice", "serve" },
  filetypes = { "c", "cpp", "cuda" },

  root_markers = { ".projectile" },

  workspace_required = true,

  init_options = {
    cache_dir = "build/.clice",
    cache = {
      pch_size = "1G",
      pcm_size = "1G",
    },
    diagnostics = {
      -- bugprone-* 中有编辑器内太慢的 check（如 bugprone-signed-bitwise），
      -- clice 默认跳过但每次提示，显式关掉，全量检查交给 clice lint / CI
      slow_clang_tidy_checks = false,
    },
    code_completion = {
      bundle_overloads = false,
    },
    workers = {
      foreground = 2,
      background = 1,
      max = 2,
      background_delay_ms = 8000,
    },
    rules = {
      { compile_commands = { "build" }, readonly = "auto" },
    },
  },
  on_attach = function(client, bufnr)
    vim.lsp.semantic_tokens.enable(false, { bufnr = bufnr })
    if vim.api.nvim_buf_line_count(bufnr) > 5000 then
      vim.diagnostic.enable(false, { bufnr = bufnr })
      vim.notify("文件超过 5000 行，已禁用 LSP 语义高亮以提升性能", vim.log.levels.WARN)
    end

    vim.api.nvim_buf_create_user_command(bufnr, "LspCliceShowContext", function()
      show_context(client, bufnr)
    end, { desc = "Show the compilation context in use" })
    vim.api.nvim_buf_create_user_command(bufnr, "LspCliceSwitchContext", function()
      switch_context(client, bufnr)
    end, { desc = "Switch the compilation context" })
    vim.api.nvim_buf_create_user_command(bufnr, "LspCliceResetContext", function()
      reset_context(client, bufnr)
    end, { desc = "Use the automatic compilation context" })
    vim.api.nvim_buf_create_user_command(bufnr, "LspCliceSwitchConfiguration", function()
      switch_configuration(client, bufnr)
    end, { desc = "Switch the build configuration" })
    vim.api.nvim_buf_create_user_command(bufnr, "LspCliceRefactor", function(command)
      vim.lsp.buf.code_action({ context = { only = { command.args } }, apply = true })
    end, {
      nargs = 1,
      complete = function(lead)
        return vim.tbl_filter(function(kind)
          return vim.startswith(kind, "refactor.") and vim.startswith(kind, lead)
        end, client.server_capabilities.codeActionProvider.codeActionKinds)
      end,
      desc = "Apply the refactoring of a code action kind",
    })
    vim.api.nvim_buf_create_user_command(bufnr, "ClangdSwitchSourceHeader", function()
      switch_source_header(client, bufnr)
    end, { desc = "Switch between source and header" })
  end,
}

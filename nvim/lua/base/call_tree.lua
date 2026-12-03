-- 调用关系树：递归取 LSP callHierarchy，用 snacks picker 的树形条目展示。
-- snacks 自带的 lsp_incoming_calls / lsp_outgoing_calls 只取一层，长调用链看不出层次。

local MAX_DEPTH = 4
local MAX_ITEMS = 500
local TIMEOUT_MS = 3000
local BUDGET_MS = 10000

local METHODS = {
  incoming = "callHierarchy/incomingCalls",
  outgoing = "callHierarchy/outgoingCalls",
}

local function kind_name(kind)
  for name, value in pairs(vim.lsp.protocol.SymbolKind) do
    if value == kind then
      return name
    end
  end
  return "Unknown"
end

-- buf_request_all 的回调是异步的，这里同步等结果。callHierarchy 每个节点单独
-- 请求，串行最省事，也不会打乱树里父先于子的顺序。
local function request(bufnr, method, params)
  local items, done = {}, false
  vim.lsp.buf_request_all(bufnr, method, params, function(results)
    done = true
    for _, result in pairs(results) do
      if not result.err and result.result then
        vim.list_extend(items, result.result)
      end
    end
  end)
  vim.wait(TIMEOUT_MS, function()
    return done
  end, 5)
  return items
end

local function key_of(node)
  local range = node.selectionRange or node.range
  return ("%s:%d:%d"):format(node.uri, range.start.line, range.start.character)
end

local function entry(node, parent)
  local range = node.selectionRange or node.range
  return {
    name = node.name,
    kind = kind_name(node.kind),
    file = vim.uri_to_fname(node.uri),
    pos = { range.start.line + 1, range.start.character + 1 },
    end_pos = { range["end"].line + 1, range["end"].character + 1 },
    parent = parent,
    tree = true,
    last = false,
  }
end

---@param direction "incoming"|"outgoing"
---@return snacks.picker.finder.Item[]
local function build(direction, bufnr, win)
  local method = "textDocument/prepareCallHierarchy"
  local client = vim.lsp.get_clients({ bufnr = bufnr, method = method })[1]
  if not client then
    vim.notify("call hierarchy: no LSP client supports it", vim.log.levels.WARN)
    return {}
  end
  -- 不支持该方向时先退出，免得每个节点都等一次超时
  if not vim.lsp.get_clients({ bufnr = bufnr, method = METHODS[direction] })[1] then
    vim.notify("call hierarchy: " .. direction .. " calls are not supported", vim.log.levels.WARN)
    return {}
  end

  local roots = request(bufnr, method, vim.lsp.util.make_position_params(win, client.offset_encoding))
  if #roots == 0 then
    vim.notify("call hierarchy: no symbol under the cursor", vim.log.levels.WARN)
    return {}
  end

  local out, seen = {}, {}
  local deadline = vim.uv.now() + BUDGET_MS

  local function walk(node, parent, depth)
    local item = entry(node, parent)
    out[#out + 1] = item
    local key = key_of(node)
    -- 一个函数只展开一次：递归调用会再次出现，但不再往下走
    if seen[key] or depth >= MAX_DEPTH or vim.uv.now() > deadline then
      return item
    end
    seen[key] = true

    local calls = request(bufnr, METHODS[direction], { item = node })
    local children, child_keys = {}, {}
    for _, call in ipairs(calls) do
      local child = direction == "incoming" and call.from or call.to
      if child then
        local child_key = key_of(child)
        -- 同一个调用者从多处调用只出现一次，省得树被重复节点撑开
        if not child_keys[child_key] then
          child_keys[child_key] = true
          children[#children + 1] = child
        end
      end
    end

    local last
    for _, child in ipairs(children) do
      if #out >= MAX_ITEMS or vim.uv.now() > deadline then
        break
      end
      last = walk(child, item, depth + 1)
    end
    if last then
      last.last = true
    end
    return item
  end

  walk(roots[1], nil, 0)
  return out
end

local function format(item, picker)
  local ret = vim.list_extend({}, require("snacks.picker.format").lsp_symbol(item, picker))
  if item.file then
    ret[#ret + 1] = { "  " .. vim.fn.fnamemodify(item.file, ":.") .. ":" .. item.pos[1], "Comment" }
  end
  return ret
end

---@param direction "incoming"|"outgoing"
return function(direction)
  direction = METHODS[direction] and direction or "incoming"
  return require("snacks").picker.pick({
    title = direction == "incoming" and "Callers" or "Callees",
    finder = function(_, ctx)
      return build(direction, ctx.filter.current_buf, ctx.filter.current_win)
    end,
    format = format,
    tree = true,
    sort = false,
  })
end

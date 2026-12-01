---@class Navigate
---@field opts navigate.opts
local Navigate = {}
Navigate.__index = Navigate

function Navigate.supported_languages()
  return "python"
end

---@param opts navigate.opts
function Navigate:new(opts)
  local instance = setmetatable({}, self)
  --- TODO: let's remove keymaps out
  --- instance should know about those
  instance.opts = opts
  return instance
end

---@class navigate.Captures
---@field capture_name string
---@field type string
---@field range table
---@field text string

local queries = {
  class = "(class_definition name: (identifier) @class.name)",
  class_match =
  "(class_definition name: (identifier) @class.name body: (block [ (function_definition name: (identifier) @method.name) @method (decorated_definition definition: (function_definition name: (identifier) @method.name) @method) ])) @class",
  func = "(function_definition name: (identifier) @function.name)",
  method = "(class_definition body: (block (function_definition name: (identifier) @method.name)))"
}

function Navigate:get_coordinates()
  local center_c = vim.o.columns / 2
  local center_r = vim.o.lines / 2
  local x_col = center_c - (50 / 2)
  local y_row = center_r - (50 / 2)
  return x_col, y_row
end

---@param bufnr integer
---@param win_id integer
function Navigate:setup_window_keymap(bufnr, win_id)
  vim.keymap.set("n", "q", function()
    if vim.api.nvim_win_is_valid(win_id) then
      vim.api.nvim_win_close(win_id, true)
    end
  end, { buf = bufnr, nowait = true, desc = "Close navigate window" })
end

---@return integer
---@return integer
function Navigate:create_window_and_buffer(symbol)
  local col, row = self:get_coordinates()
  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.bo[bufnr].bufhidden = "wipe"

  local title = self.opts.window_config.title[2][1] .. symbol
  local opts = vim.tbl_extend("force", self.opts.window_config, { col = col, row = row, title = title })
  local win_id = vim.api.nvim_open_win(bufnr, true, opts)
  self:setup_window_keymap(bufnr, win_id)
  return bufnr, win_id
end

---@param symbol string
---@return navigate.Captures[]|nil
function Navigate:get_symbols(symbol)
  local parser = vim.treesitter.get_parser(0, nil, { error = false })
  if not parser then
    print('no parser created')
    return
  end
  -- ---@type navigate.Captures
  -- local captures = {}
  -- local qs = queries[symbol]
  -- local query = vim.treesitter.query.parse(parser:lang(), qs)
  -- for id, node in query:iter_captures(root, 0) do
  -- local p1, p2, p3, p4 = node:range()
  -- local pos_info = {
  -- p1 = p1,
  -- p2 = p2,
  -- p3 = p3,
  -- p4 = p4
  -- }
  -- local capture_info = {
  -- capture_name = query.captures[id],
  -- type = node:type(),
  -- range = pos_info,
  -- text = vim.treesitter.get_node_text(node, 0),
  -- }
  -- table.insert(captures, capture_info)
  -- end

  local tree = parser:parse()[1]
  local root = tree:root()
  local qs = queries[symbol]
  local query = vim.treesitter.query.parse(parser:lang(), qs)
  local match_result = {}
  for index, match in query:iter_matches(root, 0) do
    local entry = {}
    local methods = {}
    for capture_id, nodes in pairs(match) do
      -- local node = nodes[1]
      -- entry[query.captures[capture_id]] = {
      -- text = vim.treesitter.get_node_text(node, 0),
      -- range = { node:range() },
      -- type = node:type()
      -- }
      -- P(query.captures[capture_id])
      entry[query.captures[capture_id]] = nodes[1]
    end
    -- P(entry)
    local class_node = entry["class"]
    -- P(vim.treesitter.get_node_text(class, 0))
    -- P(class:range())
    local class_name_node = entry["class.name"]
    -- P(vim.treesitter.get_node_text(class_name, 0))
    -- P(class_name:range())
    local method_node = entry["method"]
    -- P(vim.treesitter.get_node_text(method, 0))
    -- P(method:range())
    local method_name_node = entry["method.name"]
    -- P(vim.treesitter.get_node_text(method_name, 0))
    -- P(method_name:range())
    local key = class_node:id()
    -- P(key)
    -- table.insert(match_result, entry)
    -- local item =
    -- table.insert(methods, vim.treesitter.get_node_text(nodes[1], 0))
    -- match_result[key] = vim.treesitter.get_node_text(class_name, 0)
    local klass = match_result[key]
    if klass == nil then
      local start_r, start_c, end_r, end_c = class_node:range()
      local pos_info = {
        start_row = start_r,
        start_col = start_c,
        end_row = end_r,
        end_col = end_c
      }
      match_result[key] = {
        class_name = vim.treesitter.get_node_text(class_name_node, 0),
        pos = pos_info,
        methods = {}
      }
      klass = match_result[key]
    end
    local method_name = vim.treesitter.get_node_text(method_name_node, 0)
    local start_r, start_c, end_r, end_c = method_name_node:range()
    local pos_info = {
      start_row = start_r,
      start_col = start_c,
      end_row = end_r,
      end_col = end_c
    }
    klass['methods'][method_name] = pos_info
  end
  -- self:describe(match_result)
  P(match_result)
  return match_result
end

function Navigate:describe(t, indent)
  indent = indent or ""
  for k, v in pairs(t) do
    if type(v) == "table" then
      print(indent .. tostring(k) .. ": table (" .. vim.tbl_count(v) .. " entries)")
      self:describe(v, indent .. "  ")
    else
      print(indent .. tostring(k) .. ": " .. type(v))
    end
  end
end

---@param fn string
---@param objects navigate.Captures[]
function Navigate:get_quickfix_list(fn, objects)
  local qf_l = vim.tbl_map(function(item)
    return { filename = fn, lnum = item.range.p1 + 1, col = item.range.p2 + 1, text = item.text }
  end, objects)
  return qf_l
end

---@return string # buffer name
function Navigate:get_filename()
  local current_bufrn = vim.api.nvim_get_current_buf()
  local fn = vim.api.nvim_buf_get_name(current_bufrn)
  return fn
end

---@param symbol_type string
function Navigate:navigate_symbols(symbol_type)
  local fn = self:get_filename()
  local symbols = self:get_symbols(symbol_type)
  if true then
    return
  end
  if symbols then
    local bufnr, win_id = self:create_window_and_buffer(symbol_type)
    local lines = vim.tbl_map(function(item)
      return string.format("%s: %d %d", item.text, item.range.p1, item.range.p2)
    end, symbols)
    local qf_l = self:get_quickfix_list(fn, symbols)
    vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
    vim.keymap.set("n", "<C-q>", function()
      vim.fn.setqflist({}, " ", { title = "Navigate results", items = qf_l })
      vim.api.nvim_win_close(win_id, true)
      vim.cmd.copen()
    end, { buffer = bufnr, desc = "Send all to quickfix" })
  end
end

return Navigate

local renderer = require("navigate.renderer")

---@class Navigate
---@field opts navigate.opts
---@field renderer Renderer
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
  instance.renderer = renderer:new()
  return instance
end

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

---@param symbol string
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
---@return navigate.ClassCapture[]|nil
function Navigate:get_symbols(symbol)
  local parser = vim.treesitter.get_parser(0, nil, { error = false })
  if not parser then
    print('no parser created')
    return
  end
  local tree = parser:parse()[1]
  local root = tree:root()
  local qs = queries[symbol]
  local query = vim.treesitter.query.parse(parser:lang(), qs)
  local match_result = {}
  local class_idx = 0
  local current_class_id = ""
  for _, match in query:iter_matches(root, 0) do
    local entry = {}
    for capture_id, nodes in pairs(match) do
      entry[query.captures[capture_id]] = nodes[1]
    end
    local class_node = entry["class"]
    local class_name_node = entry["class.name"]
    local class_name = vim.treesitter.get_node_text(class_name_node, 0)
    local class_id = class_node:id()
    -- let's see what's in there
    -- local method_node = entry["method"]
    local method_name_node = entry["method.name"]
    if class_id ~= current_class_id then
      current_class_id = class_id
      class_idx = class_idx + 1
      local start_r, start_c, end_r, end_c = class_node:range()
      match_result[class_idx] = {
        name = class_name,
        start_row = start_r,
        start_col = start_c,
        end_row = end_r,
        end_col = end_c,
        methods = {}
      }
    end
    local method_name = vim.treesitter.get_node_text(method_name_node, 0)
    local start_r, start_c, end_r, end_c = method_name_node:range()
    local method_info = {
      name = method_name,
      start_row = start_r,
      start_col = start_c,
      end_row = end_r,
      end_col = end_c
    }
    table.insert(match_result[class_idx]['methods'], method_info)
  end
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


---@param fn string
---@param capture navigate.ClassCapture|navigate.MethodCapture
---@return vim.quickfix.entry
function Navigate:to_qf(fn, capture)
  local qf_item = {
    filename = fn,
    lnum = capture.start_row + 1,
    col = capture.start_col + 1,
    text = capture.name
  }
  return qf_item
end

---@param bufnr integer
---@param symbols navigate.ClassCapture[]
---@return vim.quickfix.entry[]
function Navigate:render_and_collect(bufnr, symbols, fn)
  local qf_table = {}
  for class_idx, class_capture in ipairs(symbols) do
    self.renderer:render_class(bufnr, class_idx, class_capture)
    local qf_item = self:to_qf(fn, class_capture)
    table.insert(qf_table, qf_item)
    local len_methods = #class_capture.methods
    for method_idx, method_capture in ipairs(class_capture.methods) do
      self.renderer:render_method(bufnr, method_idx, len_methods, method_capture)
      qf_item = self:to_qf(fn, method_capture)
      table.insert(qf_table, qf_item)
    end
  end
  self.renderer:reset()
  return qf_table
end

---@param symbol_type string
function Navigate:navigate_symbols(symbol_type)
  local symbols = self:get_symbols(symbol_type)
  if symbols then
    local fn = self:get_filename()
    local bufnr, win_id = self:create_window_and_buffer(symbol_type)
    local qf_text = self:render_and_collect(bufnr, symbols, fn)
    vim.keymap.set("n", "<C-q>", function()
      vim.fn.setqflist({}, " ", { title = "Navigate results", items = qf_text })
      vim.api.nvim_win_close(win_id, true)
      vim.cmd.copen()
    end, { buffer = bufnr, desc = "Send all to quickfix" })
  end
end

return Navigate

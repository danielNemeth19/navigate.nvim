local ns = vim.api.nvim_create_namespace("navigate_italic")
-- vim.api.nvim_set_hl(0, "NavigateItalic", { italic = true })

---@class Navigate
---@field opts navigate.opts
---@field row_num integer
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
  instance.row_num = 0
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

function Navigate:reset_buffer_row_num()
  self.row_num = 0
end

---@param bufnr integer
---@param win_id integer
function Navigate:setup_window_keymap(bufnr, win_id)
  vim.keymap.set("n", "q", function()
    if vim.api.nvim_win_is_valid(win_id) then
      vim.api.nvim_win_close(win_id, true)
      self:reset_buffer_row_num()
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
  -- local normal = vim.api.nvim_get_hl(0, { name = "NormalFloat", link = false })
  -- vim.api.nvim_set_hl(0, "NavigateItalic", vim.tbl_extend("force", normal, { italic = true }))
  -- vim.api.nvim_set_option_value("winhighlight", "NormalFloat:NavigateItalic", { win = win_id })
  self:setup_window_keymap(bufnr, win_id)
  return bufnr, win_id
end

---@param symbol string
-- ---@return navigate.Captures[]|nil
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
      local pos_info = {
        start_row=start_r,
        start_col=start_c,
        end_row=end_r,
        end_col=end_c,
      }
      match_result[class_idx] = {
        class_name=class_name,
        pos=pos_info,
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

local function hl_row(bufnr, row, col_start, col_end, group)
  vim.api.nvim_buf_set_extmark(bufnr, ns, row, col_start, {
    end_row=row,
    end_col=col_end,
    hl_group=group,
  })
end

function Navigate:write_row_to_buffer(bufnr, text)
  local next_row_num = self.row_num + 1
  vim.api.nvim_buf_set_lines(bufnr, self.row_num, next_row_num, false, { text })
  self.row_num = next_row_num
end

function Navigate:get_data_to_render(bufnr, symbols, fn)
  local method_kw = "def"
  local flat_data = {
    buf_text = {},
    qf_text = {}
  }
  for idx, v in ipairs(symbols) do
    if idx > 1 then
      self:write_row_to_buffer(bufnr, "")
    end
    local sign = "├──"
    local class_row = string.format("class %s", v['class_name'])
    local class_qf = { filename = fn, lnum = v.pos.start_row + 1, col = v.pos.start_col + 1, text = v['class_name'] }
    table.insert(flat_data.buf_text, class_row)
    table.insert(flat_data.qf_text, class_qf)
    self:write_row_to_buffer(bufnr, class_row)
    local row = self.row_num - 1
    hl_row(bufnr, row, 0, #"class", "@keyword.type")
    hl_row(bufnr, row, #"class " , #class_row, "@type")
    local len_methods = #v.methods
    for i, m_data in ipairs(v.methods) do
      if i == len_methods then
        sign = "╰──"
      end
      local method_row = string.format("%s %s %s", sign, method_kw, m_data.name)
      local method_qf = { filename = fn, lnum = m_data.start_row + 1, col = m_data.start_col + 1, text = m_data.name }
      table.insert(flat_data.buf_text, method_row)
      table.insert(flat_data.qf_text, method_qf)
      self:write_row_to_buffer(bufnr, method_row)
      local row = self.row_num - 1
      hl_row(bufnr, row, 0, #sign, "@punctuation.delimiter")
      hl_row(bufnr, row, #sign + 1, #sign + 1 + #method_kw, "@keyword.function")
      hl_row(bufnr, row, #sign + 1 + #method_kw + 1, #method_row, "@function.method")
    end
  end
  return flat_data
end

---@param symbol_type string
function Navigate:navigate_symbols(symbol_type)
  local symbols = self:get_symbols(symbol_type)
  if symbols then
    local fn = self:get_filename()
    local bufnr, win_id = self:create_window_and_buffer(symbol_type)
    local data = self:get_data_to_render(bufnr, symbols, fn)
    vim.keymap.set("n", "<C-q>", function()
      vim.fn.setqflist({}, " ", { title = "Navigate results", items = data.qf_text })
      vim.api.nvim_win_close(win_id, true)
      vim.cmd.copen()
    end, { buffer = bufnr, desc = "Send all to quickfix" })
  end
end

return Navigate

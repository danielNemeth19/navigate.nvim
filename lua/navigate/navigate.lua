local renderer = require("navigate.renderer")

---@class Navigate
---@field opts navigate.opts
---@field renderer Renderer
---@field cache navigate.WindowCursor[]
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
  instance.cache = {}
  return instance
end

---@return integer x_col 
---@return integer y_row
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

  vim.keymap.set("n", "<CR>", function()
    local row, _ = unpack(vim.api.nvim_win_get_cursor(win_id))
    local target = self.cache[row]
    vim.api.nvim_win_set_cursor(target.win_id, { target.row, target.col })
    vim.api.nvim_win_close(win_id, true)
  end, { buf = bufnr, nowait = true, desc = "Navigate to object" })
end

---@param symbol string
---@return integer
---@return integer
function Navigate:create_window_and_buffer(symbol)
  local col, row = self:get_coordinates()
  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.bo[bufnr].bufhidden = "wipe"

  local left, label, right = unpack(self.opts.window_config.title)
  local title = { left, { label[1] .. symbol .. " ", label[2] }, right }
  local opts = vim.tbl_extend("force", self.opts.window_config, { col = col, row = row, title = title })
  local win_id = vim.api.nvim_open_win(bufnr, true, opts)
  self:setup_window_keymap(bufnr, win_id)
  return bufnr, win_id
end

---@return navigate.ClassCapture[]|nil
function Navigate:get_symbols()
  local parser = vim.treesitter.get_parser(0, nil, { error = false })
  if not parser then
    print('no parser created')
    return
  end
  local tree = parser:parse()[1]
  local root = tree:root()
  local query = vim.treesitter.query.get('python', "class-tree")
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
        kind = "class",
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
      kind = "method",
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
    text = ("[%s] %s"):format(capture.kind, capture.name)
  }
  return qf_item
end

function Navigate:store_in_cache(main_win_id, row, start_row, start_col)
  -- row here is 0 based - we need the line number of the buffer as key which is 1-based
  local buf_lnum = row + 1
  --- start_row is treesitter range (0-based), we need CursorPosition (1-based)
  local lnum = start_row + 1
  self.cache[buf_lnum] = {
    win_id = main_win_id,
    row = lnum,
    col = start_col
  }
end

---@param main_win_id integer
---@param bufnr integer
---@param symbols navigate.ClassCapture[]
---@return vim.quickfix.entry[]
function Navigate:render_and_collect(main_win_id, bufnr, symbols, fn)
  local qf_table = {}
  for class_idx, class_capture in ipairs(symbols) do
    local row = self.renderer:render_class(bufnr, class_idx, class_capture)
    self:store_in_cache(main_win_id, row, class_capture.start_row, class_capture.start_col)
    self.renderer:set_next_row()
    local qf_item = self:to_qf(fn, class_capture)
    table.insert(qf_table, qf_item)
    local len_methods = #class_capture.methods
    for method_idx, method_capture in ipairs(class_capture.methods) do
      row = self.renderer:render_method(bufnr, method_idx, len_methods, method_capture)
      self:store_in_cache(main_win_id, row, method_capture.start_row, method_capture.start_col)
      self.renderer:set_next_row()
      qf_item = self:to_qf(fn, method_capture)
      table.insert(qf_table, qf_item)
    end
  end
  self.renderer:reset()
  return qf_table
end

---@param symbol_type string
function Navigate:navigate_symbols(symbol_type)
  local main_win_id = vim.api.nvim_get_current_win()
  local symbols = self:get_symbols()
  if symbols then
    local fn = self:get_filename()
    local bufnr, win_id = self:create_window_and_buffer(symbol_type)
    local qf_text = self:render_and_collect(main_win_id, bufnr, symbols, fn)
    vim.keymap.set("n", "<C-q>", function()
      vim.fn.setqflist({}, " ", { title = "Navigate results", items = qf_text })
      vim.api.nvim_win_close(win_id, true)
      vim.cmd.copen()
    end, { buffer = bufnr, desc = "Send all to quickfix" })
  end
end

return Navigate

local ns = vim.api.nvim_create_namespace("navigate_italic")

---@class Renderer
---@field row_num integer
---@field class_kw string
---@field method_kw string
---@field sign string
---@field last_sign string
local Renderer = {}
Renderer.__index = Renderer

function Renderer:new()
  local instance = setmetatable({}, self)
  instance.row_num = 0
  instance.class_kw = "class"
  instance.method_kw = "def"
  instance.sign = "├──"
  instance.last_sign = "╰──"
  return instance
end


---@param i integer
---@param len_methods integer
function Renderer:_resolve_sign(i, len_methods)
  if i ~= len_methods then
    return self.sign
  end
  return self.last_sign
end

function Renderer:reset()
  self.row_num = 0
end

function Renderer:set_next_row()
  self.row_num = self.row_num + 1
end

---@param capture navigate.ClassCapture|navigate.MethodCapture
---@return string
function Renderer:treesitter_range_to_cursor_position(capture)
  ---@type navigate.CursorPosition
  local pos = {
    row = capture.start_row + 1,
    col = capture.start_col
  }
  local pos_string = string.format("(%s %s)", pos.row, pos.col)
  return pos_string
end

---@param bufnr integer
---@param col_start integer
---@param col_end integer
---@param group string
function Renderer:hl_row(bufnr, col_start, col_end, group)
  vim.api.nvim_buf_set_extmark(bufnr, ns, self.row_num, col_start, {
    end_row = self.row_num,
    end_col = col_end,
    hl_group = group,
  })
end

---@param bufnr integer
---@param len_of_row integer
---@param len_of_pos_string integer
function Renderer:highlight_class_row(bufnr, len_of_row, len_of_pos_string)
  self:hl_row(bufnr, 0, #self.class_kw, "@keyword.type")
  local pos_string_from = len_of_row - len_of_pos_string
  self:hl_row(bufnr, #self.class_kw,  pos_string_from - 1, "@type")
  self:hl_row(bufnr, pos_string_from, len_of_row, "@comment")
end

---@param bufnr integer
---@param sign string
---@param len_of_row integer
---@param len_of_pos_string integer
function Renderer:highlight_method_row(bufnr, sign, len_of_row, len_of_pos_string)
  self:hl_row(bufnr, 0, #sign, "@punctuation.delimiter")
  local to_method_kw_pos = #sign + 1 + #self.method_kw
  self:hl_row(bufnr, #sign + 1, to_method_kw_pos, "@keyword.function")
  local method_name_from = to_method_kw_pos + 1
  local pos_string_from = len_of_row - len_of_pos_string
  self:hl_row(bufnr, method_name_from, pos_string_from - 1, "@function.method")
  self:hl_row(bufnr, pos_string_from, len_of_row,  "@comment")
end


---@param bufnr integer
---@param i integer
---@param capture navigate.ClassCapture
---@return integer
function Renderer:render_class(bufnr, i, capture)
  if i > 1 then
    vim.api.nvim_buf_set_lines(bufnr, self.row_num, self.row_num + 1, false, { "" })
    self:set_next_row()
  end
  local pos_string = self:treesitter_range_to_cursor_position(capture)
  local class_row = string.format("%s %s %s", self.class_kw, capture.name, pos_string)
  vim.api.nvim_buf_set_lines(bufnr, self.row_num, self.row_num + 1, false, { class_row })
  self:highlight_class_row(bufnr, #class_row, #pos_string)
  return self.row_num
end

---@param bufnr integer
---@param i integer
---@param len_methods integer
---@param capture navigate.MethodCapture
---@return integer
function Renderer:render_method(bufnr, i, len_methods, capture)
  local sign = self:_resolve_sign(i, len_methods)
  local pos_string = self:treesitter_range_to_cursor_position(capture)
  local method_row = string.format("%s %s %s %s", sign, self.method_kw, capture.name, pos_string)
  vim.api.nvim_buf_set_lines(bufnr, self.row_num, self.row_num + 1, false, { method_row })
  self:highlight_method_row(bufnr, sign, #method_row, #pos_string)
  return self.row_num
end

return Renderer

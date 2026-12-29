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

local function hl_row(bufnr, row, col_start, col_end, group)
  vim.api.nvim_buf_set_extmark(bufnr, ns, row, col_start, {
    end_row = row,
    end_col = col_end,
    hl_group = group,
  })
end

function Renderer:highlight_class_row(bufnr, len_of_row)
  hl_row(bufnr, self.row_num, 0, #self.class_kw, "@keyword.type")
  hl_row(bufnr, self.row_num, #self.class_kw, len_of_row, "@type")
end

function Renderer:highlight_method_row(bufnr, sign, len_of_row)
  hl_row(bufnr, self.row_num, 0, #sign, "@punctuation.delimiter")
  hl_row(bufnr, self.row_num, #sign + 1, #sign + 1 + #self.method_kw, "@keyword.function")
  hl_row(bufnr, self.row_num, #sign + 1 + #self.method_kw + 1, len_of_row, "@function.method")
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
  local class_row = string.format("%s %s", self.class_kw, capture.name)
  vim.api.nvim_buf_set_lines(bufnr, self.row_num, self.row_num + 1, false, { class_row })
  self:highlight_class_row(bufnr, #class_row)
  return self.row_num
end

---@param bufnr integer
---@param i integer
---@param len_methods integer
---@param capture navigate.MethodCapture
---@return integer
function Renderer:render_method(bufnr, i, len_methods, capture)
  local sign = self:_resolve_sign(i, len_methods)
  local method_row = string.format("%s %s %s (%s %s)", sign, self.method_kw, capture.name, capture.start_row, capture.start_col)
  vim.api.nvim_buf_set_lines(bufnr, self.row_num, self.row_num + 1, false, { method_row })
  self:highlight_method_row(bufnr, sign, #method_row)
  return self.row_num
end

return Renderer

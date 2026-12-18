local ns = vim.api.nvim_create_namespace("navigate_italic")

---@class Renderer
---@field row_num integer
local Renderer = {}
Renderer.__index = Renderer

function Renderer:new()
  local instance = setmetatable({}, self)
  instance.row_num = 0
  return instance
end

local function hl_row(bufnr, row, col_start, col_end, group)
  vim.api.nvim_buf_set_extmark(bufnr, ns, row, col_start, {
    end_row=row,
    end_col=col_end,
    hl_group=group,
  })
end

function Renderer:write_row_to_buffer(bufnr, text)
  local next_row_num = self.row_num + 1
  vim.api.nvim_buf_set_lines(bufnr, self.row_num, next_row_num, false, { text })
  self.row_num = next_row_num
end

function Renderer:highlight_class_row(bufnr, len_of_row)
  local row = self.row_num - 1
  hl_row(bufnr, row, 0, #"class", "@keyword.type")
  hl_row(bufnr, row, #"class " , len_of_row, "@type")
end

function Renderer:highlight_method_row(bufnr, sign, method_kw, len_of_row)
  local row = self.row_num - 1
  hl_row(bufnr, row, 0, #sign, "@punctuation.delimiter")
  hl_row(bufnr, row, #sign + 1, #sign + 1 + #method_kw, "@keyword.function")
  hl_row(bufnr, row, #sign + 1 + #method_kw + 1, len_of_row, "@function.method")
end

return Renderer

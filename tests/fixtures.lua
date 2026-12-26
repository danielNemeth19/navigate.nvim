M = {}

local lang = "python"

local python_code = [[
import json
from typing import TypedDict


class MyTypedDict(TypedDict):
    field_1: str
    field_2: int
    field_3: bool

class MyClass_1:
    def __init__(self, a, b):
        self.a = a
        self.b = b

    def foo_1(self):
        def my_inner_func():
            return True
        my_inner_func()
        return

class MyClass_2:
    def __init__(self, a, b):
        self.a = a
        self.b = b

    def foo_2(self):
        def my_inner_func():
            return True
        my_inner_func()
        return

class MyClass_3:
    def __init__(self, a, b):
        self.a = a
        self.b = b

    def foo_3(self):
        def my_inner_func():
            return True
        my_inner_func()
        return
]]

--- To create a TS parser:
--- a buffer is needed with content and filetype set
--- however, treesitter attaches lazily: it needs the buffer to be visible
--- so a window needs to be opened before the parser is created.
--- Without the window, get_parser() wouldn't fail,
--- but calling :parse() would raise out of bound error.
--- NOTE: this fixture only needs to provide the buffer and the window,
--- parser will be created (without mocking) by the source code
--- @param input string
--- @param filetype string
--- @return integer bufnr
--- @return integer win_id
function M._setup(input, filetype, opts)
  local bufnr = vim.api.nvim_create_buf(false, true)
  local win_id = vim.api.nvim_open_win(bufnr, true, {
    relative = "editor",
    width = 10,
    height = 10,
    row = 0,
    col = 0
  })
  vim.api.nvim_set_option_value("filetype", filetype, { buf = bufnr })
  if opts.name ~= nil then
    vim.api.nvim_buf_set_name(bufnr, opts.name)
  end
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, true, vim.split(input, '\n'))
  return bufnr, win_id
end

---@param opts table|nil
function M.setup_opened_buffer(opts)
  opts = opts or {}
  local code, filetype = python_code, lang
  if opts.invalid then
    code, filetype = "", "unsupportedft"
  end
  return M._setup(code, filetype, opts)
end

---@param bufnr integer
function M.stream_content(bufnr)
  local row_num = vim.api.nvim_buf_line_count(bufnr)
  local buffer_content = vim.api.nvim_buf_get_lines(bufnr, 0, row_num, false)
  for ix, row in ipairs(buffer_content) do
    print(ix, "> ", row)
  end
end

return M

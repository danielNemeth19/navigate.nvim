--- TODO: think about grouping start_row/col and end_row/col
---Tree-sitter range: 0-indexed (both col and row), end column is exclusive
---@class navigate.Range
---@field start_row integer
---@field start_col integer
---@field end_row integer
---@field end_col integer

---@class navigate.MethodCapture: navigate.Range
---@field name string
---@field kind string

---@class navigate.ClassCapture: navigate.Range
---@field name string
---@field kind string
---@field methods navigate.MethodCapture[]

---A cursor position: 1-indexed row, 0-indexed byte column
---@class navigate.CursorPosition
---@field row integer
---@field col integer

---A window's cursor position: 1-indexed row, 0-indexed byte column
---@class navigate.WindowCursor: navigate.CursorPosition
---@field win_id integer

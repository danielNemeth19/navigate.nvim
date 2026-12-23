---Tree-sitter range: 0-indexed, end column is exclusive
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

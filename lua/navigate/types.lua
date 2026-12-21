---@class navigate.Captures
---@field capture_name string
---@field type string
---@field range table
---@field text string

---@class navigate.class_position
---@field start_row integer
---@field start_col integer
---@field end_row integer
---@field end_col integer

---@class navigate.method
---@field name string
---@field start_row integer
---@field start_col integer
---@field end_row integer
---@field end_col integer

---@class navigate.class
---@field class_name string
---@field pos navigate.class_position
---@field methods navigate.method[]

local fixtures = require("tests.fixtures")

describe("Navigate class", function()
  local Navigate = require("navigate.navigate")
  local default_opts = require("navigate.config")
  local navigator = Navigate:new(default_opts)

  it("can require", function()
    require("navigate.navigate")
  end)
  it("let's see", function()
    local bufnr, win_id = fixtures.setup_opened_buffer()
    local symbols = navigator:get_symbols("class_match")
    if not symbols then
      return
    end
    -- local lines = vim.tbl_map(function(item)
      -- return string.format("%s: %d %d", item.text, item.range.p1, item.range.p2)
    -- end, symbols)
    local flat_data = {}
    for _, v in pairs(symbols) do
      local class_row = string.format("%s: %d %d", v['class_name'], v.pos.start_row, v.pos.start_col)
      table.insert(flat_data, class_row)
      for method, p in pairs(v.methods) do
        P(method, p)
        local method_row = string.format("%s: %d %d", method, p.pos.start_row, p.pos.start_col)
        table.insert(flat_data, method_row)
      end
    end
    P(flat_data)
  end)
end)


local obj = {
  key_1 = {
    class_name = "MyClass",
    pos = {
      start_row = 22,
      start_col = 24,
      end_row = 33,
      end_col = 44
    },
    methods = {
      method_1 = {
        pos = {
          start_row = 22,
          start_col = 24,
          end_row = 33,
          end_col = 44
        }
      }
    }
  }
}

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
    navigator:navigate_symbols("class_match")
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
      {
        name = "my_method_1",
        start_row = 22,
        start_col = 8,
        end_row = 33,
        end_col = 44
      },
      {
        name = "my_method_2",
        start_row = 32,
        start_col = 8,
        end_row = 33,
        end_col = 44
      }
    }
  }
}

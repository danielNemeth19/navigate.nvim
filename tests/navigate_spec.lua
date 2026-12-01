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
    navigator:get_symbols("class_match")
  end)
end)


local obj = {
  key_1 = {
    class_name = "MyClass",
    pos = {
      p1 = 22,
      p2 = 24,
      p3 = 33,
      p4 = 44
    },
    methods = {
      method_1 = {
        pos = {
          p1 = 22,
          p2 = 24,
          p3 = 33,
          p4 = 44
        }
      }
    }
  }
}

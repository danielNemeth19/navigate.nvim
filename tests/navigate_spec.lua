local fixtures = require("tests.fixtures")

describe("Navigate class", function()
  local Navigate = require("navigate.navigate")
  local default_opts = require("navigate.config")
  local navigator = Navigate:new(default_opts)

  it("can require", function()
    require("navigate.navigate")
  end)
  it("get coordinates", function()
    vim.o.columns = 80
    vim.o.lines = 60
    local x, y = navigator:get_coordinates()
    assert(x, 15)
    assert(y, 5)
  end)
  it("let's see", function()
    local bufnr, win_id = fixtures.setup_opened_buffer()
    navigator:navigate_symbols("class_match")
  end)
end)

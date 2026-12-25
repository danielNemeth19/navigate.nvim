local fixtures = require("tests.fixtures")
local assert = require("luassert.assert")

describe("Navigate class", function()
  local Navigate = require("navigate.navigate")
  local default_opts = require("navigate.config")
  local navigator = Navigate:new(default_opts)

  ---@return navigate.ClassCapture[]
  local function setup_fixture()
    fixtures.setup_opened_buffer()
    local symbols = navigator:get_symbols()
    assert(symbols)
    return symbols
  end

  ---@param capture navigate.ClassCapture|navigate.MethodCapture
  ---@param start_row integer
  ---@param start_col integer
  ---@param end_row integer
  ---@param end_col integer
  local function assert_range(capture, start_row, start_col, end_row, end_col) 
    assert.equals(capture.start_row, start_row)
    assert.equals(capture.start_col, start_col)
    assert.equals(capture.end_row, end_row)
    assert.equals(capture.end_col, end_col)
  end
  
  -- local function assert_qf_item(item, )

  it("can require", function()
    require("navigate.navigate")
  end)
  it("get coordinates", function()
    vim.o.columns = 80
    vim.o.lines = 60
    local x, y = navigator:get_coordinates()
    assert.equals(x, 15)
    assert.equals(y, 5)
  end)
  it("get_symbols finds all names", function ()
    local symbols = setup_fixture()
    assert.equals(#symbols, 3)

    for idx, class_capture in ipairs(symbols) do
      assert.equals(class_capture.name, "MyClass_" .. idx)
      for i, method in ipairs(class_capture.methods) do
        if i == 1 then
          assert.equals(method.name, "__init__")
        else
          assert.equals(method.name, "foo_" .. idx)
        end
      end
    end
  end)
  it("get_symbols labels all captures' kind correctly", function()
    local symbols = setup_fixture()
    for _, class_capture in ipairs(symbols) do
      assert.equals(class_capture.kind, "class")
      for _, method_capture in ipairs(class_capture.methods) do
        assert.equals(method_capture.kind, "method")
      end
    end
  end)
  it("get_symbols has correct ranges for classes", function()
    local symbols = setup_fixture()
    local class_1 = symbols[1]
    assert_range(class_1, 9, 0, 18, 14)
    local class_2 = symbols[2]
    assert_range(class_2, 20, 0, 29, 14)
    local class_3 = symbols[3]
    assert_range(class_3, 31, 0, 40, 14)
  end)
  it("get_symbols has correct ranges for methods", function()
    local symbols = setup_fixture()
    local class_1 = symbols[1]
    assert_range(class_1.methods[1], 10, 8, 10, 16)
    assert_range(class_1.methods[2], 14, 8, 14, 13)
    local class_2 = symbols[2]
    assert_range(class_2.methods[1], 21, 8, 21, 16)
    assert_range(class_2.methods[2], 25, 8, 25, 13)
    local class_3 = symbols[3]
    assert_range(class_3.methods[1], 32, 8, 32, 16)
    assert_range(class_3.methods[2], 36, 8, 36, 13)
  end)
  it("render_and_collect collects all items to the qf", function()
    local bufnr = vim.api.nvim_create_buf(false, true)
    local symbols = setup_fixture()
    local qf = navigator:render_and_collect(bufnr, symbols, "test.py")
    assert.equals(#qf, 9)
  end)
  it("render_and_collect sets expected data in the qf", function()
    local bufnr = vim.api.nvim_create_buf(false, true)
    local symbols = setup_fixture()
    local qf = navigator:render_and_collect(bufnr, { symbols[1] }, "test.py")
    assert.equals(#qf, 3)
    assert.same(qf[1], { filename = "test.py", lnum = 10, col = 1, text="[class] MyClass_1" })
    assert.same(qf[2], { filename = "test.py", lnum = 11, col = 9, text="[method] __init__" })
    assert.same(qf[3], { filename = "test.py", lnum = 15, col = 9, text="[method] foo_1" })
  end)
end)

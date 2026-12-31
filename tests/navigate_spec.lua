local fixtures = require("tests.fixtures")
local assert = require("luassert.assert")

describe("Navigate class", function()
  local Navigate = require("navigate.navigate")
  local default_opts = require("navigate.config")
  local navigator = Navigate:new(default_opts)

  ---@param opts table|nil
  ---@return integer
  ---@return integer
  ---@return navigate.ClassCapture[]
  local function setup_fixture(opts)
    local bufnr, win_id = fixtures.setup_opened_buffer(opts)
    local symbols = navigator:get_symbols()
    assert(symbols)
    return bufnr, win_id, symbols
  end

  ---@param capture navigate.ClassCapture|navigate.MethodCapture
  ---@param start_row integer
  ---@param start_col integer
  ---@param end_row integer
  ---@param end_col integer
  local function assert_range(capture, start_row, start_col, end_row, end_col)
    assert.equals(start_row, capture.start_row)
    assert.equals(start_col, capture.start_col)
    assert.equals(end_row, capture.end_row)
    assert.equals(end_col, capture.end_col)
  end

  it("can require", function()
    require("navigate.navigate")
  end)
  it("get coordinates", function()
    vim.o.columns = 80
    vim.o.lines = 60
    local x, y = navigator:get_coordinates()
    assert.equals(15, x)
    assert.equals(5, y)
  end)
  it("get_symbols finds all names", function()
    local _, _, symbols = setup_fixture()
    assert.equals(3, #symbols)

    for idx, class_capture in ipairs(symbols) do
      assert.equals("MyClass_" .. idx, class_capture.name)
      for i, method in ipairs(class_capture.methods) do
        if i == 1 then
          assert.equals("__init__", method.name)
        else
          assert.equals("foo_" .. idx, method.name)
        end
      end
    end
  end)
  it("get_symbols labels all captures' kind correctly", function()
    local _, _, symbols = setup_fixture()
    for _, class_capture in ipairs(symbols) do
      assert.equals("class", class_capture.kind)
      for _, method_capture in ipairs(class_capture.methods) do
        assert.equals("method", method_capture.kind)
      end
    end
  end)
  it("get_symbols has correct ranges for classes", function()
    local _, _, symbols = setup_fixture()
    local class_1 = symbols[1]
    assert_range(class_1, 9, 0, 18, 14)
    local class_2 = symbols[2]
    assert_range(class_2, 20, 0, 29, 14)
    local class_3 = symbols[3]
    assert_range(class_3, 31, 0, 40, 14)
  end)
  it("get_symbols has correct ranges for methods", function()
    local _, _, symbols = setup_fixture()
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
  it("to_qf stores item in the quickfix list", function()
    ---@type navigate.MethodCapture
    local capture = {
      name = "my_method",
      kind = "method",
      start_row = 18,
      start_col = 8,
      end_row = 24,
      end_col = 16
    }
    local qf_item = navigator:to_qf("test.py", capture)
    assert.same({ filename = "test.py", lnum = 19, col = 9, text = "[method] my_method" }, qf_item)
  end)
  it("render_and_collect stores coordinates for captures", function()
    local bufnr = vim.api.nvim_create_buf(false, true)
    local _, win_id, symbols = setup_fixture()
    navigator:render_and_collect(win_id, bufnr, symbols, "test.py")
  end)
  it("render_and_collect collects all items to the qf", function()
    local bufnr = vim.api.nvim_create_buf(false, true)
    local _, win_id, symbols = setup_fixture()
    local qf = navigator:render_and_collect(win_id, bufnr, symbols, "test.py")
    assert.equals(9, #qf)
  end)
  it("render_and_collect sets expected data in the qf from fixture", function()
    local bufnr = vim.api.nvim_create_buf(false, true)
    local _, win_id, symbols = setup_fixture()
    local qf = navigator:render_and_collect(win_id, bufnr, symbols, "test.py")
    assert.equals(9, #qf)
    assert.same({ filename = "test.py", lnum = 10, col = 1, text = "[class] MyClass_1" }, qf[1])
    assert.same({ filename = "test.py", lnum = 11, col = 9, text = "[method] __init__" }, qf[2])
    assert.same({ filename = "test.py", lnum = 15, col = 9, text = "[method] foo_1" }, qf[3])
    assert.same({ filename = "test.py", lnum = 21, col = 1, text = "[class] MyClass_2" }, qf[4])
    assert.same({ filename = "test.py", lnum = 22, col = 9, text = "[method] __init__" }, qf[5])
    assert.same({ filename = "test.py", lnum = 26, col = 9, text = "[method] foo_2" }, qf[6])
    assert.same({ filename = "test.py", lnum = 32, col = 1, text = "[class] MyClass_3" }, qf[7])
    assert.same({ filename = "test.py", lnum = 33, col = 9, text = "[method] __init__" }, qf[8])
    assert.same({ filename = "test.py", lnum = 37, col = 9, text = "[method] foo_3" }, qf[9])
  end)
  it("navigate_symbols sends entries pointing to the source buffer", function()
    fixtures.setup_opened_buffer({ name = "buffer.py" })
    local source_buf = vim.api.nvim_get_current_buf()
    -- an unnamed buffer would make this test meaningless
    assert.are_not.equal("", vim.api.nvim_buf_get_name(source_buf))
    vim.fn.setqflist({}, "r")

    navigator:navigate_symbols("class_match")
    vim.api.nvim_feedkeys(vim.keycode("<C-q>"), "mx", false)

    local qf = vim.fn.getqflist()
    assert.equals(9, #qf)
    for _, item in ipairs(qf) do
      assert.equals(source_buf, item.bufnr)
    end
    vim.cmd.cclose()
  end)
  it("navigate window can be closed with `q`", function()
    local _, win_id = navigator:create_window_and_buffer("class_match")
    vim.api.nvim_feedkeys(vim.keycode("q"), "mx", false)
    assert.equals(false, vim.api.nvim_win_is_valid(win_id))
  end)
  it("navigate window has title and style set", function()
    local title = "Custom Query"
    local _, win_id = navigator:create_window_and_buffer(title)
    local win_config = vim.api.nvim_win_get_config(win_id)
    local expected_title = " Navigate " .. title .. " "
    assert.same({" ", "NavigateBorder"}, win_config.title[1])
    assert.same({expected_title, "NavigateTitle"}, win_config.title[2])
    assert.same({" ", "NavigateBorder"}, win_config.title[3])
    vim.api.nvim_feedkeys(vim.keycode("q"), "mx", false)
    assert.equals(false, vim.api.nvim_win_is_valid(win_id))
  end)
end)

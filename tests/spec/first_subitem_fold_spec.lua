local function keys(k)
  vim.api.nvim_feedkeys(vim.keycode(k), "xt", false)
end

local function closed_folds()
  local closed = {}
  for lnum = 1, vim.api.nvim_buf_line_count(0) do
    if vim.fn.foldclosed(lnum) == lnum then
      closed[#closed + 1] = ("%d-%d"):format(lnum, vim.fn.foldclosedend(lnum))
    end
  end
  return closed
end

describe("a list item indented in a fully shown file", function()
  it("takes the text typed after <prefix>is made it", function()
    local buf = org_buffer({ "* Day", "- first", "- second" }, { 2, 0 })
    keys("<leader>oisnew<Esc>")
    eq({ "* Day", "- first", "  - new", "- second" }, buf_lines(buf))
    eq({}, closed_folds())
  end)

  it("stays visible after <M-Right>", function()
    local buf = org_buffer({ "* Day", "- first", "- second" }, { 3, 0 })
    keys("<M-Right>")
    eq({ "* Day", "- first", "  - second" }, buf_lines(buf))
    eq({}, closed_folds())
  end)

  it("stays visible after >>", function()
    local buf = org_buffer({ "* Day", "- first", "- second" }, { 3, 0 })
    keys(">>")
    eq({ "* Day", "- first", "  - second" }, buf_lines(buf))
    eq({}, closed_folds())
  end)

  it("keeps its sub-items visible after >s", function()
    local buf = org_buffer({ "* Day", "- first", "- second", "- third", "  - child" }, { 4, 0 })
    keys(">s")
    eq({ "* Day", "- first", "- second", "  - third", "    - child" }, buf_lines(buf))
    eq({}, closed_folds())
  end)

  it("keeps the sub-items of its sub-items visible after >s", function()
    local buf = org_buffer({ "* Day", "- first", "- second", "  - child", "    - grandchild" }, { 3, 0 })
    keys(">s")
    eq({ "* Day", "- first", "  - second", "    - child", "      - grandchild" }, buf_lines(buf))
    eq({}, closed_folds())
  end)

  it("takes the text typed after <prefix>is with no headline above it", function()
    local buf = org_buffer({ "- first", "- second", "- third" }, { 1, 0 })
    keys("<leader>oisnew<Esc>")
    eq({ "- first", "  - new", "- second", "- third" }, buf_lines(buf))
    eq({}, closed_folds())
  end)

  it("leaves a fold closed elsewhere closed", function()
    local buf = org_buffer({ "* Day", "- first", "- second", "* Other", "text" }, { 4, 0 })
    keys("zc")
    eq({ "4-5" }, closed_folds())
    keys("3G<M-Right>")
    eq({ "* Day", "- first", "  - second", "* Other", "text" }, buf_lines(buf))
    eq({ "4-5" }, closed_folds())
  end)
end)

describe("a line in a closed fold above the first headline", function()
  with_config({ catch_invisible_edits = "smart" })
  local fold = require("org.fold")

  it("is shown by the edit that is refused, so the next edit goes in", function()
    org_buffer({ "- first", "  - sub", "- second" }, { 1, 0 })
    keys("zc")
    eq({ "1-2" }, closed_folds())
    vim.api.nvim_win_set_cursor(0, { 2, 6 })
    eq(false, fold.check_invisible_edit("insert"))
    eq(true, fold.check_invisible_edit("insert"))
    eq({}, closed_folds())
  end)

  it("stays in its closed fold when only the fold's first line is shown", function()
    org_buffer({ "- first", "  - sub", "- second" }, { 1, 0 })
    keys("zc")
    fold.show_context(1)
    eq({ "1-2" }, closed_folds())
  end)
end)

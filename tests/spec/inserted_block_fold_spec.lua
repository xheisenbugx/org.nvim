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

describe("a block inserted in a fully shown file", function()
  it("stays open below a heading with <prefix>ib", function()
    local buf = org_buffer({ "* Heading 1", "" }, { 2, 0 })
    eq(1, vim.wo.foldlevel)
    keys("<leader>oibe<Esc>")
    eq({ "* Heading 1", "#+begin_example", "#+end_example" }, buf_lines(buf))
    eq({}, closed_folds())
  end)

  it("keeps a heading typed after the file was opened open", function()
    local buf = org_buffer({ "" }, { 1, 0 })
    eq(0, vim.wo.foldlevel)
    keys("i* Heading 1<CR><Esc>")
    keys("<leader>oibs")
    eq({ "* Heading 1", "#+begin_src ", "#+end_src" }, buf_lines(buf))
    eq({}, closed_folds())
  end)

  it("stays open around the Visual selection", function()
    local buf = org_buffer({ "* Heading 1", "one", "two" }, { 2, 0 })
    keys("Vj<leader>oibq")
    eq({ "* Heading 1", "#+begin_quote", "one", "two", "#+end_quote" }, buf_lines(buf))
    eq({}, closed_folds())
  end)

  it("stays open after the <e tempo expansion", function()
    local config = require("org.config")
    local saved = config.opts.tempo
    config.opts.tempo = true
    local buf = org_buffer({ "" }, { 1, 0 })
    keys("i* Heading 1<CR><e<Tab>text<Esc>")
    config.opts.tempo = saved
    eq({ "* Heading 1", "#+begin_example", "text", "#+end_example" }, buf_lines(buf))
    eq({}, closed_folds())
  end)

  it("leaves a fold closed elsewhere closed", function()
    local buf = org_buffer({ "* Heading 1", "", "* Other", "text" }, { 3, 0 })
    keys("zc")
    eq({ "3-4" }, closed_folds())
    keys("2G<leader>oibe<Esc>")
    eq({ "* Heading 1", "#+begin_example", "#+end_example", "* Other", "text" }, buf_lines(buf))
    eq({ "4-5" }, closed_folds())
  end)
end)

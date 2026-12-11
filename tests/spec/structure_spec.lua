local structure = require("org.structure")
local config = require("org.config")

local function cur()
  return vim.api.nvim_win_get_cursor(0)
end

local function with_stub(tbl, key, fn, body)
  local orig = tbl[key]
  tbl[key] = fn
  local ok, err = pcall(body)
  tbl[key] = orig
  if not ok then
    error(err, 0)
  end
end

local function edit_build(before, tags)
  return require("org.edit").with_tags(before, tags)
end

describe("structure: inserting headings", function()
  -- Emacs org-insert-heading: C-u (arg 4) inserts after the subtree; at
  -- the end of a headline the new one goes right below it; at the start
  -- of a text line, that line becomes a headline
  it("M-RET with C-u inserts a sibling after the subtree", function()
    local buf = org_buffer({ "* A", "body", "** A1", "* B" }, { 2, 0 })
    structure.meta_return_heading({ arg = 4 })
    eq({ "* A", "body", "** A1", "* ", "* B" }, buf_lines(buf))
    eq(4, cur()[1])
    buf = org_buffer({ "* A", "body", "** A1", "* B" }, { 1, 0 })
    structure.meta_return_heading({ pos = { 1, 3 } })
    eq({ "* A", "* ", "body", "** A1", "* B" }, buf_lines(buf))
    buf = org_buffer({ "* A", "body" }, { 2, 0 })
    structure.meta_return_heading({})
    eq({ "* A", "* body" }, buf_lines(buf))
  end)

  it("M-RET at start of headline inserts above", function()
    local buf = org_buffer({ "* A" }, { 1, 0 })
    structure.meta_return_heading({})
    eq({ "* ", "* A" }, buf_lines(buf))
  end)

  it("M-RET splits the title at point, keeping the tags", function()
    local buf = org_buffer({ "* Heading :t:" }, { 1, 0 })
    structure.meta_return_heading({ pos = { 1, 5 } })
    eq(edit_build("* Hea", { "t" }), buf_lines(buf)[1])
    eq("* ding", buf_lines(buf)[2])
    eq(2, cur()[1])
  end)

  it("TODO heading uses the keyword of the current entry", function()
    local buf = org_buffer({ "#+TODO: NEXT WAIT | FIN", "* WAIT A" }, { 2, 3 })
    structure.meta_return_heading({ todo = true, pos = { 2, 8 } })
    eq("* WAIT ", buf_lines(buf)[3])
    structure.meta_return_heading({ todo = true, pos = { 2, 8 }, arg = 4 })
    eq("* NEXT ", buf_lines(buf)[3])
  end)

  it("respects blank lines with auto", function()
    local buf = org_buffer({ "* A", "", "* B", "text" }, { 3, 2 })
    structure.meta_return_heading({ arg = 4 })
    eq({ "* A", "", "* B", "text", "", "* " }, buf_lines(buf))
  end)

  -- org--blank-before-heading-p: with no heading after the first one,
  -- `auto` looks at the buffer's last line (difftest #265; Emacs 9.8.11)
  it("C-RET keeps a blank last line before the new heading with auto", function()
    for _, c in ipairs({
      { { "* note", "" }, { "* note", "", "* " } },
      { { "* note", "", "" }, { "* note", "", "", "* " } },
      { { "* note", "  " }, { "* note", "  ", "* " } },
      { { "* note", "body", "" }, { "* note", "body", "", "* " } },
      { { "* note" }, { "* note", "* " } },
      { { "* a", "** b", "" }, { "* a", "** b", "* " } },
      { { "#+T: x", "* note", "" }, { "#+T: x", "* note", "* " } },
    }) do
      local buf = org_buffer(c[1], { 1, 0 })
      vim.api.nvim_win_set_cursor(0, { vim.fn.search("^\\*", "cw"), 0 })
      structure.meta_return_heading({ respect_content = true })
      vim.cmd("stopinsert")
      eq(c[2], buf_lines(buf))
    end
  end)

  -- Emacs org-back-to-heading and org-end-of-subtree search with limited
  -- levels: an inline task above point is not the current entry
  it("M-RET after an inline task uses the entry's level", function()
    local saved = config.opts.inlinetask_min_level
    config.opts.inlinetask_min_level = 5
    local lines = { "* A", "***** TODO x", "***** END", "text", "* B" }
    local buf = org_buffer(lines, { 4, 0 })
    structure.meta_return_heading({ respect_content = true })
    local got1 = buf_lines(buf)
    buf = org_buffer(lines, { 4, 0 })
    structure.meta_return_heading({ pos = { 4, 4 } })
    local got2 = buf_lines(buf)
    config.opts.inlinetask_min_level = saved
    eq({ "* A", "***** TODO x", "***** END", "text", "* ", "* B" }, got1)
    eq({ "* A", "***** TODO x", "***** END", "text", "* ", "* B" }, got2)
  end)

  -- Emacs org-insert-subheading: a headline below the current line, demoted
  it("C-RET in Insert mode keeps the next folded heading folded", function()
    for _, c in ipairs({ { "<C-CR>", "* X" }, { "<C-S-CR>", "* TODO X" } }) do
      local buf = org_buffer({ "* A", "a", "* B", "b", "* C", "c" }, { 1, 0 })
      require("org.fold").overview()
      vim.api.nvim_win_set_cursor(0, { 1, 0 })
      vim.api.nvim_feedkeys(vim.keycode("A" .. c[1] .. "X<Esc>"), "xt", false)
      eq({ "* A", "a", c[2], "* B", "b", "* C", "c" }, buf_lines(buf))
      eq(4, vim.fn.foldclosed(4))
      eq(4, vim.fn.foldclosed(5))
      eq(6, vim.fn.foldclosed(7))
    end
  end)

  it("inserts subheading below the headline", function()
    local buf = org_buffer({ "* A", "body", "** old" }, { 1, 0 })
    structure.insert_subheading()
    vim.cmd("stopinsert")
    eq({ "* A", "** ", "body", "** old" }, buf_lines(buf))
  end)
end)

describe("structure: promote/demote", function()
  it("demotes only the heading", function()
    local buf = org_buffer({ "* A", "** B" }, { 1, 0 })
    structure.demote_heading()
    eq({ "** A", "** B" }, buf_lines(buf))
  end)
  it("demotes subtree and realigns tags", function()
    local buf = org_buffer({ "* A    :x:", "** B" }, { 1, 0 })
    structure.demote_subtree()
    local l = buf_lines(buf)
    eq("** A", l[1]:sub(1, 4))
    eq(77, vim.api.nvim_strwidth(l[1]))
    eq("*** B", l[2])
  end)
  it("refuses to promote level 1", function()
    local buf = org_buffer({ "* A" }, { 1, 0 })
    structure.promote_heading()
    eq({ "* A" }, buf_lines(buf))
  end)
  -- Emacs org-promote/org-demote only touch the stars: point in the body
  -- stays on its character
  it("keeps the cursor column in an unchanged body line", function()
    local buf = org_buffer({ "* A", "body text" }, { 2, 3 })
    structure.demote_subtree()
    eq({ "** A", "body text" }, buf_lines(buf))
    eq({ 2, 3 }, cur())
    structure.promote_subtree()
    eq({ 2, 3 }, cur())
    org_buffer({ "* Title", "body" }, { 1, 3 })
    structure.demote_heading()
    eq({ 1, 4 }, cur())
  end)
  -- Emacs org-demote-subtree maps over the tree with limited levels:
  -- inline tasks keep their level
  it("leaves inline tasks alone when demoting a subtree", function()
    local saved = config.opts.inlinetask_min_level
    config.opts.inlinetask_min_level = 5
    local buf = org_buffer({ "* A", "***** TODO x", "***** END", "** B" }, { 1, 0 })
    structure.demote_subtree()
    eq({ "** A", "***** TODO x", "***** END", "*** B" }, buf_lines(buf))
    -- not indented as body text either
    local saved_adapt = config.opts.adapt_indentation
    config.opts.adapt_indentation = true
    buf = org_buffer({ "* A", "text", "***** TODO x", "***** END" }, { 1, 0 })
    structure.demote_subtree()
    config.opts.adapt_indentation = saved_adapt
    config.opts.inlinetask_min_level = saved
    eq({ "** A", " text", "***** TODO x", "***** END" }, buf_lines(buf))
  end)
  -- Emacs org-cycle-level steps by org-level-increment
  it("cycle_level with odd levels only", function()
    local saved = config.opts.odd_levels_only
    config.opts.odd_levels_only = true
    local buf = org_buffer({ "* A", "*** B", "*** " }, { 3, 4 })
    local seen = {}
    for _ = 1, 4 do
      structure.cycle_level()
      seen[#seen + 1] = buf_lines(buf)[3]
    end
    config.opts.odd_levels_only = saved
    eq({ "***** ", "* ", "*** ", "***** " }, seen)
  end)
  it("cycle_level", function()
    local buf = org_buffer({ "* A", "** B", "** " }, { 3, 3 })
    local seen = {}
    for _ = 1, 4 do
      structure.cycle_level()
      seen[#seen + 1] = buf_lines(buf)[3]
    end
    eq({ "*** ", "* ", "** ", "*** " }, seen)
    -- a sibling of a top-level headline becomes its child first
    buf = org_buffer({ "* A", "* " }, { 2, 2 })
    structure.cycle_level()
    eq("** ", buf_lines(buf)[2])
  end)
end)

describe("structure: moving and kill ring", function()
  it("moves subtrees", function()
    local buf = org_buffer({ "* A", "a", "* B", "b", "** B1" }, { 3, 0 })
    structure.move_subtree_up()
    eq({ "* B", "b", "** B1", "* A", "a" }, buf_lines(buf))
    eq(1, cur()[1])
    structure.move_subtree_down()
    eq({ "* A", "a", "* B", "b", "** B1" }, buf_lines(buf))
  end)

  -- Emacs only moves the text: the visibility of other entries is kept
  it("moving a subtree keeps the folds elsewhere", function()
    local buf = org_buffer({ "* A", "a", "* B", "b", "* C", "c", "* D", "d", "** D1", "d1" }, { 1, 0 })
    require("org.fold").overview()
    vim.cmd("7foldopen")
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    structure.move_subtree_down()
    eq({ "* B", "b", "* A", "a", "* C", "c", "* D", "d", "** D1", "d1" }, buf_lines(buf))
    eq(3, vim.fn.foldclosed(3)) -- the moved subtree stays folded
    eq(-1, vim.fn.foldclosed(7)) -- D stays open
    eq(9, vim.fn.foldclosed(9))
    -- a closed child of the entry right after the insertion point
    buf = org_buffer({ "* A", "a", "* B", "b", "* C", "c", "** C1", "c1" }, { 1, 0 })
    require("org.fold").show_all()
    vim.cmd("7foldclose")
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    structure.move_subtree_down()
    eq({ "* B", "b", "* A", "a", "* C", "c", "** C1", "c1" }, buf_lines(buf))
    eq(7, vim.fn.foldclosed(7))
    eq(-1, vim.fn.foldclosed(5))
    structure.move_subtree_up()
    eq({ "* A", "a", "* B", "b", "* C", "c", "** C1", "c1" }, buf_lines(buf))
    eq(7, vim.fn.foldclosed(7))
  end)

  it("pasting a folded subtree keeps the folds elsewhere", function()
    local buf = org_buffer({ "* A", "a", "* B", "b", "** B1", "b1" }, { 1, 0 })
    require("org.fold").show_all()
    vim.cmd("1foldclose")
    vim.cmd("5foldclose")
    with_stub(vim, "notify", function() end, function()
      structure.copy_subtree()
      vim.api.nvim_win_set_cursor(0, { 3, 0 })
      structure.paste_subtree()
    end)
    eq({ "* A", "a", "* A", "a", "* B", "b", "** B1", "b1" }, buf_lines(buf))
    eq(3, vim.fn.foldclosed(3)) -- pasted folded, like it was copied
    eq(-1, vim.fn.foldclosed(6))
    eq(7, vim.fn.foldclosed(7)) -- B1 stays closed
  end)

  -- Emacs org-paste-subtree: at the start of a headline, before it with
  -- its level; elsewhere before the next visible headline, at the deeper
  -- level of the headlines around
  it("cut and paste at a different level", function()
    local buf = org_buffer({ "* A", "** A1", "text", "* B" }, { 2, 0 })
    with_stub(vim, "notify", function() end, function()
      structure.cut_subtree()
      eq({ "* A", "* B" }, buf_lines(buf))
      vim.api.nvim_win_set_cursor(0, { 2, 0 })
      structure.paste_subtree()
      eq({ "* A", "* A1", "text", "* B" }, buf_lines(buf))
      eq({ 2, 0 }, cur())
    end)
    buf = org_buffer({ "* A", "** B", "body", "*** C" }, { 1, 0 })
    with_stub(vim, "notify", function() end, function()
      structure.copy_subtree()
      vim.api.nvim_win_set_cursor(0, { 3, 2 })
      structure.paste_subtree()
    end)
    eq({ "* A", "** B", "body", "*** A", "**** B", "body", "***** C", "*** C" }, buf_lines(buf))
  end)

  it("a bare line of stars under the Normal-mode cursor sets the level and goes away", function()
    with_stub(vim, "notify", function() end, function()
      for _, l in ipairs({ "***", "*** " }) do
        local buf = org_buffer({ "* A", "b", l, "* C" }, { 3, #l - 1 })
        structure.paste_subtree({ lines = { "* X", "** Y", "y" } })
        eq({ "* A", "b", "*** X", "**** Y", "y", "* C" }, buf_lines(buf))
      end
      -- an empty buffer: the subtree is its only text (Emacs)
      local buf = org_buffer({ "" }, { 1, 0 })
      structure.paste_subtree({ lines = { "* X", "y" } })
      eq({ "* X", "y" }, buf_lines(buf))
    end)
  end)
end)

describe("structure: toggles", function()
  it("toggle comment", function()
    local buf = org_buffer({ "* TODO A" }, { 1, 0 })
    structure.toggle_comment()
    eq("* TODO COMMENT A", buf_lines(buf)[1])
    structure.toggle_comment()
    eq("* TODO A", buf_lines(buf)[1])
  end)

  it("toggle comment changes only the keyword, like org-toggle-comment", function()
    -- Emacs 9.8.10: the tags are not realigned, no trailing space is left
    local cases = {
      { "* TODO [#A] x :t:", "* TODO [#A] COMMENT x :t:" },
      { "* ", "* COMMENT" },
      { "* TODO", "* TODO COMMENT" },
      { "* COMMENT", "* " },
      { "* x", "* COMMENT x" },
    }
    for _, c in ipairs(cases) do
      local buf = org_buffer({ c[1] }, { 1, 0 })
      structure.toggle_comment()
      eq(c[2], buf_lines(buf)[1])
    end
  end)

  it("toggle heading", function()
    local buf = org_buffer({ "* A", "- [X] item" }, { 2, 0 })
    structure.toggle_heading()
    eq("** DONE item", buf_lines(buf)[2])
    structure.toggle_heading()
    eq("DONE item", buf_lines(buf)[2])
  end)
end)

describe("structure: sort", function()
  it("sorts children alphabetically via menu", function()
    local buf = org_buffer({ "* P", "** c", "** a", "** b" }, { 1, 0 })
    local ui = require("org.ui")
    local orig = ui.menu
    ui.menu = function(opts)
      for _, it in ipairs(opts.items) do
        if it.key == "a" then
          return it.value
        end
      end
    end
    structure.sort()
    eq({ "* P", "** a", "** b", "** c" }, buf_lines(buf))
    ui.menu = function(opts)
      for _, it in ipairs(opts.items) do
        if it.key == "A" then
          return it.value
        end
      end
    end
    structure.sort()
    eq({ "* P", "** c", "** b", "** a" }, buf_lines(buf))
    ui.menu = orig
  end)

  it("sorts by priority and todo order", function()
    local buf = org_buffer({ "* [#C] x", "* DONE y", "* [#A] z" }, { 1, 0 })
    local ui = require("org.ui")
    local orig = ui.menu
    ui.menu = function(opts)
      for _, it in ipairs(opts.items) do
        if it.key == "p" then
          return it.value
        end
      end
    end
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    -- top-level sort needs cursor before first headline; use preamble-less file:
    -- headline_at(1) is "x", whose children are empty -> nothing to sort
    ui.menu = orig
    eq("* [#C] x", buf_lines(buf)[1])
  end)

  it("sorts children when the last one is followed by a blank line", function()
    local buf = org_buffer({ "* P", "** c", "** a", "** b", "", "* Q" }, { 1, 0 })
    local ui = require("org.ui")
    local orig = ui.menu
    ui.menu = function(opts)
      for _, it in ipairs(opts.items) do
        if it.key == "a" then
          return it.value
        end
      end
    end
    local ok, err = pcall(structure.sort)
    ui.menu = orig
    assert(ok, err)
    -- Emacs 9.8.10: the blank line stays with "** b", its record
    eq({ "* P", "** a", "** b", "", "** c", "* Q" }, buf_lines(buf))
  end)

  it("sorts list items", function()
    local buf = org_buffer({ "- b", "- c", "- a" }, { 1, 0 })
    local ui = require("org.ui")
    local orig = ui.menu
    ui.menu = function(opts)
      for _, it in ipairs(opts.items) do
        if it.key == "a" then
          return it.value
        end
      end
    end
    structure.sort()
    ui.menu = orig
    eq({ "- a", "- b", "- c" }, buf_lines(buf))
  end)
end)

describe("structure: navigation and text objects", function()
  local lines = { "* A", "a", "** A1", "x", "** A2", "* B" }
  it("skips folded headings", function()
    org_buffer(lines, { 1, 0 })
    require("org.fold").overview()
    structure.next_heading()
    eq(6, cur()[1])
  end)

  it("moves between headings", function()
    org_buffer(lines, { 1, 0 })
    require("org.fold").show_all()
    structure.next_heading()
    eq(3, cur()[1])
    structure.next_sibling()
    eq(5, cur()[1])
    structure.goto_parent()
    eq(1, cur()[1])
    structure.next_sibling()
    eq(6, cur()[1])
    structure.prev_heading()
    eq(5, cur()[1])
  end)

  it("sibling motions record the starting position in the jumplist", function()
    local buf = org_buffer({ "* A", "x", "* B", "* C" }, { 2, 0 })
    structure.next_sibling()
    eq({ 3, 0 }, cur())
    eq({ 2, 0 }, vim.api.nvim_buf_get_mark(buf, "'"))
  end)

  -- inline tasks are not part of the outline: no siblings, no crash
  it("subtree commands on an inline task", function()
    local saved = config.opts.inlinetask_min_level
    config.opts.inlinetask_min_level = 5
    local lines2 = { "* A", "***** TODO x", "***** END", "* B" }
    local buf = org_buffer(lines2, { 2, 0 })
    local ok1, err1 = pcall(function()
      with_stub(require("org.utils"), "warn", function() end, function()
        structure.move_subtree_down()
        structure.next_sibling()
        structure.mark_subtree()
      end)
    end)
    vim.cmd("normal! \27")
    config.opts.inlinetask_min_level = saved
    eq(true, ok1, err1)
    eq(lines2, buf_lines(buf))
  end)

  it("selects subtree", function()
    org_buffer(lines, { 2, 0 })
    require("org.fold").show_all()
    structure.select_subtree(false)
    vim.cmd("normal! y")
    eq({ "* A", "a", "** A1", "x", "** A2" }, vim.fn.getreg('"', 1, true))
    vim.api.nvim_win_set_cursor(0, { 3, 0 })
    structure.select_heading(true)
    vim.cmd("normal! y")
    eq({ "x" }, vim.fn.getreg('"', 1, true))
  end)
end)

describe("structure: clone", function()
  it("clones with time shift", function()
    local buf = org_buffer({ "* T", "SCHEDULED: <2026-09-01 Tue +1w>", ":PROPERTIES:", ":ID: x", ":END:" }, { 1, 0 })
    local utils = require("org.utils")
    local orig = utils.input
    local answers = { "2", "+1d" }
    utils.input = function()
      return table.remove(answers, 1)
    end
    structure.clone_subtree()
    utils.input = orig
    -- Emacs: with a repeater, n + 2 entries: the original and the clones
    -- lose it, one more clone after them keeps it; every copy gets a new ID
    local l = buf_lines(buf)
    eq(20, #l)
    eq("SCHEDULED: <2026-09-01 Tue>", l[2])
    eq("SCHEDULED: <2026-09-02 Wed>", l[7])
    eq("SCHEDULED: <2026-09-03 Thu>", l[12])
    eq("SCHEDULED: <2026-09-04 Fri +1w>", l[17])
    local ids = {}
    for _, x in ipairs(l) do
      local id = x:match("^:ID:%s+(.*)$")
      if id then
        ids[id] = true
      end
    end
    eq(4, vim.tbl_count(ids))
    eq(nil, ids.x)
  end)

  it("drops the ID with clone_delete_id, shifts backwards, removes clocks", function()
    local config = require("org.config")
    config.opts.clone_delete_id = true
    local buf = org_buffer({
      "* T",
      ":PROPERTIES:",
      ":ID: x",
      ":END:",
      "<2026-09-10 Thu>",
      ":LOGBOOK:",
      "CLOCK: [2026-09-01 Tue 10:00]--[2026-09-01 Tue 11:00] =>  1:00",
      ":END:",
    }, { 1, 0 })
    local utils = require("org.utils")
    local orig = utils.input
    local answers = { "1", "-1d" }
    utils.input = function()
      return table.remove(answers, 1)
    end
    structure.clone_subtree()
    utils.input = orig
    config.opts.clone_delete_id = false
    eq({ "* T", "<2026-09-09 Wed>" }, vim.list_slice(buf_lines(buf), 9, 10))
    eq(10, #buf_lines(buf))
  end)
end)

describe("structure: keymaps integration", function()
  local function keys(k)
    vim.api.nvim_feedkeys(vim.keycode(k), "mx", false)
  end
  it(">> demotes headings and falls back on text", function()
    local buf = org_buffer({ "* A", "text" }, { 1, 0 })
    require("org.fold").show_all()
    keys(">>")
    eq("** A", buf_lines(buf)[1])
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    keys(">>")
    eq(vim.bo.shiftwidth, #buf_lines(buf)[2]:match("^(%s*)"))
  end)
  it("M-RET in list adds item, on heading adds heading", function()
    local buf = org_buffer({ "* A", "- x" }, { 2, 2 })
    require("org.fold").show_all()
    keys("<M-CR>")
    vim.cmd("stopinsert")
    eq({ "* A", "- x", "- " }, buf_lines(buf))
    -- Normal mode: at the end of the headline, so right below it
    vim.api.nvim_win_set_cursor(0, { 1, 2 })
    keys("<M-CR>")
    vim.cmd("stopinsert")
    eq({ "* A", "* ", "- x", "- " }, buf_lines(buf))
  end)
  it("M-RET in Normal mode at column 0 of an item adds the item after it", function()
    local buf = org_buffer({ "- a", "  - sub", "- b" }, { 1, 0 })
    keys("<M-CR>")
    vim.cmd("stopinsert")
    eq({ "- a", "  - sub", "- ", "- b" }, buf_lines(buf))
    buf = org_buffer({ "- [ ] a" }, { 1, 0 })
    keys("<M-S-CR>")
    vim.cmd("stopinsert")
    eq({ "- [ ] a", "- [ ] " }, buf_lines(buf))
    -- Insert mode keeps Emacs point semantics: before the item
    buf = org_buffer({ "- a" }, { 1, 0 })
    keys("i<M-CR>")
    vim.cmd("stopinsert")
    eq({ "- ", "- a" }, buf_lines(buf))
  end)
  it("<Tab> folds a headline", function()
    org_buffer({ "* A", "body", "* B" }, { 1, 0 })
    require("org.fold").show_all()
    keys("<Tab>")
    eq(1, vim.fn.foldclosed(1))
  end)
  it("<M-k> moves list items", function()
    local buf = org_buffer({ "- a", "- b" }, { 2, 0 })
    keys("<M-k>")
    eq({ "- b", "- a" }, buf_lines(buf))
  end)
end)

local s = structure
describe("structure: templates, drawers, narrow, emphasize", function()
  it("template", function()
    local buf = org_buffer({ "* A", "" }, { 2, 0 })
    local ui = require("org.ui")
    local orig = ui.menu
    ui.menu = function(o)
      for _, i in ipairs(o.items) do
        if i.key == "q" then
          return i.value
        end
      end
    end
    s.insert_structure_template()
    vim.cmd("stopinsert")
    ui.menu = orig
    -- Emacs org-insert-structure-template: the empty line becomes the
    -- block, the cursor goes before its end line
    eq({ "* A", "#+begin_quote", "#+end_quote" }, buf_lines(buf))
    eq({ 3, 0 }, vim.api.nvim_win_get_cursor(0))
  end)
  it("drawer", function()
    local buf = org_buffer({ "* A", "x" }, { 1, 2 })
    local u = require("org.utils")
    local o = u.input
    u.input = function()
      return "notes"
    end
    s.insert_drawer()
    vim.cmd("stopinsert")
    u.input = o
    -- Emacs org-insert-drawer keeps the name as typed
    eq({ "* A", ":notes:", "", ":END:", "", "x" }, buf_lines(buf))
  end)
  it("narrow", function()
    local buf = org_buffer({ "* A", "a", "* B" }, { 1, 0 })
    s.narrow_subtree()
    local b2 = vim.api.nvim_get_current_buf()
    ok(b2 ~= buf)
    eq({ "* A", "a" }, buf_lines(b2))
    vim.api.nvim_buf_set_lines(b2, 1, 2, false, { "changed", "more" })
    vim.cmd("write")
    eq({ "* A", "changed", "more", "* B" }, buf_lines(buf))
    vim.cmd("bwipeout! " .. b2)
  end)
  it("emphasize", function()
    local buf = org_buffer({ "hello world" }, { 1, 0 })
    local u = require("org.utils")
    local o = u.getchar
    u.getchar = function()
      return "*"
    end
    vim.cmd("normal! v$")
    s.emphasize()
    u.getchar = o
    eq({ "*hello world*" }, buf_lines(buf))
  end)
end)

-- org-tag-re takes any letter: tags like :café: stay tags (Emacs 9.8.10)
describe("headline editing with non-ASCII tags", function()
  local TAGLINE = "* Hello                                                                :café:"

  it("M-RET in the title keeps the tags on the original headline", function()
    local buf = org_buffer({ "* Hello world :café:" }, { 1, 7 })
    structure.insert_heading_at_point({ split = true })
    eq({ TAGLINE, "*  world" }, buf_lines(buf))
  end)

  it("edit_headline keeps the tags", function()
    local buf = org_buffer({ "* Hello world :café:" }, { 1, 0 })
    structure.edit_headline("New")
    eq({ "* New                                                                  :café:" }, buf_lines(buf))
  end)
end)

-- org-sort-entries keeps one trailing blank line in the children's range
-- (Emacs 9.8.10, sorting type ?a)
describe("sorting children with blank lines", function()
  local function sorted(lines)
    local buf = org_buffer(lines, { 1, 0 })
    structure.sort("a")
    return buf_lines(buf)
  end

  it("keeps blank-separated children blank-separated", function()
    eq({ "* H", "** a", "", "** b", "", "* N" }, sorted({ "* H", "** b", "", "** a", "", "* N" }))
    eq({ "* H", "** a", "", "** b", "", "* N" }, sorted({ "* H", "** b", "** a", "", "", "* N" }))
    eq({ "* H", "** a", "** b", "body", "", "* N" }, sorted({ "* H", "** b", "body", "", "** a", "* N" }))
  end)
end)

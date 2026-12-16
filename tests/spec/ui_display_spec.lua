-- What org buffers look like beyond the faces of the parser highlighter
-- (ui_highlight_*_spec.lua): checkbox icons, pretty entities, indent mode,
-- the buffer setup, and the Vim syntax of src block languages without a
-- tree-sitter parser (the regions org.syntax still defines).
local hl = require("tests.helpers.highlighter")

--- An org file opened with :edit (setup that reads the file).
local function edit(lines)
  local f = vim.fn.tempname() .. ".org"
  vim.fn.writefile(lines, f)
  vim.cmd("edit! " .. f)
  return vim.api.nvim_get_current_buf()
end

--- Screen text of rows 1..n.
local function screen(n)
  local out = {}
  for r = 1, n do
    local s = {}
    for c = 1, vim.o.columns do
      s[#s + 1] = vim.fn.screenstring(r, c)
    end
    out[r] = (table.concat(s):gsub("%s+$", ""))
  end
  return out
end

describe("ui decorations: checkboxes", function()
  it("draws checkbox icons as org.lists reads the item", function()
    local saved = require("org.config").opts.ui.checkboxes
    require("org.config").opts.ui.checkboxes = { "U", "P", "C" }
    vim.o.columns = 60
    edit({ "- [@3] [X] counter box", "- [ ]no space", "- [x] lower", "- [ ] plain" })
    vim.cmd("redraw!")
    local s = screen(4)
    require("org.config").opts.ui.checkboxes = saved
    eq("- [@3] [C] counter box", s[1])
    eq("- [ ]no space", s[2])
    eq("- [x] lower", s[3])
    eq("- [U] plain", s[4])
  end)
end)

describe("ui decorations: pretty entities", function()
  local saved
  before_each(function()
    saved = require("org.config").opts.ui.pretty_entities
    require("org.config").opts.ui.pretty_entities = true
    vim.o.columns = 80
  end)
  after_each(function()
    require("org.config").opts.ui.pretty_entities = saved
  end)

  local function render(lines)
    edit(lines)
    vim.wo.foldenable = false
    vim.api.nvim_win_set_cursor(0, { #lines, 0 })
    vim.cmd("redraw!")
    return screen(#lines)
  end

  it("follows #+OPTIONS: ^:{} for sub- and superscripts", function()
    local s = render({ "#+OPTIONS: ^:{}", "snake_case x^2 a_{i}", "" })
    eq("snake_case x^2 aᵢ", s[2])
    s = render({ "#+OPTIONS: toc:nil ^:nil", "snake_case x^2", "" })
    eq("snake_case x^2", s[2])
  end)

  it("doesn't raise scripts in property names, links, footnotes, tags, emphasis and comments", function()
    local s = render({
      "* Head :tag_x:",
      ":PROPERTIES:",
      ":CUSTOM_ID: abc",
      ":END:",
      "file:my_notes.org",
      "see[fn:my_note]",
      "*e_f* /g_h/",
      "# a_b",
      "a=b x^2 c=d",
      "",
    })
    eq("* Head :tag_x:", s[1])
    eq(":CUSTOM_ID: abc", s[3])
    eq("file:my_notes.org", s[5])
    eq("see[fn:my_note]", s[6])
    eq("*e_f* /g_h/", s[7])
    eq("# a_b", s[8])
    eq("a=b x² c=d", s[9])
  end)

  it("shows entities in quote and verse blocks, not in src blocks", function()
    local s = render({
      "#+begin_quote",
      "\\alpha x^2",
      "#+end_quote",
      "#+begin_src text",
      "\\beta",
      "#+end_src",
      "",
    })
    eq("α x²", s[2])
    eq("\\beta", s[5])
  end)

  -- org-fontify-entities tries \there4, \sup1-3 and \frac12-style names
  -- before a run of letters, when no letter follows them
  it("shows \\sup2, \\there4 and \\frac12 before the letters of the name", function()
    local s = render({ "\\sup2 \\sup1x \\there4 \\frac12 \\frac34{} \\frac32", "" })
    eq("² ⊃1x ∴ ½ ¾ \\frac32", s[1])
  end)

  -- org-fontify-entities skips comment lines only (org-at-comment-p)
  it("shows entities in emphasis, verbatim, link descriptions, keywords and property drawers", function()
    local s = render({
      "* H \\alpha",
      ":PROPERTIES:",
      ":P_\\beta: x",
      ":END:",
      "#+TITLE: \\alpha",
      "*\\alpha* and /x \\beta y/ =\\gamma=",
      "[[https://x.org][\\gamma]] and [[https://x.org/\\alpha][d]]",
      "# \\alpha",
      "",
    })
    eq("* H α", s[1])
    eq(":P_β: x", s[3])
    eq("#+TITLE: α", s[5])
    eq("*α* and /x β y/ =γ=", s[6])
    ok(s[7]:find("γ", 1, true) and not s[7]:find("α", 1, true), s[7])
    eq("# \\alpha", s[8])
  end)

  it("measures entities in link descriptions and verbatim as their character", function()
    local buf = edit({ "x" })
    local o = vim.tbl_extend("force", require("org.ui").conceal_opts(buf), { entities = true, emphasis = true })
    eq("γ and α ² ⊃", require("org.ui").visible_text("[[https://x.org][\\gamma]] and =\\alpha= \\sup2 \\sup", o))
  end)
end)

describe("ui decorations: indent mode", function()
  local function inline_marks(buf, row)
    local ns = vim.api.nvim_get_namespaces()["org.decorations.inline"]
    return vim.api.nvim_buf_get_extmarks(buf, ns, { row or 0, 0 }, { row or -1, -1 }, { details = true })
  end

  it("prefixes empty lines too", function()
    vim.o.columns = 60
    local buf = edit({ "#+STARTUP: indent", "* A", "** B", "body", "", "more" })
    vim.cmd("redraw!")
    local width = 0
    for _, m in ipairs(inline_marks(buf, 4)) do
      for _, c in ipairs(m[4].virt_text or {}) do
        width = width + vim.fn.strdisplaywidth(c[1])
      end
    end
    eq(4, width)
  end)

  it("removes the prefixes after a reload with #+STARTUP: noindent", function()
    local f = vim.fn.tempname() .. ".org"
    vim.fn.writefile({ "#+STARTUP: indent", "* A", "text1", "** B", "body" }, f)
    vim.cmd("edit! " .. f)
    vim.cmd("redraw!")
    ok(#inline_marks(0) > 0)
    vim.fn.writefile({ "#+STARTUP: noindent", "* A", "text1", "** B", "body" }, f)
    vim.cmd("edit!")
    vim.cmd("redraw!")
    require("org.files").get_buffer(0)
    vim.cmd("redraw!")
    eq(0, #inline_marks(0))
  end)

  it("doesn't decorate rows hidden in a closed fold", function()
    local lines = { "#+STARTUP: indent", "* A" }
    for i = 1, 2000 do
      lines[#lines + 1] = "text line " .. i
    end
    lines[#lines + 1] = "* B"
    local buf = edit(lines)
    vim.wo.foldenable = true
    vim.cmd("2")
    vim.cmd("normal! zM")
    vim.cmd("redraw!")
    vim.api.nvim_buf_set_text(buf, 1, 3, 1, 3, { "x" })
    vim.cmd("redraw")
    ok(#inline_marks(buf) < 100, #inline_marks(buf))
  end)
end)

describe("ui buffer setup", function()
  it("sets concealing for org windows only", function()
    vim.cmd("enew!")
    vim.o.conceallevel, vim.o.concealcursor = 0, ""
    edit({ "* Head [[https://x.com][desc]]", "body" })
    eq(2, vim.wo.conceallevel)
    eq(0, vim.go.conceallevel)
    eq("", vim.go.concealcursor)
    vim.cmd("enew!")
    eq(0, vim.wo.conceallevel)
    eq("", vim.wo.concealcursor)
  end)

  it("undoes the org setup when the filetype changes", function()
    edit({ "* TODO Head", "body", "** sub", "text" })
    local undo = vim.b.undo_ftplugin or ""
    ok(not undo:match("^%s*|"), undo)
    local out = vim.api.nvim_exec2("set ft=org", { output = true }).output
    ok(not out:find("TODO Head", 1, true), out)
    vim.cmd("set ft=text")
    ok(not vim.wo.foldexpr:find("org"), vim.wo.foldexpr)
    ok(not vim.bo.indentexpr:find("org"), vim.bo.indentexpr)
    local m = vim.fn.maparg("<Tab>", "n", false, true)
    ok(not (m.desc and m.desc:find("org")), m.desc)
    vim.cmd("set ft=org")
    eq("v:lua.require'org.fold'.foldexpr(v:lnum)", vim.wo.foldexpr)
  end)

  describe("once the filetype is no longer org", function()
    with_config({ use_speed_commands = true, display_custom_times = true })

    it("drops the buffer's org autocommands", function()
      local buf = org_buffer({ "* item <2024-01-01 Mon>", "| a |" }, { 1, 0 })
      local function groups()
        local out = {}
        for _, ac in ipairs(vim.api.nvim_get_autocmds({ buffer = buf })) do
          -- (org.syntax.N belongs to the syntax script, which checks
          -- b:current_syntax itself)
          if ac.group_name and ac.group_name:match("^org") and not ac.group_name:match("^org%.syntax%.") then
            out[ac.group_name] = true
          end
        end
        return vim.tbl_keys(out)
      end
      ok(#groups() > 0)
      vim.bo[buf].filetype = "markdown"
      eq({}, groups())
      eq({}, vim.api.nvim_buf_get_extmarks(buf, vim.api.nvim_create_namespace("org.timestamps.custom"), 0, -1, {}))
    end)

    it("runs no speed command and doesn't realign a table as Org's", function()
      local buf = org_buffer({ "* item", "| a | bb |", "|---|---|", "| ccc | d |" }, { 1, 0 })
      vim.bo[buf].filetype = "markdown"
      -- `t` at the start of a heading is org's TODO speed command
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("it<Esc>", true, false, true), "xt", false)
      vim.api.nvim_win_set_cursor(0, { 4, 0 })
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("A <Esc>", true, false, true), "xt", false)
      eq({ "t* item", "| a | bb |", "|---|---|", "| ccc | d | " }, buf_lines(buf))
    end)
  end)
end)

describe("ui: src block languages", function()
  -- Emacs shows a block as typed: the json syntax doesn't hide quotes in
  -- it (g:vim_json_conceal), markdown's no emphasis markers
  -- (g:markdown_syntax_conceal), and the user's own setting stays
  it("includes json and markdown without their concealing", function()
    vim.g.vim_json_conceal = 1
    org_buffer({
      "#+begin_src json",
      '{"answer": "yes"}',
      "#+end_src",
      "#+begin_src markdown",
      "some *stars* here",
      "#+end_src",
    })
    vim.wo.conceallevel = 2
    for c = 1, #'{"answer": "yes"}' do
      eq(0, vim.fn.synconcealed(2, c)[1])
    end
    for c = 1, #"some *stars* here" do
      eq(0, vim.fn.synconcealed(5, c)[1])
    end
    eq(1, vim.g.vim_json_conceal)
    eq(nil, vim.g.markdown_syntax_conceal)
    vim.g.vim_json_conceal = nil
  end)

  -- c.vim's `syn sync ccomment` used to replace org's syncing for the buffer
  it("keeps org's syncing with an included src language", function()
    edit({ "* H", "#+begin_src c", "int x;", "#+end_src" })
    local out = vim.api.nvim_exec2("syntax sync", { output = true }).output
    ok(not out:find("C%-style"), out)
    ok(out:find("orgSyncHeadline", 1, true), out)
  end)

  -- syntax/org.vim of Neovim defined its own orgBold for the whole buffer
  it("doesn't include Neovim's bundled org syntax for org src blocks", function()
    org_buffer({ "* Top", "** Second level", "*** Third", "#+begin_src org", ",* nested", "#+end_src" })
    for l = 2, 3 do
      for c = 1, l do
        ok(not hl.has(l, c, "orgbold"), l .. ":" .. c .. " " .. hl.groups(l, c))
      end
    end
  end)

  it("highlights c++ blocks as cpp and export blocks in their language", function()
    org_buffer({
      "#+begin_src c++",
      "class Foo { public: int x; };",
      "#+end_src",
      "#+begin_src C",
      "int y;",
      "#+end_src",
      "#+begin_export html",
      "<b>hi</b>",
      "#+end_export",
    })
    ok(hl.has(2, 1, "orgsrcblock_cpp"), hl.groups(2, 1))
    ok(hl.has(5, 1, "orgsrcblock_c"), hl.groups(5, 1))
    ok(hl.has(8, 2, "orgsrcblock_html"), hl.groups(8, 2))
  end)

  it("highlights a src block of a language added after the buffer was opened", function()
    local buf = edit({ "* H", "text" })
    vim.api.nvim_buf_set_lines(buf, 2, 2, false, { "#+begin_src python", "def f(): return 1", "#+end_src" })
    vim.cmd("doautocmd TextChanged")
    ok(hl.has(4, 1, "orgsrcblock_python"), hl.groups(4, 1))
    -- and another one after that
    vim.api.nvim_buf_set_lines(buf, 2, 2, false, { "#+begin_src lua", "local x = 1", "#+end_src" })
    vim.cmd("doautocmd TextChanged")
    ok(hl.has(4, 1, "orgsrcblock_lua"), hl.groups(4, 1))
  end)
end)

describe("ui decorations: conceal-aware wrap", function()
  local has_conceal_provider = (vim.api --[[@as table]])["nvim__buf_set_conceal_provider"] ~= nil

  local function need_conceal_wrap()
    if not has_conceal_provider then
      error({ skip = "requires Neovim 0.13 conceal-aware 'wrap'" }, 0)
    end
  end

  local function row_height(row)
    return vim.api.nvim_win_text_height(0, { start_row = row, end_row = row }).all
  end

  after_each(function()
    pcall(vim.cmd, "silent! %bwipeout!")
  end)

  it("wraps lines with concealed links at their visible width", function()
    need_conceal_wrap()
    local width = vim.api.nvim_win_get_width(0)
    local url = "https://example.com/" .. string.rep("a", width + 20)
    org_buffer({ "see [[" .. url .. "][short]] end", "cursor" }, { 2, 0 })
    vim.wo.wrap = true
    vim.wo.conceallevel = 2
    vim.cmd("redraw!")
    eq(1, row_height(0))
    vim.wo.conceallevel = 0
    vim.cmd("redraw!")
    ok(row_height(0) >= 2, "unconcealed link should wrap across multiple rows")
    vim.wo.conceallevel = 2
    vim.cmd("redraw!")
    eq(1, row_height(0))
  end)

  it("reflows after edits, undo, redo, and toggling descriptive links", function()
    need_conceal_wrap()
    local width = vim.api.nvim_win_get_width(0)
    local url = "https://example.com/" .. string.rep("a", width + 20)
    local line = "see [[" .. url .. "][short]] end"
    org_buffer({ line, "cursor" }, { 2, 0 })
    vim.wo.wrap = true
    vim.wo.conceallevel = 2
    vim.cmd("redraw!")
    eq(1, row_height(0))

    -- Toggling descriptive links expands and collapses wrapped height
    require("org.links").toggle_link_display()
    vim.cmd("redraw!")
    ok(row_height(0) >= 2, "literal link display should wrap")
    require("org.links").toggle_link_display()
    vim.cmd("redraw!")
    eq(1, row_height(0))

    -- Breaking the link via edit, then undo and redo
    vim.o.undolevels = vim.o.undolevels
    local close_col = line:find("]]", 1, true) - 1
    vim.api.nvim_win_set_cursor(0, { 1, close_col })
    vim.cmd("normal! xx")
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    vim.cmd("redraw!")
    ok(row_height(0) >= 2, "broken link should wrap across multiple rows")

    vim.cmd("silent undo")
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    vim.cmd("redraw!")
    eq(1, row_height(0))

    vim.cmd("silent redo")
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    vim.cmd("redraw!")
    ok(row_height(0) >= 2, "redone broken link should wrap again")

    vim.cmd("silent undo")
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    vim.cmd("redraw!")
    eq(1, row_height(0))
  end)

  it("invalidates multi-line links, nowrap edits, and detached buffers", function()
    need_conceal_wrap()
    local width = vim.api.nvim_win_get_width(0)
    local url = "https://example.com/" .. string.rep("a", width + 20)
    local buf = org_buffer({ "see [[" .. url .. "][part one", "part two]] end", "cursor" }, { 3, 0 })
    vim.wo.wrap = true
    vim.wo.conceallevel = 2
    vim.cmd("redraw!")
    eq(1, row_height(0))

    -- Removing ]] on line 2 un-conceals line 1
    vim.o.undolevels = vim.o.undolevels
    vim.api.nvim_win_set_cursor(0, { 2, 8 })
    vim.cmd("normal! xx")
    vim.api.nvim_win_set_cursor(0, { 3, 0 })
    vim.cmd("redraw!")
    ok(row_height(0) >= 2, "breaking multi-line link on line 2 should unwrap line 1")

    vim.cmd("silent undo")
    vim.api.nvim_win_set_cursor(0, { 3, 0 })
    vim.cmd("redraw!")
    eq(1, row_height(0))

    -- Under nowrap, editing a row clears stale marks in org.decorations.conceal
    local ns_conceal = vim.api.nvim_get_namespaces()["org.decorations.conceal"]
    ok(ns_conceal ~= nil)
    vim.wo.wrap = false
    vim.api.nvim_buf_set_lines(buf, 0, 2, false, { "plain line one", "plain line two" })
    vim.cmd("redraw!")
    eq({}, vim.api.nvim_buf_get_extmarks(buf, ns_conceal, 0, -1, {}))

    -- Detaching clears conceal marks
    vim.wo.wrap = true
    vim.api.nvim_buf_set_lines(buf, 0, 1, false, { "see [[" .. url .. "][short]] end" })
    vim.cmd("redraw!")
    eq(1, row_height(0))
    vim.bo[buf].filetype = "text"
    vim.cmd("redraw!")
    eq({}, vim.api.nvim_buf_get_extmarks(buf, ns_conceal, 0, -1, {}))
  end)

  it("reflows lines with hidden emphasis markers", function()
    need_conceal_wrap()
    local deco = require("org.ui.decorations")
    local win = vim.api.nvim_get_current_win()
    local width = vim.api.nvim_win_get_width(win)
    local textoff = vim.fn.getwininfo(win)[1].textoff
    local avail = width - textoff
    -- Visible text fits on one row; adding 2 emphasis markers overflows by 1 column
    local body = string.rep("x", avail - 1)
    local buf = org_buffer({ "*" .. body .. "*", "cursor" }, { 2, 0 })
    vim.b[buf].org_hide_emphasis_markers = true
    deco.render(buf)
    vim.wo.wrap = true
    vim.wo.conceallevel = 2
    vim.cmd("redraw!")
    eq(1, row_height(0))

    vim.b[buf].org_hide_emphasis_markers = false
    deco.render(buf)
    vim.cmd("redraw!")
    eq(2, row_height(0))
  end)

  it("does not duplicate conceal marks in :Org inspect", function()
    local inspect = require("org.ui.inspect")
    local buf = org_buffer({ "see [[https://example.com][desc]]", "cursor" }, { 2, 0 })
    vim.wo.wrap = true
    vim.wo.conceallevel = 2
    vim.cmd("redraw!")
    for _, item in ipairs(inspect.at(buf, 0, 4)) do
      ok(item.source ~= "org.decorations.conceal", vim.inspect(item))
    end
  end)
end)

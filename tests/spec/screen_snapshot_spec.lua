-- Screen snapshots: what an org buffer looks like on screen, text and
-- highlight groups, compared with tests/fixtures/screen/*.txt. They catch
-- rendering bugs text-based specs miss (#118 stars drawn as bold markup,
-- #119 folded headlines losing their faces, #121 highlighting stopping
-- after a long line). ORG_UPDATE_SNAPSHOTS=1 rewrites the golden files;
-- see tests/screen.lua.
local Screen = require("tests.screen")

local screen

--- A child Neovim of `width` x `height` with org set up with `setup`.
local function new(setup, width, height, now)
  setup = setup or {}
  screen = Screen.new({ width = width or 60, height = height or 12, setup = setup, now = now })
  return screen
end

local HEADLINES = {
  "* TODO [#A] Level one :work:",
  "Body text of level one.",
  "** NEXT [#B] Level two :home:errand:",
  "*** DONE [#C] Level three",
  "**** Level four with [#A] priority :deep:",
  "***** TODO Level five",
  "* COMMENT A commented headline",
}

describe("screen snapshot", function()
  after_each(function()
    if screen then
      screen:close()
      screen = nil
    end
  end)

  it("headline levels 1-5 with TODO keywords, priorities and tags", function()
    new({ todo_keywords = { "TODO", "NEXT", "|", "DONE" } })
    screen:org(HEADLINES)
    screen:expect("headlines")
  end)

  -- #118: the stars of a level 3+ headline aren't bold markup
  local EMPHASIS = {
    "* *bold* one",
    "** *bold* two",
    "*** *bold* three",
    "**** /italic/ and *bold* four",
    "***** _under_ =verbatim= ~code~ +strike+ five",
    "Body with *bold*, /italic/ and =verbatim=.",
  }

  it("inline tasks with #+STARTUP: odd (29 stars; 15 stars is a level 8 headline)", function()
    new({ inlinetask_min_level = 15 }, 60, 8)
    screen:org({
      "#+STARTUP: odd",
      "* Level one",
      string.rep("*", 15) .. " TODO Level eight",
      string.rep("*", 29) .. " TODO Task :t:",
      "Task body.",
      string.rep("*", 29) .. " END",
      "Text.",
    })
    screen:expect("inlinetask_odd")
  end)

  it("emphasis next to headline stars", function()
    new()
    screen:org(EMPHASIS)
    screen:expect("emphasis_stars")
  end)

  it("emphasis next to headline stars with hide_emphasis_markers", function()
    new({ ui = { hide_emphasis_markers = true } })
    screen:org(EMPHASIS)
    screen:expect("emphasis_stars_hidden")
  end)

  it("emphasis next to headline bullets with hide_emphasis_markers", function()
    new({ ui = { hide_emphasis_markers = true, bullets = { "◉", "○", "✸", "✿" } } })
    screen:org(EMPHASIS)
    screen:expect("emphasis_bullets_hidden")
  end)

  -- (|org-highlighter|): the emphasis groups drawn by the decorations over
  -- the headline faces
  it("emphasis drawn by the parser highlighter", function()
    new({ ui = { hide_emphasis_markers = true } })
    screen:org(EMPHASIS)
    screen:expect("emphasis_parser_hidden")
  end)

  it("links, overlapping markup and verbatim drawn by the parser highlighter", function()
    new({ ui = { hide_emphasis_markers = true } }, 60, 8)
    screen:org({
      "See [[https://orgmode.org][the *Org* site]] and *[[a]]*.",
      "Overlap: *a /b* c/ and =v *no*= raw.",
      "=[[x][y]]= shows the link, ~*b*~ the stars.",
      "# comment *no* [[c][link]]",
      "#+begin_src lua",
      "x = *a* -- [[l]]",
      "#+end_src",
    })
    screen:expect("emphasis_parser_objects")
  end)

  it("markup past 'synmaxcol' drawn by the parser highlighter", function()
    new({ ui = {} }, 60, 6)
    screen:org({ string.rep("x", 3100) .. " *bold* end", "next line *bold*" })
    screen:cmd("setlocal nowrap")
    screen:input("$")
    screen:expect("emphasis_parser_long_line")
  end)

  -- the body of an org src block drawn as Org on the block's face, with
  -- nothing hidden (org-src-font-lock-fontify-block with org-mode)
  it("an org src block drawn as Org by the parser highlighter", function()
    new({ ui = { hide_emphasis_markers = true } }, 60, 10)
    screen:org({
      "#+begin_src org",
      ",* TODO An escaped headline",
      "#+TITLE: A title",
      "Some *bold* and [[https://orgmode.org][a link]].",
      "- [X] done <2026-10-01 Thu>",
      "| a | b |",
      "#+end_src",
      "Some *bold* and [[https://orgmode.org][a link]].",
    })
    screen:expect("org_src_parser")
  end)

  -- #119: a closed fold keeps the faces of its headline
  it("folded headlines keep their keyword, priority and tag faces", function()
    new({ todo_keywords = { "TODO", "NEXT", "|", "DONE" } })
    screen:org({
      "* TODO [#A] Folded task with [[https://orgmode.org][a link]] :work:",
      "Hidden body.",
      "** DONE Hidden child",
      "* NEXT *Bold* folded :home:",
      "Hidden body.",
      "* Open headline without body",
    })
    screen:cmd("normal! zM")
    screen:expect("folded_headlines")
  end)

  -- #121: highlighting goes on after a line of thousands of characters
  local LONG_PROSE = string.rep("I would like the board to be set to a certain color. *ok* ", 40):sub(1, 2000)
  local LONG_LINES = {
    "* TODO Long lines :tag:",
    "",
    LONG_PROSE,
    "",
    "- " .. LONG_PROSE .. ":: term",
    "",
    "** Prompt *bold* [[https://orgmode.org][link]]",
    "SCHEDULED: <2026-10-02 Fri>",
  }

  -- the long lines are drawn whole: their ends too
  it("highlights a 2000-character line and after it", function()
    new(nil, 60, 10)
    screen:org(LONG_LINES)
    screen:expect("long_line_parser")
    screen:cmd("normal! 3G1930|zs")
    screen:expect("long_line_parser_end")
  end)

  local SYNMAXCOL_LINES = {
    string.rep("word ", 20):sub(1, 96) .. " *starts here and* ends after",
    "plain text",
    "* Next *bold*",
  }

  -- the parser highlighter doesn't stop at 'synmaxcol'
  it("draws markup past a lowered 'synmaxcol'", function()
    new(nil, 60, 8)
    screen:org(SYNMAXCOL_LINES)
    screen:cmd("setlocal synmaxcol=110")
    screen:input("$")
    screen:expect("synmaxcol_lowered_parser")
  end)

  it("conceals link brackets and targets", function()
    new()
    screen:org({
      "* Links",
      "A [[https://orgmode.org][described link]] in text.",
      "A bare [[https://neovim.io]] link.",
      "A plain https://example.com/path link.",
      "A [[file:notes.org::*Heading][file link]] and <<target>>.",
      "A footnote[fn:1] and a radio <<<radio>>> target.",
    })
    screen:expect("links")
  end)

  -- a macro and a footnote reference opened above the window, over a
  -- keyword line and list items, are drawn on the rows shown; man: is a
  -- link only in brackets (as in Emacs without ol-man)
  it("draws a macro opened above the window", function()
    new(nil, 60, 6)
    screen:org({
      "para {{{m(a",
      "#+TITLE: over a keyword",
      "- item",
      "- item 2",
      "- item 3",
      "- b)}}} and [fn:: c",
      "#+KEY: v",
      "- item d] e",
      "plain man:printf(3) and [[man:ls]]",
    })
    screen:cmd([[exe "normal! 4\<C-e>"]])
    screen:expect("objects_above_window")
  end)

  it("lists and checkboxes", function()
    new()
    screen:org({
      "* Tasks [1/3] [33%]",
      "- [ ] open item",
      "- [X] done item",
      "- [-] partial item",
      "  1. ordered child",
      "  2) other child",
      "+ term :: description",
      "* Fancy",
      "- [ ] icon",
      "- [X] icon",
    })
    screen:expect("lists")
  end)

  it("checkbox icons", function()
    new({ ui = { checkboxes = { "☐", "◐", "☑" } } })
    screen:org({
      "- [ ] open item",
      "- [X] done item",
      "- [-] partial item",
    })
    screen:expect("checkbox_icons")
  end)

  it("the :Org tutor marks of exercises done and not yet done", function()
    new(nil, 60, 8)
    screen:org({
      "#+TITLE: Tutor",
      "* Lesson 1",
      "** 1.1 Finish a task",
      "*** DONE Buy milk",
      "** 1.2 Start a task",
      "*** Write a letter",
      "** 1.3 Read on",
    })
    screen:lua([[
      require("org.tutor").attach(0, {
        ["1.1"] = { heading = "Buy milk", todo = "DONE" },
        ["1.2"] = { heading = "Write a letter", todo = "TODO" },
      })
    ]])
    screen:expect("tutor_marks")
  end)

  it("the :Org tutor line naming the next lesson once every exercise is done", function()
    new(nil, 70, 8)
    screen:org({
      "#+TITLE: Tutor",
      "* Lesson 1",
      "** 1.1 Finish a task",
      "*** DONE Buy milk",
    })
    screen:lua([[
      require("org.tutor").attach(0, { ["1.1"] = { heading = "Buy milk", todo = "DONE" } }, "basics")
    ]])
    screen:expect("tutor_next_lesson")
  end)

  it("a transclusion edited inline, over its virtual lines", function()
    new({ extensions = { transclusion = { watch = false, edit = { window = "inline" } } } }, 80, 12)
    local path = screen:org({
      "* Transclusion example",
      "#+transclude: [[file:habits.org::*Read]] :level 2",
      "* Below",
      "Text below.",
    })
    screen:lua(
      [[
      local dir = ...
      vim.fn.writefile({
        "* TODO Read                                                         :phd:",
        "SCHEDULED: <2026-12-11 Fri .+1d/3d>",
        ":PROPERTIES:",
        ":STYLE:    habit",
        ":EFFORT:   1:00",
        ":END:",
      }, dir .. "/habits.org")
      vim.wo.number = true
      vim.cmd("edit!")
    ]],
      vim.fn.fnamemodify(path, ":h")
    )
    screen:input("2G<CR>")
    screen:expect("transclusion_edit_inline")
  end)

  it("a transclusion edited inline starts at the column of its virtual text, whatever the gutter", function()
    local inline = { watch = false, edit = { window = "inline" } }
    -- each setup, with the window options tried under it
    local cases = {
      {
        "default border",
        { extensions = { transclusion = inline } },
        {
          "",
          "number",
          "relativenumber numberwidth=7",
          "signcolumn=yes:2",
          "foldcolumn=3",
          "number statuscolumn=%18l\\ \\ ",
          "number signcolumn=yes:1 foldcolumn=2",
        },
      },
      {
        "no border",
        { extensions = { transclusion = vim.tbl_extend("force", inline, { border = "" }) } },
        { "number" },
      },
      {
        "a wider border",
        { extensions = { transclusion = vim.tbl_extend("force", inline, { border = "┃   " }) } },
        { "number" },
      },
      { "org-indent mode", { ui = { indent_mode = true }, extensions = { transclusion = inline } }, { "number" } },
    }
    -- 0-based screen column of the first cell of `needle` on 1-based screen row `row`
    local function col_of(row, needle)
      screen:snapshot()
      local cells = screen.grid[row]
      for c = 1, #cells - #needle + 1 do
        local t = {}
        for k = c, c + #needle - 1 do
          t[#t + 1] = cells[k][1]
        end
        if table.concat(t) == needle then
          return c - 1
        end
      end
      return -1
    end
    for _, case in ipairs(cases) do
      new(case[2], 80, 12)
      -- a flush keyword (screen row 3) and an indented one (row 6), each
      -- with two virtual lines below it
      local path = screen:org({
        "* Notes",
        "** Sub",
        "#+transclude: [[file:habits.org::*Read]] :level 2",
        "  #+transclude: [[file:habits.org::*Read]] :level 2",
        "* Below",
      })
      screen:lua(
        [[
        vim.fn.writefile({ "* TODO Read", "SCHEDULED: <2026-12-11 Fri>" }, ... .. "/habits.org")
        vim.cmd("edit!")
      ]],
        vim.fn.fnamemodify(path, ":h")
      )
      for _, wo in ipairs(case[3]) do
        screen:cmd("set number& relativenumber& numberwidth& signcolumn& foldcolumn& statuscolumn&")
        if wo ~= "" then
          screen:cmd("setlocal " .. wo)
        end
        for _, kw in ipairs({ { lnum = 3, row = 3 }, { lnum = 4, row = 6 } }) do
          local where = string.format("%s, %q, keyword on line %d", case[1], wo, kw.lnum)
          local virtual = col_of(kw.row + 1, "**")
          ok(virtual > 0, where)
          screen:input(kw.lnum .. "G<CR>")
          eq(virtual, col_of(kw.row + 1, "* T"), where)
          screen:input("<Esc>")
        end
      end
      screen:close()
      screen = nil
    end
  end)

  it("tables", function()
    new()
    screen:org({
      "#+NAME: scores",
      "| Name  | Score |",
      "|-------+-------|",
      "| Alice |    10 |",
      "| *Bob* |     7 |",
      "#+TBLFM: $2=$2+1",
    })
    screen:expect("table")
  end)

  -- (org-fontify-inline-src-blocks: the braces and body of an inline src
  -- block don't take the faces of the headline, table, comment or block
  -- they are in)
  it("inline src blocks", function()
    new()
    screen:org({
      "* TODO Run src_sh{echo hi} now :tag:",
      "| a | src_sh{in a table} | b |",
      "- term src_sh{x} :: a description",
      "# a comment src_sh{y} here",
      "#+begin_example",
      "an example src_sh{z} body",
      "#+end_example",
    })
    screen:expect("inline_src")
  end)

  it("source blocks", function()
    new()
    screen:org({
      "#+TITLE: Blocks",
      "#+begin_src lua :results output",
      'local x = "string" -- comment',
      "print(x)",
      "#+end_src",
      "#+begin_quote",
      "A *quote*.",
      "#+end_quote",
      ": fixed width",
      "# a comment",
    })
    screen:expect("blocks")
  end)

  -- org-fontify-quote-and-verse-blocks: the quote and verse bodies on
  -- OrgQuoteBlock / OrgVerseBlock, under their Org text
  it("quote and verse blocks with fontify_quote_and_verse_blocks", function()
    new({ ui = { fontify_quote_and_verse_blocks = true } })
    screen:org({
      "#+begin_quote",
      "A *quote* with =code=.",
      "#+end_quote",
      "#+begin_verse",
      "  A verse",
      "#+end_verse",
    })
    screen:expect("blocks_quote_verse")
  end)

  -- ui.highlight_latex_and_related "native": Vim's tex syntax in the
  -- fragments, over orgSrcBlock (org-src-font-lock-fontify-block "latex")
  it("LaTeX fragments and environments drawn natively", function()
    new({ ui = { highlight_latex_and_related = { "native", "entities" } } }, 60, 8)
    screen:org({
      "* Math",
      "Inline $x^2 + y_1$, \\(\\frac{a}{b}\\) and \\alpha here.",
      "\\begin{equation}",
      "E = mc^2 % energy",
      "\\end{equation}",
      "Not in =$verbatim$=.",
    })
    screen:expect("latex_native")
    -- a fragment typed in is drawn again with its new text
    screen:input("2G0f$a\\beta <Esc>")
    screen:expect("latex_native_typed")
  end)

  it("source blocks highlighted with tree-sitter", function()
    new()
    -- the parsers bundled with Neovim (lib/nvim/parser), which the child's
    -- runtimepath leaves out
    screen:lua([[
      local dir = vim.fs.normalize(vim.env.VIMRUNTIME .. "/../../../lib/nvim")
      if vim.uv.fs_stat(dir .. "/parser") then
        vim.opt.runtimepath:append(dir)
      end
    ]])
    screen:org({
      "* Code",
      "#+begin_src lua :results output",
      'local x = "string" -- comment',
      "print(x)",
      "#+end_src",
      "#+begin_src vim",
      "let g:done = 1",
      "#+end_src",
      "#+begin_src c",
      "int main(void) { return 0; }",
      "#+end_src",
    })
    screen:expect("blocks_treesitter")
  end)

  it("timestamps, planning and clocks", function()
    new()
    screen:org({
      "* TODO Planned",
      "DEADLINE: <2026-10-09 Fri> SCHEDULED: <2026-10-02 Fri 10:00 +1w>",
      ":LOGBOOK:",
      "CLOCK: [2026-10-01 Thu 09:00]--[2026-10-01 Thu 10:30] =>  1:30",
      ":END:",
      "Active <2026-10-02 Fri>, inactive [2026-10-01 Thu],",
      "range <2026-10-02 Fri>--<2026-10-04 Sun>.",
      "* DONE Closed",
      "CLOSED: [2026-10-01 Thu 18:00]",
    })
    screen:expect("timestamps")
  end)

  it("drawers folded when the file opens", function()
    -- Emacs leaves drawers open with showeverything, the default
    new({ startup_folded = "showall" })
    screen:org({
      "* Headline",
      ":PROPERTIES:",
      ":ID: 1234",
      ":CUSTOM: value",
      ":END:",
      ":LOGBOOK:",
      "- Note taken on [2026-10-01 Thu 09:00]",
      ":END:",
      "Body after the drawers.",
    })
    screen:expect("drawers_folded")
  end)

  it("VISIBILITY: all leaves drawers open under nohidedrawers", function()
    new()
    screen:org({
      "#+STARTUP: overview nohidedrawers",
      "* Headline",
      ":PROPERTIES:",
      ":VISIBILITY: all",
      ":END:",
      ":LOGBOOK:",
      "- Note taken on [2026-10-01 Thu 09:00]",
      ":END:",
      "Body after the drawers.",
      "* Folded",
      "Hidden body.",
    })
    screen:expect("visibility_all_drawers_open")
  end)

  it("a day agenda", function()
    local dir = vim.fn.tempname()
    vim.fn.mkdir(dir, "p")
    local file = dir .. "/agenda.org"
    vim.fn.writefile({
      "* TODO [#A] Call Alice :work:",
      "SCHEDULED: <2026-10-02 Fri 09:00>",
      "* NEXT Write report",
      "DEADLINE: <2026-10-02 Fri>",
      "* DONE Morning run :health:",
      "SCHEDULED: <2026-10-02 Fri 07:00>",
      "* Meeting",
      "<2026-10-02 Fri 14:00-15:00>",
      "* TODO Overdue thing",
      "SCHEDULED: <2026-09-30 Wed>",
    }, file)
    new({
      todo_keywords = { "TODO", "NEXT", "|", "DONE" },
      agenda_files = { file },
      org_directory = dir,
      agenda = { window = "only" },
    }, 70, 20, { year = 2026, month = 10, day = 2, hour = 10, min = 0 })
    screen:lua([[require("org.agenda").open_agenda({ span = "day" })]])
    screen:expect("agenda_day")
    vim.fn.delete(dir, "rf")
  end)

  it("a picker wider than its rows for its title and footer", function()
    -- the export dispatcher's # (insert template) picker: short rows, a
    -- longer title and footer that used to be cut off at the rows' width
    new(nil, 60, 14)
    screen:org({ "#+TITLE: Hello", "", "* A" })
    screen:input(" oe")
    screen:request("nvim_eval", "1")
    screen:input("#")
    screen:request("nvim_eval", "1")
    screen:expect("choose_title_footer")
    screen:input("<Esc>")
  end)

  it("a menu taller than the screen scrolls, and its footer says more is below", function()
    -- the export dispatcher at 80x24 used to cut off & and # with no sign
    -- of them; SPC scrolls to them, as in Emacs's dispatcher
    new(nil, 80, 24)
    screen:org({ "#+TITLE: Hello", "", "* A" })
    screen:input(" oe")
    screen:request("nvim_eval", "1")
    screen:expect("menu_overflow_top")
    screen:input(" ")
    screen:request("nvim_eval", "1")
    screen:expect("menu_overflow_end")
    screen:input("<Esc>")
  end)

  it("the fast tag selection menu and its footer", function()
    new(nil, 100, 14)
    screen:org({ "#+TAGS: work(w) home(h) errand(e)", "", "* TODO Task :work:" })
    screen:cmd("normal! G")
    screen:input("<C-c><C-q>")
    screen:request("nvim_eval", "1")
    screen:expect("fast_tag_selection")
    screen:input("<Esc>")
  end)

  it("a running src block: placeholder result and spinner", function()
    skip_on_windows("the block runs sh")
    -- one frame, and no redraw that could add the elapsed seconds
    new({ babel = { confirm_evaluate = false, async = true, spinner = { "*" }, spinner_interval = 600000 } }, 60, 8)
    screen:org({ "* Build", "#+begin_src sh :results output", "sleep 30; echo done", "#+end_src" })
    screen:lua([[
      require("org.babel").execute({ bufnr = 0, lnum = 2 })
      -- the placeholder id is random: show a fixed one
      vim.api.nvim_buf_set_lines(0, 6, 7, false, { ": 00000000-0000-4000-8000-000000000000" })
    ]])
    screen:expect("babel_running")
    screen:lua([[require("org.babel.jobs").cancel_all({ quiet = true })]])
  end)

  it("a running src block: its output so far below it", function()
    skip_on_windows("the block runs sh")
    -- no spinner timer: the header redraws only for output, within a second
    new({ babel = { confirm_evaluate = false, spinner = { "*" }, spinner_interval = 600000, live_output = 3 } }, 60, 12)
    screen:org({
      "* Build",
      "#+begin_src sh :results output",
      "for i in 1 2 3 4; do echo step $i; done; sleep 30",
      "#+end_src",
      "",
      "#+RESULTS:",
      ": previous",
    })
    screen:lua([[
      local jobs = require("org.babel.jobs")
      require("org.babel").execute({ bufnr = 0, lnum = 2 })
      vim.wait(5000, function()
        local m = vim.api.nvim_buf_get_extmarks(0, jobs.live_ns, 0, -1, { details = true })[1]
        return m and m[4].virt_lines and #m[4].virt_lines == 4 and m[4].virt_lines[4][2][1] == "step 4"
      end, 10)
    ]])
    screen:expect("babel_live_output")
    screen:lua([[require("org.babel.jobs").cancel_all({ quiet = true })]])
  end)

  it("the live preview of :Org table_formula and :Org occur ('inccommand')", function()
    new(nil, 60, 10)
    screen:org({ "| a | b | c |", "|---+---+---|", "| 1 | 2 |   |", "| 3 | 4 |   |" }, { cursor = { 3, 10 } })
    screen:cmd("set inccommand=nosplit")
    screen:input(":Org table_formula $1*$2")
    screen:expect("command_preview_formula")
    screen:input("<Esc>")
    screen:org({ "* Alpha", "Some pears.", "* Beta", "Apples and pears." })
    screen:cmd("set inccommand=split")
    screen:input(":Org occur pears")
    screen:expect("command_preview_occur_split")
    screen:input("<Esc>")
  end)

  it("an in-place capture: the capture window shows only the new entry, the file all of it", function()
    new({ capture = { in_place = true } }, 72, 16, { year = 2026, month = 10, day = 21, hour = 9, min = 30 })
    if not screen:lua([[return require("org.capture").can_narrow()]]) then
      -- the capture window shows the whole file there (capture_spec.lua)
      error({ skip = "this Neovim can't hide lines in one window only" }, 0)
    end
    local path = screen:org({ "* Inbox", "** TODO Old task", "Notes about it.", "* Projects", "** Garden" })
    screen:lua(
      [[
      local path = ...
      require("org.utils").run(function()
        require("org.capture").capture({ template = "* TODO %?\n%U", target = path, headline = "Inbox" })
      end)
    ]],
      path
    )
    -- type in Insert mode, a second line with Enter, as a user does
    for _, keys in ipairs({ "Buy milk", "<CR>", "two litres<Esc>" }) do
      screen:input(keys)
      screen:lua([[vim.wait(50)]])
    end
    screen:expect("capture_in_place")
    screen:input("<C-c><C-k>")
  end)

  it("the sticky headline context over a scrolled window (ui.context)", function()
    new({ todo_keywords = { "TODO", "NEXT", "|", "DONE" }, ui = { context = { enabled = true } } }, 60, 10)
    local lines = {
      "* TODO [#A] Project :work:",
      "** NEXT Design [[https://orgmode.org][spec]] :home:",
      "*** DONE Sketch",
    }
    for i = 1, 20 do
      lines[#lines + 1] = "Sketch note " .. i
    end
    lines[#lines + 1] = "** Review"
    screen:org(lines, { cursor = { 12, 0 } })
    screen:cmd("setlocal number")
    screen:lua([[vim.fn.winrestview({ topline = 8 })]])
    screen:lua([[require("org.ui.context").update_all(true)]])
    screen:expect("context_sticky_headlines")
  end)

  -- the first org buffer of a session: org.ui.highlight loads with the
  -- first rows drawn, and what those rows read must be known for an edit
  -- of another line to draw them again (the bold of line 2 ends with the
  -- opener deleted on line 1)
  it("draws again a row whose markup an edit of the line above ended, in the first buffer", function()
    new(nil, 30, 4)
    eq(false, screen:lua([[return package.loaded["org.ui.highlight"] ~= nil]]))
    screen:org({ "a *b", "c* d" })
    screen:snapshot()
    screen:input("llx")
    screen:expect("edit_first_buffer_redraws_row_below")
  end)

  -- two windows on one buffer: the rows an added or removed line only
  -- moved are scrolled, not drawn again, in the window not edited
  it("draws again in the other window a row whose markup a line added or removed changed", function()
    new(nil, 30, 12)
    screen:org({ "a *bold", "text* x", "", "y" })
    screen:cmd("set nofoldenable")
    screen:cmd("split")
    screen:snapshot()
    screen:input("ox<Esc>")
    screen:expect("two_windows_line_added")
    screen:input("u")
    screen:snapshot()
    screen:input("ggo<Esc>")
    screen:snapshot()
    screen:input("dd")
    screen:cmd("echo ''")
    screen:expect("two_windows_line_removed")
  end)

  it("fails with a diff when the screen differs, and on a missing golden file", function()
    local dir, update = Screen.dir, vim.env.ORG_UPDATE_SNAPSHOTS
    Screen.dir = vim.fn.tempname()
    vim.env.ORG_UPDATE_SNAPSHOTS = nil
    local ok_run, err = pcall(function()
      new(nil, 30, 3)
      screen:org({ "* TODO Task" })
      local missing_ok, missing = pcall(screen.expect, screen, "golden")
      ok(not missing_ok and missing:match("no golden file"), missing)
      vim.fn.mkdir(Screen.dir, "p")
      vim.fn.writefile({ "screen 30x3", "|* DONE Task|" }, Screen.dir .. "/golden.txt")
      local diff_ok, diff = pcall(screen.expect, screen, "golden")
      ok(not diff_ok and diff:match("differs") and diff:match("\n%-|%* DONE Task|"), diff)
      ok(diff:match("\n%+|{1:%* }{2:TODO}{1: Task}|"), diff)
    end)
    vim.fn.delete(Screen.dir, "rf")
    Screen.dir, vim.env.ORG_UPDATE_SNAPSHOTS = dir, update
    assert(ok_run, err)
  end)
end)

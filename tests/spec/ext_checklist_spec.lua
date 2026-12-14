local api = require("org.api")
local date = require("org.date")
local todo = require("org.todo")

local function setup(on)
  require("org").setup({
    todo_keywords = { "TODO", "NEXT", "|", "DONE", "CANCELLED" },
    log_done = false,
    extensions = on and { checklist = true } or {},
  })
end

local function mark(state)
  todo.change_state({ bufnr = vim.api.nvim_get_current_buf(), lnum = 1 }, state)
end

describe("checklist extension", function()
  local saved_now, saved_today

  before_each(function()
    saved_now, saved_today = date.now, date.today
    setup(true)
  end)

  after_each(function()
    date.now, date.today = saved_now, saved_today
    setup(false)
  end)

  it("unchecks the boxes of a repeating task marked done", function()
    local dec10 = date.days_from_civil(2026, 12, 10)
    date.now = function()
      return date.from_days(dec10, { hour = 12, min = 0 })
    end
    date.today = function()
      return date.from_days(dec10)
    end
    local buf = org_buffer({
      "* TODO weekly review",
      "SCHEDULED: <2026-12-07 Mon ++1w>",
      ":PROPERTIES:",
      ":RESET_CHECK_BOXES: t",
      ":END:",
      "- [X] Create weekly clock report",
      "- [X] push git history for org files",
    }, { 1, 0 })
    mark("DONE")
    local lines = buf_lines(buf)
    ok(lines[1]:match("^%* TODO weekly review"), lines[1])
    ok(lines[2]:match("2026%-12%-14"), lines[2])
    eq("- [ ] Create weekly clock report", lines[#lines - 1])
    eq("- [ ] push git history for org files", lines[#lines])
  end)

  it("unchecks the boxes of a task without a repeater, as org-checklist does", function()
    local buf = org_buffer({
      "* TODO pack",
      ":PROPERTIES:",
      ":RESET_CHECK_BOXES: t",
      ":END:",
      "- [X] tent",
      "- [-] food",
      "  - [X] bread",
      "  - [ ] cheese",
    }, { 1, 0 })
    mark("DONE")
    local lines = buf_lines(buf)
    ok(lines[1]:match("^%* DONE pack"), lines[1])
    eq({ "- [ ] tent", "- [ ] food", "  - [ ] bread", "  - [ ] cheese" }, vim.list_slice(lines, 5, 8))
  end)

  it("resets the whole subtree and its statistics cookies", function()
    local buf = org_buffer({
      "* TODO trip [2/2]",
      ":PROPERTIES:",
      ":RESET_CHECK_BOXES: t",
      ":END:",
      "- [X] tickets",
      "- [X] hotel",
      "** Packing [100%]",
      "- [X] socks",
    }, { 1, 0 })
    mark("DONE")
    local lines = buf_lines(buf)
    ok(lines[1]:match("%[0/2%]$"), lines[1])
    eq({ "- [ ] tickets", "- [ ] hotel" }, vim.list_slice(lines, 5, 6))
    eq("** Packing [0%]", lines[7])
    eq("- [ ] socks", lines[8])
  end)

  it("resets on any done keyword, not on a TODO keyword", function()
    local buf = org_buffer({
      "* TODO errand",
      ":PROPERTIES:",
      ":RESET_CHECK_BOXES: t",
      ":END:",
      "- [X] milk",
    }, { 1, 0 })
    mark("NEXT")
    eq("- [X] milk", buf_lines(buf)[5])
    mark("CANCELLED")
    eq("- [ ] milk", buf_lines(buf)[5])
  end)

  it("leaves entries alone without the property, with it set to nil, or inheriting it", function()
    local buf = org_buffer({
      "* TODO plain",
      "- [X] a",
    }, { 1, 0 })
    mark("DONE")
    eq("- [X] a", buf_lines(buf)[2])

    buf = org_buffer({
      "* TODO off",
      ":PROPERTIES:",
      ":RESET_CHECK_BOXES: nil",
      ":END:",
      "- [X] a",
    }, { 1, 0 })
    mark("DONE")
    eq("- [X] a", buf_lines(buf)[5])

    buf = org_buffer({
      "* Parent",
      ":PROPERTIES:",
      ":RESET_CHECK_BOXES: t",
      ":END:",
      "** TODO child",
      "- [X] a",
    }, { 5, 0 })
    todo.change_state({ bufnr = buf, lnum = 5 }, "DONE")
    eq("- [X] a", buf_lines(buf)[6])
  end)

  it("does nothing once the extension is turned off", function()
    setup(false)
    local buf = org_buffer({
      "* TODO weekly",
      ":PROPERTIES:",
      ":RESET_CHECK_BOXES: t",
      ":END:",
      "- [X] a",
    }, { 1, 0 })
    mark("DONE")
    eq("- [X] a", buf_lines(buf)[5])
  end)

  it("resets when the API marks the entry done", function()
    local buf = org_buffer({
      "* TODO weekly",
      ":PROPERTIES:",
      ":RESET_CHECK_BOXES: yes",
      ":END:",
      "- [X] a",
    }, { 1, 0 })
    local h = assert(api.headline_at({ bufnr = buf, lnum = 1 }))
    ok(h:set_todo("DONE"))
    eq("- [ ] a", buf_lines(buf)[5])
  end)

  it("reports its health", function()
    local out = {}
    require("org.extensions.checklist").health({
      ok = function(msg)
        out[#out + 1] = msg
      end,
    })
    ok(out[1]:find("RESET_CHECK_BOXES", 1, true))
  end)
end)

describe("api: h:reset_checkboxes()", function()
  it("unchecks every box of the subtree (API 1.7)", function()
    ok(api.has("1.7"))
    local buf = org_buffer({
      "* Shopping [1/2]",
      "- [X] milk",
      "- [ ] eggs",
      "* Other",
      "- [X] keep",
    }, { 5, 0 })
    local h = assert(api.headline_at({ bufnr = buf, lnum = 1 }))
    eq(h, h:reset_checkboxes())
    eq({ "* Shopping [0/2]", "- [ ] milk", "- [ ] eggs", "* Other", "- [X] keep" }, buf_lines(buf))
  end)
end)

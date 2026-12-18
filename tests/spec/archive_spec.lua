local archive = require("org.archive")
local config = require("org.config")
local utils = require("org.utils")
vim.g.org_test = true

local function tmpdir()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  return dir
end

local function setup(dir, extra)
  config.setup(vim.tbl_deep_extend("force", {
    org_directory = dir,
    agenda_files = { dir },
    archive_save_context_info = {},
    id = { locations_file = dir .. "/ids.json" },
  }, extra or {}))
  require("org.id")._reset()
end

local function lines_of(path)
  local b = utils.find_buffer(path)
  return b and vim.api.nvim_buf_get_lines(b, 0, -1, false) or utils.readfile(path)
end

--- Archive the headlines `srcs` (in order) of a file with `content`;
--- returns the source lines and the archive file lines ("(same)" when
--- archiving in the same file). The header's file name is replaced by FILE.
local function ar(content, srcs, loc, extra, acontent)
  local dir = tmpdir()
  setup(dir, vim.tbl_extend("force", { archive_location = loc }, extra or {}))
  local p = dir .. "/s.org"
  utils.writefile(p, vim.split(content, "\n"))
  if acontent then
    utils.writefile(dir .. "/arch.org", vim.split(acontent, "\n"))
  end
  vim.cmd("edit! " .. p)
  for _, src in ipairs(srcs) do
    local n = vim.fn.index(buf_lines(), src) + 1
    ok(n > 0, src)
    vim.api.nvim_win_set_cursor(0, { n, 0 })
    archive.archive_subtree()
  end
  local target = archive.parse_location(loc, vim.fs.normalize(p)).filename
  local a = target == vim.fs.normalize(p) and { "(same)" } or lines_of(target) or {}
  a = vim.tbl_map(function(l)
    return (l:gsub("^Archived entries from file .*s%.org$", "Archived entries from file FILE"))
  end, a)
  return buf_lines(), a
end

describe("archive locations", function()
  it("parses locations", function()
    local l = archive.parse_location("%s_archive::", "/x/y.org")
    eq("/x/y.org_archive", l.filename)
    eq(nil, l.heading)
    l = archive.parse_location("::* Archived Tasks", "/x/y.org")
    eq("/x/y.org", l.filename)
    eq("Archived Tasks", l.heading)
    eq(1, l.level)
    l = archive.parse_location("arch/%s::** From %s", "/x/y.org")
    ok(l.filename:match("arch"), l.filename)
    eq(2, l.level)
    eq("** From y.org", l.stars)
    l = archive.parse_location("other.org::", "/x/y.org")
    eq("/x/other.org", l.filename)
    l = archive.parse_location("a.org::datetree/", "/x/y.org")
    eq(true, l.datetree)
    eq(nil, l.heading)
    l = archive.parse_location("a.org::datetree/* Sub", "/x/y.org")
    eq("**** Sub", l.stars)
  end)

  it("puts the file name without its directory in %s, like Emacs", function()
    -- (format file-fmt (file-name-nondirectory current-file)), expanded in
    -- the source file's directory
    eq("/x/arch/y.org_archive", archive.parse_location("arch/%s_archive::", "/x/y.org").filename)
    eq(vim.fs.normalize("~/o/y.org_archive"), archive.parse_location("~/o/%s_archive::", "/x/y.org").filename)
    eq("/a/y.org_archive", archive.parse_location("/a/%s_archive::", "/x/y.org").filename)
    -- a % in the file name is inserted as is
    eq("** From 100%1.org", archive.parse_location("::** From %s", "/x/100%1.org").stars)
  end)

  it("never runs shell commands from a location in the document", function()
    local l = archive.parse_location("`echo pwned`.org::", "/x/y.org")
    eq("/x/`echo pwned`.org", l.filename)
  end)
end)

describe("archive_subtree (Emacs parity)", function()
  after_each(function()
    config.setup({})
  end)

  local H = { "", "Archived entries from file FILE", "", "" }
  local function with_header(t)
    return vim.list_extend(vim.deepcopy(H), t)
  end

  -- Emacs's auto-mode-alist has no .org_archive, so org-archive-subtree
  -- (org-archive.el) turns Org mode on in the new buffer with
  -- org-insert-mode-line-in-empty-file: the mode line, then
  -- org-archive-file-header-format (checked with Org 9.8.10 in batch).
  it("writes Emacs's header to a new archive file, with a mode line for non-.org names", function()
    local src, a = ar("* A\n* B", { "* A" }, "%s_archive::")
    eq({ "* B" }, src)
    eq({ "#    -*- mode: org -*-", "", "", "Archived entries from file FILE", "", "", "* A" }, a)
    src, a = ar("* A\n* B", { "* A" }, "arch.org::")
    eq(with_header({ "* A" }), a)
    _, a = ar("* A\n* B", { "* A" }, "arch.org::", { archive_file_header_format = false })
    eq({ "", "* A" }, a)
    _, a = ar("* A\n* B", { "* A" }, "arch.org::", { archive_file_header_format = "Old stuff of %s" })
    ok(a[1]:match("^Old stuff of .*s%.org$"), a[1])
    eq("* A", a[2])
  end)

  it("keeps the subtree's blank lines and separates entries with one", function()
    local src, a = ar("* A\nbody\n\n* B\n* C", { "* A", "* B" }, "arch.org::")
    eq({ "* C" }, src)
    eq(with_header({ "* A", "body", "", "", "* B" }), a)
    _, a = ar("* A\n* B", { "* A" }, "arch.org::", nil, "* X")
    eq({ "* X", "", "* A" }, a)
    _, a = ar("* A\n* B", { "* A" }, "arch.org::", nil, "* X\n\n")
    eq({ "* X", "", "", "", "* A" }, a)
  end)

  it("archives under a heading, creating it when missing", function()
    local _, a = ar("* A\n* B", { "* A", "* B" }, "arch.org::* Old")
    eq(with_header({ "* Old", "", "** A", "", "** B" }), a)
    _, a = ar("* A\n* B", { "* A" }, "arch.org::* Old", nil, "* Old :t:\n** x\n\n\n* Next")
    eq({ "* Old :t:", "** x", "", "** A", "* Next" }, a)
    _, a = ar("* A\n* B", { "* A" }, "arch.org::* Old", nil, "* Old :café:\n** x\n\n\n* Next")
    eq({ "* Old :café:", "** x", "", "** A", "* Next" }, a)
    _, a = ar("* A\n* B", { "* A" }, "arch.org::** Deep")
    eq(with_header({ "** Deep", "", "*** A" }), a)
    local src = ar("* A\n* B\n* Old\n** x\n", { "* A" }, "::* Old")
    eq({ "* B", "* Old", "** x", "", "** A" }, src)
    src = ar("#+ARCHIVE: ::* Archive\n* A\n* B", { "* A" }, "%s_archive::")
    eq({ "#+ARCHIVE: ::* Archive", "* B", "", "* Archive", "", "** A" }, src)
  end)

  it("cuts the blank lines the copy put after the subtree, like org-cut-subtree", function()
    -- (checked against Emacs 9.8.10)
    local src = ar("* P\n** B\n*** C", { "** B" }, "::* Arch")
    eq({ "* P", "* Arch", "", "** B", "*** C" }, src)
    src = ar("* P\n** B", { "** B" }, "::* P")
    eq({ "* P", "** B" }, src)
    src = ar("* P\n** B\n\n\n* Q", { "** B" }, "::* Q")
    eq({ "* P", "* Q", "", "** B", "", "" }, src)
  end)

  it("puts no blank line before the entry when the archive file has no final newline", function()
    local dir = tmpdir()
    local f = assert(io.open(dir .. "/arch.org", "wb"))
    f:write("* Arch\n** old")
    f:close()
    setup(dir, { archive_location = "arch.org::" })
    utils.writefile(dir .. "/s.org", { "* P", "** B" })
    vim.cmd("edit! " .. dir .. "/s.org")
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    archive.archive_subtree()
    eq({ "* Arch", "** old", "* B" }, vim.list_slice(lines_of(dir .. "/arch.org"), 1, 3))
  end)

  it("archives into a date tree for the CLOSED date", function()
    local dt = { "* 2026", "** 2026-03 March", "*** 2026-03-05 Thursday" }
    local _, a = ar(
      "* DONE A\nCLOSED: [2026-03-05 Thu 10:00]\n* DONE B\nCLOSED: [2026-03-05 Thu 11:00]",
      { "* DONE A", "* DONE B" },
      "arch.org::datetree/"
    )
    local want = { "", "Archived entries from file FILE" }
    vim.list_extend(want, dt)
    vim.list_extend(
      want,
      { "**** DONE A", "CLOSED: [2026-03-05 Thu 10:00]", "**** DONE B", "CLOSED: [2026-03-05 Thu 11:00]" }
    )
    eq(want, a)
    _, a = ar("* DONE A\nCLOSED: [2026-03-05 Thu 10:00]\n* B", { "* DONE A" }, "arch.org::datetree/* Sub")
    want = { "", "Archived entries from file FILE" }
    vim.list_extend(want, dt)
    vim.list_extend(want, { "**** Sub", "***** DONE A", "CLOSED: [2026-03-05 Thu 10:00]" })
    eq(want, a)
  end)

  it("honours archive_reversed_order", function()
    local _, a = ar("* A\n* B", { "* A", "* B" }, "arch.org::", { archive_reversed_order = true })
    eq({ "", "Archived entries from file FILE", "", "* B", "* A" }, a)
    local src = ar("* A\n* B\n\n* Old\n** x", { "* A" }, "::* Old", { archive_reversed_order = true })
    eq({ "* B", "", "* Old", "", "** A", "** x" }, src)
  end)

  it("marks archived entries done with archive_mark_done", function()
    local dir = tmpdir()
    local _, a = ar("* TODO A\n* B", { "* TODO A" }, "arch.org::", { archive_mark_done = true })
    eq(with_header({ "* DONE A" }), a)
    _, a = ar("* A\n* B", { "* A" }, "arch.org::", { archive_mark_done = true })
    eq(with_header({ "* DONE A" }), a)
    _, a = ar("* DONE A\n* B", { "* DONE A" }, "arch.org::", {
      archive_mark_done = "CANCELLED",
      todo_keywords = { "TODO | DONE CANCELLED" },
    })
    eq(with_header({ "* DONE A" }), a)
    _, a = ar("* TODO A\n* B", { "* TODO A" }, "arch.org::", {
      archive_mark_done = "CANCELLED",
      todo_keywords = { "TODO | DONE CANCELLED" },
    })
    eq(with_header({ "* CANCELLED A" }), a)
    vim.fn.delete(dir, "rf")
  end)

  -- org-archive-subtree opens the archive with find-file-noselect and
  -- saves it with save-buffer; basic-save-buffer (files.el) asks
  -- "Directory `DIR' does not exist; create? " and runs
  -- (make-directory dir t) on y, (error "Canceled") on n.
  describe("into a directory that doesn't exist", function()
    local real_confirm
    before_each(function()
      real_confirm = utils.confirm
    end)
    after_each(function()
      utils.confirm = real_confirm
    end)

    local function archive_into_missing(answer)
      local dir = tmpdir()
      setup(dir, { archive_location = ".archive/%s::" })
      local p = dir .. "/f.org"
      utils.writefile(p, { "* Keep", "* Old task", "body" })
      vim.cmd("edit! " .. p)
      vim.api.nvim_win_set_cursor(0, { 2, 0 })
      local asked
      utils.confirm = function(msg)
        asked = msg
        return answer
      end
      archive.archive_subtree()
      return dir, asked
    end

    it("asks to create it, then creates it and saves the archive", function()
      local dir, asked = archive_into_missing(true)
      local adir = vim.fs.normalize(dir .. "/.archive")
      ok(asked and asked:match("^Directory `.*/%.archive/' does not exist; create%? $"), asked)
      eq(1, vim.fn.isdirectory(adir))
      eq({ "* Old task", "body" }, vim.list_slice(utils.readfile(adir .. "/f.org"), 5))
      eq({ "* Keep" }, buf_lines())
      vim.fn.delete(dir, "rf")
    end)

    it("keeps the subtree and creates nothing when the answer is no", function()
      local dir, asked = archive_into_missing(false)
      ok(asked)
      eq(0, vim.fn.isdirectory(dir .. "/.archive"))
      eq({ "* Keep", "* Old task", "body" }, buf_lines())
      vim.fn.delete(dir, "rf")
    end)
  end)
end)

describe("archive", function()
  after_each(function()
    config.setup({})
  end)

  it("archives to the _archive file with context", function()
    local dir = tmpdir()
    local p = dir .. "/tasks.org"
    utils.writefile(
      p,
      { "#+FILETAGS: :f:", "* Project :proj:", "** DONE Finish :x:", "   CLOSED: [2026-09-20 Sun]", "** Keep" }
    )
    config.setup({ org_directory = dir, agenda_files = { dir }, id = { locations_file = dir .. "/ids.json" } })
    vim.cmd("edit! " .. p)
    vim.api.nvim_win_set_cursor(0, { 3, 0 })
    archive.archive_subtree()
    eq(
      { "#+FILETAGS: :f:", "* Project :proj:", "** Keep" },
      vim.tbl_map(function(l)
        return (l:gsub("%s+", " "))
      end, buf_lines())
    )
    local a = utils.readfile(p .. "_archive")
    eq("#    -*- mode: org -*-", a[1])
    ok(a[4]:match("^Archived entries from file .*/tasks%.org$"), a[4])
    local text = table.concat(a, "\n")
    ok(text:find("\n%* DONE Finish"), text)
    ok(text:find(":ARCHIVE_OLPATH: Project", 1, true), text)
    ok(text:find(":ARCHIVE_TODO: DONE", 1, true))
    ok(text:find(":ARCHIVE_CATEGORY: tasks", 1, true))
    ok(text:find(":ARCHIVE_ITAGS: f proj", 1, true))
    ok(text:find(":ARCHIVE_TIME: %d%d%d%d%-%d%d%-%d%d %a+ %d%d:%d%d\n"), text)
  end)

  it("adds inherited tags when archiving within the file", function()
    local dir = tmpdir()
    local p = dir .. "/i.org"
    utils.writefile(p, { "#+ARCHIVE: ::* Old", "* P :proj:", "** DONE Task :x:" })
    setup(dir, { tags_column = 0 })
    vim.cmd("edit! " .. p)
    vim.api.nvim_win_set_cursor(0, { 3, 0 })
    archive.archive_subtree()
    -- (Emacs: org-cut-subtree takes the blank line before the new heading)
    eq({ "#+ARCHIVE: ::* Old", "* P :proj:", "* Old", "", "** DONE Task :proj:x:" }, buf_lines())
  end)

  it("fires OrgArchive and OrgArchiveFinalize, registers IDs and deletes attachments", function()
    local dir = tmpdir()
    local p = dir .. "/h.org"
    utils.writefile(p, { "* A", ":PROPERTIES:", ":ID: arch-id-1", ":DIR: att", ":END:", "* B" })
    vim.fn.mkdir(dir .. "/att", "p")
    utils.writefile(dir .. "/att/f.txt", { "x" })
    setup(dir, { archive_location = "arch.org::", attach = { archive_delete = true } })
    local seen = {}
    local group = vim.api.nvim_create_augroup("archive_spec", { clear = true })
    vim.api.nvim_create_autocmd("User", {
      group = group,
      pattern = { "OrgArchive", "OrgArchiveFinalize" },
      callback = function(ev)
        seen[#seen + 1] = ev.match .. ":" .. ev.data.title
      end,
    })
    vim.cmd("edit! " .. p)
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    archive.archive_subtree()
    vim.api.nvim_del_augroup_by_id(group)
    eq({ "OrgArchiveFinalize:A", "OrgArchive:A" }, seen)
    eq(false, utils.is_dir(dir .. "/att"))
    local where = utils.read_json(dir .. "/ids.json")["arch-id-1"]
    eq(require("org.utils").realpath(dir .. "/arch.org"), require("org.utils").realpath(where))
    -- ids in archive files are found (org-id-search-archives)
    require("org.id")._reset()
    utils.write_json(dir .. "/ids.json", {})
    vim.cmd("enew!")
    local loc = require("org.id").find("arch-id-1")
    eq(require("org.utils").realpath(dir .. "/arch.org"), require("org.utils").realpath(loc.filename))
  end)

  it("warns, without an error, when an OrgArchive handler removed the entry", function()
    local dir = tmpdir()
    local p = dir .. "/h.org"
    utils.writefile(p, { "* A", "text", "* B" })
    setup(dir, { archive_location = "arch.org::" })
    local group = vim.api.nvim_create_augroup("archive_spec", { clear = true })
    vim.api.nvim_create_autocmd("User", {
      group = group,
      pattern = "OrgArchive",
      callback = function(ev)
        vim.api.nvim_buf_set_lines(ev.data.bufnr, 0, 2, false, {})
      end,
    })
    local warned
    local orig = utils.warn
    utils.warn = function(msg)
      warned = msg
    end
    vim.cmd("edit! " .. p)
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    local success, err = pcall(archive.archive_subtree)
    utils.warn = orig
    vim.api.nvim_del_augroup_by_id(group)
    eq(true, success, tostring(err))
    ok(warned and warned:match("^The archived subtree was removed from"))
    eq({ "* B" }, buf_lines())
  end)

  it("toggles the ARCHIVE tag", function()
    config.setup({ tags_column = 0 })
    org_buffer({ "* Task :a:" }, { 1, 0 })
    archive.toggle_archive_tag()
    eq("* Task :a:ARCHIVE:", buf_lines()[1])
    archive.toggle_archive_tag()
    eq("* Task :a:", buf_lines()[1])
  end)

  it("tagging a folded headline ARCHIVE leaves its parent open", function()
    config.setup({ tags_column = 0 })
    local buf = org_buffer(
      { "* Top", "** Parent", "*** DONE Task A", "Some body text", "*** TODO Task B", "*** TODO Task C" },
      { 3, 0 }
    )
    require("org.fold").setup_buffer(buf)
    vim.cmd("normal! zR")
    vim.cmd("3foldclose")
    eq(3, vim.fn.foldclosed(3))
    eq(-1, vim.fn.foldclosed(2))
    archive.toggle_archive_tag()
    eq("*** DONE Task A :ARCHIVE:", buf_lines()[3])
    eq(3, vim.fn.foldclosed(3))
    eq(-1, vim.fn.foldclosed(2))
    eq(-1, vim.fn.foldclosed(5))
  end)

  it("archiving to a sibling whose mark is gone doesn't fail", function()
    config.setup({ tags_column = 0 })
    org_buffer({ "* DONE A", "* Archive :ARCHIVE:" }, { 1, 0 })
    local marks = require("org.marks")
    local set = marks.set
    marks.set = function(...)
      local m = set(...)
      if m then
        m.lnum = function()
          return nil
        end
      end
      return m
    end
    local res, err = pcall(archive.archive_to_sibling)
    marks.set = set
    ok(res, err)
    eq({ "* Archive :ARCHIVE:", "** DONE A" }, { buf_lines()[1], buf_lines()[2] })
  end)

  it("archives to the Archive sibling", function()
    config.setup({ tags_column = 0 })
    org_buffer({ "* Project", "** DONE A", "   text", "** TODO B" }, { 2, 0 })
    archive.archive_to_sibling()
    local l = buf_lines()
    eq("* Project", l[1])
    eq("** TODO B", l[2])
    eq("** Archive :ARCHIVE:", l[3])
    eq("*** DONE A", l[4])
    ok(table.concat(l, "\n"):find(":ARCHIVE_TIME: %d%d%d%d"), table.concat(l, "\n"))
    -- a second entry goes into the existing sibling
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    archive.archive_to_sibling()
    l = buf_lines()
    eq("* Project", l[1])
    eq("** Archive :ARCHIVE:", l[2])
    eq("*** DONE A", l[3])
    local n = 0
    for _, line in ipairs(l) do
      if line:match("^%*%*%* ") then
        n = n + 1
      end
    end
    eq(2, n)
    eq("*** TODO B", l[#l - 3])
  end)

  it("archives every child without open TODOs, or tags them", function()
    config.setup({ tags_column = 0 })
    org_buffer({ "* P", "** DONE a", "** TODO b", "** Note", "*** TODO c" }, { 1, 0 })
    local asked = {}
    local n = archive.archive_all_done({
      tag = true,
      confirm = function(hl, reason)
        asked[#asked + 1] = hl:plain_title() .. ":" .. reason
        return true
      end,
    })
    eq(1, n)
    eq({ "a:no open TODO items" }, asked)
    eq("** DONE a :ARCHIVE:", buf_lines()[2])
  end)

  it("archives children whose first time stamp is old (archive_all_old)", function()
    config.setup({ tags_column = 0 })
    org_buffer({
      "* P",
      "** Old",
      "   <2020-01-01 Wed>",
      "** Range",
      "   <2020-01-01 Wed>--<2999-01-01 Tue>",
      "** New",
      "   <2999-01-01 Tue>",
      "** None",
    }, { 1, 0 })
    local asked = {}
    archive.archive_all_old({
      tag = true,
      confirm = function(hl, reason)
        asked[#asked + 1] = hl:plain_title() .. ":" .. reason
        return true
      end,
    })
    eq({ "Old:old timestamp <2020-01-01 Wed>" }, asked)
    eq("** Old :ARCHIVE:", buf_lines()[2])
  end)
end)

describe("archiving a Visual selection (org-loop-over-headlines-in-active-region)", function()
  after_each(function()
    config.setup({})
  end)

  local function visual(first, keys)
    vim.api.nvim_win_set_cursor(0, { first, 0 })
    vim.api.nvim_feedkeys(vim.keycode(keys), "xt", false)
  end

  local function squeeze(lines)
    return vim.tbl_map(function(l)
      return (l:gsub("%s+:", " :"))
    end, lines)
  end

  local function headings(lines)
    return squeeze(vim.tbl_filter(function(l)
      return l:match("^%*") ~= nil
    end, lines))
  end

  it("archives every selected subtree; children move with their parent", function()
    local dir = tmpdir()
    setup(dir, { archive_location = "%s_archive::" })
    local p = dir .. "/s.org"
    utils.writefile(p, { "* Keep", "* A", "** A1", "* B", "text", "* C" })
    vim.cmd("edit! " .. p)
    visual(2, "Vjj<C-c>$")
    eq({ "* Keep", "* C" }, buf_lines())
    eq({ "* A", "** A1", "* B" }, headings(lines_of(p .. "_archive")))
  end)

  it("toggles the ARCHIVE tag and archives to the sibling on each headline", function()
    setup(tmpdir())
    local buf = org_buffer({ "* P", "** A", "** B", "** C" }, { 2, 0 })
    visual(2, "Vj<C-c><C-x>a")
    eq({ "* P", "** A :ARCHIVE:", "** B :ARCHIVE:", "** C" }, squeeze(buf_lines(buf)))
    buf = org_buffer({ "* P", "** A", "** B", "** C" }, { 2, 0 })
    visual(2, "Vj<C-c><C-x>A")
    eq({ "* P", "** C", "** Archive :ARCHIVE:", "*** A", "*** B" }, headings(buf_lines(buf)))
  end)

  it("with a match string, acts on every headline like Emacs", function()
    setup(tmpdir(), { loop_over_headlines_in_active_region = "+work" })
    local buf = org_buffer({ "* A :work:", "* B", "* C :work:" }, { 1, 0 })
    visual(1, "Vjj<C-c><C-x>a")
    eq({ "* A :work:ARCHIVE:", "* B :ARCHIVE:", "* C :work:ARCHIVE:" }, squeeze(buf_lines(buf)))
  end)
end)

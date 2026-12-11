-- Extensions, each enabled in its scenario's `setup = { extensions = { ... } }`
-- (feature map: .claude/skills/verify-org/features/extensions.md): the
-- kanban board, the journal and presentations. The clock is Monday
-- 2026-10-12 09:00.
local board = {
  "* TODO Write the report",
  "* TODO Book the train",
  "* DONE Pay the rent",
}

return {
  {
    name = "transclusion: deleting the keyword keeps an unsaved inline edit accessible",
    files = { ["notes.org"] = { "* Notes", "#+transclude: [[file:src.org]]", "Tail" }, ["src.org"] = { "Original" } },
    open = "notes.org",
    setup = { extensions = { transclusion = { watch = false, edit = { window = "inline" } } } },
    steps = {
      { key = "2G<CR>", expect = { screen = "│ Original", line = "^Original$" } },
      { key = "A edited<Esc>", expect = { screen = "│ Original edited" } },
      { key = "<C-w>pdd", expect = { screen = { "╭──", "Original edited" }, no_screen = "#+transclude:" } },
      { key = "<C-w>p:w<CR>", expect = { file = { "src.org", lines = { "Original edited" } } } },
      { key = "<Esc>", expect = { screen = "Tail", no_screen = "Original edited" } },
    },
  },
  {
    name = "kanban: a card moved to the next column changes its TODO keyword",
    files = { ["tasks.org"] = board },
    open = "tasks.org",
    setup = { agenda_files = { "{{dir}}/*.org" }, extensions = { kanban = { save = true } } },
    steps = {
      {
        key = "{{global.kanban_open}}",
        expect = { filetype = "orgkanban", screen = { "TODO  2", "DONE  1", "Write the report", "Pay the rent" } },
      },
      { key = "l", expect = { screen = { "TODO  1", "DONE  2" } } },
      {
        note = "save = true writes the file at once",
        expect = {
          file = { "tasks.org", lines = { "* DONE Write the report", "* TODO Book the train", "* DONE Pay the rent" } },
        },
      },
      { key = "q", expect = { filetype = "org", no_screen = "Kanban" } },
    },
  },
  {
    name = "kanban: without save a moved card changes the buffer, not the file",
    files = { ["tasks.org"] = board },
    open = "tasks.org",
    setup = { agenda_files = { "{{dir}}/*.org" }, extensions = { kanban = true } },
    steps = {
      { key = "{{global.kanban_open}}", expect = { screen = "TODO  2" } },
      { key = "l", expect = { screen = "DONE  2" } },
      { key = "q", expect = { filetype = "org", buffer = "^%* DONE Write the report$" } },
      { expect = { file = { "tasks.org", lines = board } } },
    },
  },
  {
    name = "kanban: J moves a card after the next one of its column in the file",
    files = {
      ["tasks.org"] = {
        "* TODO Write the report",
        "  DEADLINE: <2026-10-14 Wed>",
        "* DONE Pay the rent",
        "* TODO Book the train",
      },
    },
    open = "tasks.org",
    setup = { agenda_files = { "{{dir}}/*.org" }, extensions = { kanban = { save = true, sort = "file" } } },
    steps = {
      { key = "{{global.kanban_open}}", expect = { screen = { "TODO  2", "Write the report", "Book the train" } } },
      {
        key = "J",
        note = "past the DONE sibling between them, as M-down twice",
        expect = {
          file = {
            "tasks.org",
            lines = {
              "* DONE Pay the rent",
              "* TODO Book the train",
              "* TODO Write the report",
              "  DEADLINE: <2026-10-14 Wed>",
            },
          },
        },
      },
      {
        key = "K",
        expect = {
          file = {
            "tasks.org",
            lines = {
              "* DONE Pay the rent",
              "* TODO Write the report",
              "  DEADLINE: <2026-10-14 Wed>",
              "* TODO Book the train",
            },
          },
        },
      },
      { key = "q", expect = { filetype = "org", no_screen = "Kanban" } },
    },
  },
  {
    name = "journal: a new entry makes today's file, day and time headings",
    setup = { extensions = { journal = { directory = "{{dir}}/journal" } } },
    steps = {
      { key = "{{global.journal_new_entry}}", expect = { mode = "i", line = "^%*%* 09:00 $" } },
      { type = "Planted the bulbs" },
      { key = "<Esc>" },
      { cmd = "write" },
      {
        expect = {
          file = { "journal/20261012.org", lines = { "* Monday, 2026-10-12", "** 09:00 Planted the bulbs" } },
        },
      },
      { wait = 90 },
      { key = "{{global.journal_new_entry}}", expect = { mode = "i", line = "^%*%* 10:30 $" } },
      { type = "Watered them" },
      { key = "<Esc>" },
      { cmd = "write" },
      {
        expect = {
          file = {
            "journal/20261012.org",
            lines = { "* Monday, 2026-10-12", "** 09:00 Planted the bulbs", "** 10:30 Watered them" },
          },
        },
      },
    },
  },
  {
    name = "retrying a failed write keeps transclusions out of the file",
    files = { ["notes.org"] = { "* Notes", "#+transclude: [[file:src.org]]" }, ["src.org"] = { "Shown only" } },
    open = "notes.org",
    setup = { extensions = { transclusion = { mode = "materialized", watch = false } } },
    steps = {
      { expect = { buffer = "Shown only" } },
      {
        lua = [[
          local id = vim.api.nvim_create_autocmd("BufWritePre", {buffer=0, command="throw 'stop'"})
          local ok = pcall(vim.cmd,"silent write")
          vim.api.nvim_del_autocmd(id)
          assert(not ok)
          vim.cmd("silent write")
        ]],
        allow_error = true,
      },
      {
        expect = {
          buffer = "Shown only",
          file = { "notes.org", lines = { "* Notes", "#+transclude: [[file:src.org]]" } },
        },
      },
    },
  },
  {
    name = "present: slides from the headlines, next and quit",
    files = {
      ["talk.org"] = {
        "#+TITLE: Gardening",
        "* Soil",
        "Dig it over.",
        "* Seeds",
        "Sow in rows.",
      },
    },
    open = "talk.org",
    setup = { extensions = { present = true } },
    steps = {
      { key = "{{org.present_start}}", expect = { screen = { "1/3", "Gardening" } } },
      { key = "n", expect = { screen = { "2/3", "Soil", "Dig it over." }, no_screen = "Sow in rows." } },
      { key = "n", expect = { screen = { "3/3", "Seeds", "Sow in rows." }, no_screen = "Dig it over." } },
      { key = "p", expect = { screen = "2/3" } },
      { key = "q", expect = { screen = { "#+TITLE: Gardening", "* Soil", "* Seeds" }, no_screen = "2/3" } },
      { note = "the cursor is back on the slide it left", expect = { line = "^%* Soil$" } },
    },
  },
  {
    name = "vetoed calendar saves retry after reopening",
    files = { ["calendar.org"] = { "* Inbox" } },
    open = "calendar.org",
    width = 220,
    setup = {
      extensions = {
        caldav = {
          calendars = {
            { name = "Home", url = "http://dav.test/dav/calendars/me/home/", inbox = "{{dir}}/calendar.org" },
          },
          timezone = "UTC",
          state_dir = "{{dir}}/state",
        },
      },
    },
    steps = {
      {
        note = "a stand-in for the server answers inside the child: nothing goes on the network",
        lua = [[
          local file = vim.api.nvim_get_runtime_file("tests/support/caldav_server.lua", false)[1]
          local srv = dofile(file).new()
          srv:calendar("home")
          srv:put("home", "a.ics", table.concat({
            "BEGIN:VCALENDAR", "VERSION:2.0", "BEGIN:VEVENT", "UID:uid-a", "SUMMARY:Design review",
            "DTSTART:20261015T150000Z", "DTEND:20261015T160000Z", "LOCATION:Room 4",
            "ATTENDEE:mailto:ana@example.com", "END:VEVENT", "END:VCALENDAR",
          }, "\r\n") .. "\r\n")
          require("org.extensions.caldav.http").transport = srv:transport()
          _G.__caldav = srv
        ]],
      },
      { lua = [[require("org.write_hooks").register("veto", { pre = function() return false,"save refused" end })]] },
      { cmd = "Org caldav_sync", expect = { screen = "save refused" } },
      { expect = { file = { "calendar.org", lines = { "* Inbox" } } } },
      { lua = [[require("org.write_hooks").unregister("veto"); vim.cmd("edit!")]] },
      {
        cmd = "Org caldav_sync",
        expect = { screen = "1 from the calendar", file = { "calendar.org", "Design review" } },
      },
    },
  },
  {
    name = "caldav: a sync brings events in, sends changes back and asks before deleting",
    files = { ["calendar.org"] = { "* Dentist", "<2026-10-14 Wed 09:00-09:30>" } },
    open = "calendar.org",
    setup = {
      extensions = {
        caldav = {
          calendars = {
            { name = "Home", url = "http://dav.test/dav/calendars/me/home/", inbox = "{{dir}}/calendar.org" },
          },
          timezone = "UTC",
          state_dir = "{{dir}}/state",
        },
      },
    },
    steps = {
      {
        note = "a stand-in for the server answers inside the child: nothing goes on the network",
        lua = [[
          local file = vim.api.nvim_get_runtime_file("tests/support/caldav_server.lua", false)[1]
          local srv = dofile(file).new()
          srv:calendar("home")
          srv:put("home", "a.ics", table.concat({
            "BEGIN:VCALENDAR", "VERSION:2.0", "BEGIN:VEVENT", "UID:uid-a", "SUMMARY:Design review",
            "DTSTART:20261015T150000Z", "DTEND:20261015T160000Z", "LOCATION:Room 4",
            "ATTENDEE:mailto:ana@example.com", "END:VEVENT", "END:VCALENDAR",
          }, "\r\n") .. "\r\n")
          require("org.extensions.caldav.http").transport = srv:transport()
          _G.__caldav = srv
        ]],
      },
      {
        cmd = "Org caldav_sync",
        expect = {
          screen = {
            "caldav: Home: 1 from the calendar, 1 to the calendar",
            "* Design review",
            "<2026-10-15 Thu 15:00-16:00>",
          },
        },
      },
      { note = "its location is in the (folded) drawer", expect = { buffer = "^:LOCATION: Room 4$" } },
      { note = "the entry of the file was sent, with an ID", expect = { buffer = "^:ID: " } },
      { expect = { lua = "return #_G.__caldav:files('home') == 2" } },
      { note = "the file is saved", expect = { file = { "calendar.org", "^%* Design review$" } } },
      { at = "Design review" },
      { key = "A (moved)<Esc>" },
      { cmd = "Org caldav_sync", expect = { screen = "caldav: Home: 1 to the calendar" } },
      {
        note = "only the title changed in the event: the attendee is still there",
        expect = {
          lua = [[
            local ics = _G.__caldav:get("home", "a.ics")
            return ics:find("SUMMARY:Design review (moved)", 1, true) ~= nil
              and ics:find("ATTENDEE:mailto:ana@example.com", 1, true) ~= nil
          ]],
        },
      },
      { cmd = "1,5delete", note = "the Dentist entry deleted in org: its heading, drawer and timestamp" },
      {
        cmd = "Org caldav_sync",
        expect = { screen = { "1 entry was deleted in the org files. Delete it from the calendar too?", "Dentist" } },
      },
      {
        note = "typed, not a key step: Neovim answers nothing else while confirm() waits",
        type = "y",
        expect = { screen = "caldav: Home: 1 deleted in the calendar" },
      },
      { expect = { lua = "return #_G.__caldav:files('home') == 1" } },
    },
  },
  {
    name = "caldav: sync_on_open brings the calendar in when its file is shown, sync_on_save sends a :w",
    files = { ["calendar.org"] = {}, ["notes.org"] = { "* Notes" } },
    open = "notes.org",
    setup = {
      extensions = {
        caldav = {
          calendars = {
            { name = "Home", url = "http://dav.test/dav/calendars/me/home/", inbox = "{{dir}}/calendar.org" },
          },
          timezone = "UTC",
          state_dir = "{{dir}}/state",
          sync_on_open = true,
          sync_on_save = true,
        },
      },
    },
    steps = {
      {
        note = "a stand-in for the server answers inside the child; notes.org is no file of a calendar",
        lua = [[
          local file = vim.api.nvim_get_runtime_file("tests/support/caldav_server.lua", false)[1]
          local srv = dofile(file).new()
          srv:calendar("home")
          srv:put("home", "a.ics", table.concat({
            "BEGIN:VCALENDAR", "VERSION:2.0", "BEGIN:VEVENT", "UID:uid-a", "SUMMARY:Design review",
            "DTSTART:20261015T150000Z", "DTEND:20261015T160000Z", "END:VEVENT", "END:VCALENDAR",
          }, "\r\n") .. "\r\n")
          require("org.extensions.caldav.http").transport = srv:transport()
          _G.__caldav = srv
        ]],
      },
      {
        note = "showing the calendar's file syncs it: no command typed",
        lua = "vim.cmd.edit(vim.fn.fnameescape((...) .. '/calendar.org'))",
        expect = { screen = { "caldav: Home: 1 from the calendar", "* Design review" } },
      },
      { note = "the heading is folded: its timestamp line", expect = { buffer = "^<2026%-10%-15 Thu 15:00%-16:00>$" } },
      {
        note = "a new dated entry (set as lines: typed, the indent options move them)",
        lua = "vim.api.nvim_buf_set_lines(0, -1, -1, false, { '* Dentist', '<2026-10-16 Fri 09:00>' })",
      },
      {
        cmd = "write",
        note = "a moment after the write the entry is sent, gets its ID, and the file is saved again",
        expect = { screen = "caldav: Home: 1 to the calendar", buffer = "^:ID: " },
      },
      { expect = { lua = "return #_G.__caldav:files('home') == 2 and not vim.bo.modified" } },
      { note = "the file on disk has the ID the sync gave", expect = { file = { "calendar.org", "^:ID: " } } },
    },
  },
  {
    name = "checklist: marking a RESET_CHECK_BOXES task done unchecks its boxes",
    files = {
      ["tasks.org"] = {
        "* TODO Weekly review",
        "SCHEDULED: <2026-10-12 Mon ++1w>",
        ":PROPERTIES:",
        ":RESET_CHECK_BOXES: t",
        ":END:",
        "- [X] Clock report",
        "- [X] Push the notes",
      },
    },
    open = "tasks.org",
    setup = { extensions = { checklist = true } },
    steps = {
      {
        key = "{{org.todo_next}}",
        note = "DONE: the repeater moves the date on, the task is TODO again and the boxes are unchecked",
        expect = {
          screen = { "* TODO Weekly review", "<2026-10-19 Mon ++1w>", "- [ ] Clock report", "- [ ] Push the notes" },
          no_screen = "[X]",
        },
      },
    },
  },
}

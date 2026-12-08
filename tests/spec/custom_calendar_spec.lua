-- time_stamp_custom_calendar, api.format_date() and api.calendar_date():
-- timestamps shown in the Persian (Jalali) or Islamic (Hijri) calendar
-- while the file stays Gregorian (an extension, issue #438).
local date = require("org.date")
local export = require("org.export")
local ts = require("org.timestamps")
local persian = require("org.persian_calendar")
local api = require("org.api")

local function days(s)
  local y, m, d = s:match("^(%d+)-(%d+)-(%d+)$")
  return date.days_from_civil(tonumber(y), tonumber(m), tonumber(d))
end

describe("the Persian calendar", function()
  it("matches Iran's official calendar", function()
    -- Nowruz (1 Farvardin) as Iran observed it, and other known dates
    local cases = {
      { "2017-03-21", 1396, 1, 1 },
      { "2024-03-19", 1402, 12, 29 },
      { "2024-03-20", 1403, 1, 1 },
      { "2025-03-20", 1403, 12, 30 },
      { "2025-03-21", 1404, 1, 1 },
      { "2026-03-20", 1404, 12, 29 },
      { "2026-03-21", 1405, 1, 1 },
      { "2026-12-07", 1405, 9, 16 },
      { "1979-02-11", 1357, 11, 22 },
      { "2030-03-20", 1408, 12, 30 },
    }
    for _, c in ipairs(cases) do
      eq({ c[2], c[3], c[4] }, { persian.from_days(days(c[1])) }, c[1])
      eq(days(c[1]), persian.to_days(c[2], c[3], c[4]), c[1])
    end
    ok(persian.is_leap(1403))
    ok(not persian.is_leap(1404))
    ok(persian.is_leap(1408))
  end)

  it("converts every day both ways", function()
    for n = days("1900-01-01"), days("2100-12-31") do
      local y, m, d = persian.from_days(n)
      if persian.to_days(y, m, d) ~= n then
        error("round trip of day " .. n)
      end
    end
  end)

  it("has no date before its first year", function()
    eq(nil, (persian.from_days(days("0622-03-21"))))
    eq({ 1, 1, 1 }, { persian.from_days(days("0622-03-22")) })
  end)
end)

describe("Date:strftime in another calendar", function()
  local d = date.parse("<2026-12-07 Mon 09:05>")

  it("formats the date directives in the calendar", function()
    eq("1405-09-16 Mon 09:05", d:strftime("%Y-%m-%d %a %H:%M", "persian"))
    eq("1448-06-26 Mon 09:05", d:strftime("%Y-%m-%d %a %H:%M", "islamic"))
    eq("Monday 16 Azar 1405", d:strftime("%A %e %B %Y", "persian"))
    eq("Monday 26 Jumada II 1448", d:strftime("%A %e %B %Y", "islamic"))
    eq("1405-09-16 09/16/05 14 262", d:strftime("%F %D %C %j", "persian"))
  end)

  it("uses the full month name for %b and keeps the flags", function()
    eq(
      "Azar AZAR 2 Ordibehesht",
      d:strftime("%b %^B ", "persian") .. date.parse("<2026-05-16 Sat>"):strftime("%-m %B", "persian")
    )
    eq("Jumada II", d:strftime("%b", "islamic"))
  end)

  it("keeps the weekday, time and ISO week directives", function()
    eq("Monday 1 2026-W50 09:05", d:strftime("%A %u %G-W%V %R", "persian"))
  end)

  it("is Gregorian for the Gregorian calendar, nil and an unknown one", function()
    eq("2026-12-07 December", d:strftime("%F %B", "gregorian"))
    eq("2026-12-07 December", d:strftime("%F %B"))
    eq("2026-12-07 December", d:strftime("%F %B", "maya"))
  end)

  it("has no date before the calendar's first year", function()
    -- the Islamic epoch: Julian 622-07-16, proleptic Gregorian 622-07-19
    eq(nil, date.calendar_date(days("0622-07-18"), "islamic"))
    local c = date.calendar_date(days("0622-07-19"), "islamic")
    eq({ 1, 1, 1 }, { c.year, c.month, c.day })
  end)
end)

describe("time_stamp_custom_calendar", function()
  local lines = { "* H", "", "A <2026-12-07 Mon> b [2026-12-07 Mon 09:00-10:30] c <2026-03-20 Fri>--<2026-03-21 Sat>." }

  describe("with the custom display on", function()
    with_config({
      display_custom_times = true,
      time_stamp_custom_calendar = "persian",
      time_stamp_custom_formats = { "%Y-%m-%d %a", "%Y-%m-%d %a %H:%M" },
    })

    it("shows the buffer's timestamps in the calendar", function()
      local buf = org_buffer({ "* X <2026-12-07 Mon 09:00> [2026-03-21 Sat +1y]" }, { 1, 0 })
      ts.refresh_custom_display(buf)
      local ns = vim.api.nvim_get_namespaces()["org.timestamps.custom"]
      local texts = {}
      for _, m in ipairs(vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })) do
        texts[#texts + 1] = m[4].virt_text[1][1]
      end
      eq({ "1405-09-16 Mon 09:00", "1405-01-01 Sat" }, texts)
      -- the file keeps its Gregorian timestamps
      eq({ "* X <2026-12-07 Mon 09:00> [2026-03-21 Sat +1y]" }, buf_lines(buf))
    end)

    it("exports the timestamps in the calendar", function()
      eq(
        "* H\n\nA 1405-09-16 Mon b 1405-09-16 Mon 09:00--1405-09-16 Mon 10:30 c 1404-12-29 Fri--1405-01-01 Sat.\n",
        export.to_string("org", { lines = lines, body_only = true })
      )
    end)

    it("previews the date prompt in the calendar", function()
      local calendar = require("org.calendar")
      eq("<1405-09-16 Mon>", calendar.preview(date.parse("<2026-12-07 Mon>")))
      eq("[1405-09-16 Mon 09:05-10:00]", calendar.preview(date.parse("<2026-12-07 Mon 09:05-10:00>"), true))
    end)
  end)

  describe("left Gregorian", function()
    with_config({ display_custom_times = true, time_stamp_custom_formats = { "%Y-%m-%d %a", "%Y-%m-%d %a %H:%M" } })

    it("exports as before", function()
      eq(
        "* H\n\nA 2026-12-07 Mon b 2026-12-07 Mon 09:00--2026-12-07 Mon 10:30 c 2026-03-20 Fri--2026-03-21 Sat.\n",
        export.to_string("org", { lines = lines, body_only = true })
      )
    end)
  end)

  describe("in ODT date fields", function()
    with_config({ time_stamp_custom_calendar = "islamic", time_stamp_custom_formats = { "%e %B %Y", "%e %B %Y %H:%M" } })

    it("shows the calendar and keeps the ISO date value", function()
      local config = require("org.config")
      local saved = config.opts.export.odt.use_date_fields
      config.opts.export.odt.use_date_fields = true
      local out = vim.fn.tempname() .. ".odt"
      require("org.export.odt").export_file({ "A <2026-12-07 Mon>." }, {}, { output = out })
      config.opts.export.odt.use_date_fields = saved
      local c = require("org.export.zip").read(out, "content.xml")
      ok(
        c:find(
          '<text:date text:date-value="2026-12-07" style:data-style-name="OrgDate1" text:fixed="true">26 Jumada II 1448</text:date>',
          1,
          true
        ),
        c
      )
    end)
  end)
end)

describe("api.format_date and api.calendar_date", function()
  it("are in API 1.8", function()
    ok(api.has("1.8"))
  end)

  it("format any date the API takes", function()
    eq("1405-09-16 Azar", api.format_date("2026-12-07", "%Y-%m-%d %B", "persian"))
    eq("1448-06-26", api.format_date({ year = 2026, month = 12, day = 7 }, "%F", "islamic"))
    eq("2026-12-07", api.format_date(date.parse("<2026-12-07 Mon>"), "%F"))
    eq("2026-12-07", api.format_date(api.date("2026-12-07"), "%F", "gregorian"))
  end)

  it("return an error for an unknown calendar or date", function()
    eq({ nil, "unknown calendar: maya" }, { api.format_date("2026-12-07", "%F", "maya") })
    local res, err = api.format_date("nope", "%F", "persian")
    eq(nil, res)
    ok(err)
    eq({ nil, "unknown calendar: gregorian" }, { api.calendar_date("2026-12-07", "gregorian") })
    eq(nil, (api.calendar_date("0500-01-01", "islamic")))
  end)

  it("give the date's fields in the calendar", function()
    eq(
      { calendar = "persian", year = 1405, month = 9, day = 16, yday = 262, month_name = "Azar" },
      api.calendar_date("2026-12-07", "persian")
    )
    eq(
      { calendar = "islamic", year = 1448, month = 6, day = 26, yday = 174, month_name = "Jumada II" },
      api.calendar_date("2026-12-07", "islamic")
    )
  end)

  it("give agenda day headers in the calendar through format_date", function()
    local config = require("org.config")
    local saved = config.opts.agenda.format_date
    config.opts.agenda.format_date = function(d)
      return api.format_date(d, "%A %e %B %Y", "persian")
    end
    local header = require("org.agenda.render").format_date(days("2026-12-07"))
    config.opts.agenda.format_date = saved
    eq("Monday 16 Azar 1405", header)
  end)
end)

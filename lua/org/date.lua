---@mod org.date Timestamps
---
--- Pure-Lua org timestamps. Day arithmetic uses a proleptic Gregorian day
--- number (days since 1970-01-01), so DST never shifts a date.
---
--- A timestamp object:
---   year, month, day            integers
---   hour, min                   integers or nil (no time)
---   end_hour, end_min           time range within the day (<... 10:00-11:00>)
---   active                      boolean (<...> vs [...])
---   repeater                    { type = "+"|"++"|".+", value = n, unit = "h|d|w|m|y", max = {value, unit}? }
---   warning                     { type = "-"|"--", value = n, unit = "h|d|w|m|y" }
---   range_end                   another timestamp for <a>--<b> ranges (set by parse_all)

local M = {}

--- A timestamp's repeater: `+1w`, `++2d`, `.+1m`, with an optional
--- maximum `/3d` (org-habit).
---@class org.DateRepeater
---@field type string "+", "++" or ".+"
---@field value integer
---@field unit string one of h d w m y
---@field max? { value: integer, unit: string }

--- A timestamp's warning period or delay: `-2d`, `--1w`.
---@class org.DateWarning
---@field type string "-" or "--"
---@field value integer
---@field unit string one of h d w m y

---@class org.Date
---@field year integer
---@field month integer
---@field day integer
---@field hour? integer
---@field min? integer
---@field end_hour? integer
---@field end_min? integer
---@field active boolean
---@field repeater? org.DateRepeater
---@field warning? org.DateWarning
---@field range_end? org.Date
local Date = {}
Date.__index = Date
M.Date = Date

M.DAY_NAMES = { "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun" }
M.DAY_NAMES_LONG = { "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday" }
M.MONTH_NAMES = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
M.MONTH_NAMES_LONG = {
  "January",
  "February",
  "March",
  "April",
  "May",
  "June",
  "July",
  "August",
  "September",
  "October",
  "November",
  "December",
}

local floor = math.floor

--- Days since 1970-01-01 for a civil date (Howard Hinnant's algorithm).
function M.days_from_civil(y, m, d)
  y = m <= 2 and y - 1 or y
  local era = floor(y / 400)
  local yoe = y - era * 400
  local mp = m > 2 and m - 3 or m + 9
  local doy = floor((153 * mp + 2) / 5) + d - 1
  local doe = yoe * 365 + floor(yoe / 4) - floor(yoe / 100) + doy
  return era * 146097 + doe - 719468
end

--- Civil date for a day number.
function M.civil_from_days(z)
  z = z + 719468
  local era = floor(z / 146097)
  local doe = z - era * 146097
  local yoe = floor((doe - floor(doe / 1460) + floor(doe / 36524) - floor(doe / 146096)) / 365)
  local y = yoe + era * 400
  local doy = doe - (365 * yoe + floor(yoe / 4) - floor(yoe / 100))
  local mp = floor((5 * doy + 2) / 153)
  local d = doy - floor((153 * mp + 2) / 5) + 1
  local m = mp < 10 and mp + 3 or mp - 9
  return (m <= 2 and y + 1 or y), m, d
end

function M.is_leap(y)
  return (y % 4 == 0 and y % 100 ~= 0) or y % 400 == 0
end

function M.days_in_month(y, m)
  local dim = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
  if m == 2 and M.is_leap(y) then
    return 29
  end
  return dim[m]
end

--- Copy of a repeater or warning (plain tables; faster than vim.deepcopy,
--- which matters as dates are cloned a lot in the agenda).
local function copy_spec(s)
  local c = {}
  for k, v in pairs(s) do
    c[k] = type(v) == "table" and copy_spec(v) or v
  end
  return c
end

--- A timestamp from its fields (repeater and warning are copied).
---@param t? table the fields of an org.Date, any of them left out
---@return org.Date
function Date.new(t)
  t = t or {}
  local self = setmetatable({
    year = t.year,
    month = t.month,
    day = t.day,
    hour = t.hour,
    min = t.min,
    end_hour = t.end_hour,
    end_min = t.end_min,
    active = t.active ~= false,
    repeater = t.repeater and copy_spec(t.repeater) or nil,
    warning = t.warning and copy_spec(t.warning) or nil,
    range_end = t.range_end,
  }, Date)
  if self.hour and not self.min then
    self.min = 0
  end
  return self
end

--- A new date from a day number (no time).
function M.from_days(n, t)
  local y, m, d = M.civil_from_days(n)
  local o = { year = y, month = m, day = d }
  if t then
    for k, v in pairs(t) do
      if o[k] == nil then
        o[k] = v
      end
    end
  end
  return Date.new(o)
end

--- Hours after midnight that still count as the previous day
--- (org-extend-today-until).
local function extend_today_until()
  local ok, config = pcall(require, "org.config")
  local v = ok and config.opts and config.opts.extend_today_until or 0
  return tonumber(v) or 0
end

--- Today (no time component). Before `extend_today_until` o'clock this is
--- still the previous day, like Emacs `org-today`.
function M.today()
  local t = os.date("*t", os.time() - extend_today_until() * 3600)
  return Date.new({ year = t.year, month = t.month, day = t.day })
end

--- Now (with hour & minute).
function M.now()
  local t = os.date("*t")
  return Date.new({ year = t.year, month = t.month, day = t.day, hour = t.hour, min = t.min })
end

--- The last clock-out time of the subtree of `hl`: the end of the first
--- closed CLOCK line after the headline (org-clock-get-last-clock-out-time).
---@param hl? org.Headline
---@return org.Date|nil
function M.last_clock_out(hl)
  if not (hl and hl.file and hl.file.lines) then
    return nil
  end
  local lines = hl.file.lines
  local last = hl.end_line or #lines
  for i = hl.line + 1, last do
    local stop = lines[i] and lines[i]:match("^%s*CLOCK:.*%]%-%-(%[[^%]]+%])")
    if stop then
      local d = M.parse(stop)
      if d then
        return d:clone({ active = false })
      end
    end
  end
  return nil
end

--- `d` with its minutes rounded to a multiple of `r`, like org-current-time
--- with ROUNDING-MINUTES: `(round MIN R)` takes a tie to the even multiple
--- (with 10, 10:25 is 10:20 and 10:35 is 10:40); the hour and the day carry
--- over. `d` itself when `r` is below 2.
---@param d org.Date
---@param r? integer
---@return org.Date
function M.round_minutes(d, r)
  r = tonumber(r) or 0
  if r <= 1 then
    return d
  end
  -- min / r is exact for a tie (an odd number of halves)
  local q = d.min / r
  local f = floor(q)
  if q - f > 0.5 or (q - f == 0.5 and f % 2 == 1) then
    f = f + 1
  end
  return d:add(r * f - d.min, "min")
end

--- The time recorded by CLOSED, LAST_REPEAT and log notes
--- (org-current-effective-time): now, rounded to
--- `time_stamp_rounding_minutes[1]` like org-current-time; with
--- `use_last_clock_out_time_as_effective_time` and a headline, the last
--- clock-out time of its subtree; with `use_effective_time`, before
--- `extend_today_until` o'clock it is 23:59 of the previous day.
---@param hl? org.Headline
function M.effective_now(hl)
  local ok, config = pcall(require, "org.config")
  local now = M.round_minutes(M.now(), ok and (config.opts.time_stamp_rounding_minutes or {})[1] or 0)
  if ok and config.opts.use_last_clock_out_time_as_effective_time then
    local out = M.last_clock_out(hl)
    if out then
      return out
    end
  end
  if ok and config.opts.use_effective_time and now.hour < extend_today_until() then
    local y = now:add(-1, "d")
    return y:clone({ hour = 23, min = 59 })
  end
  return now
end

function M.today_days()
  local t = M.today()
  return M.days_from_civil(t.year, t.month, t.day)
end

--- From a unix time.
function M.from_time(epoch, with_time)
  local t = os.date("*t", epoch)
  return Date.new({
    year = t.year,
    month = t.month,
    day = t.day,
    hour = with_time and t.hour or nil,
    min = with_time and t.min or nil,
  })
end

function Date:clone(overrides)
  local c = Date.new(self)
  if overrides then
    for k, v in pairs(overrides) do
      if v == vim.NIL then
        c[k] = nil
      else
        c[k] = v
      end
    end
  end
  return c
end

--- Day number (days since epoch).
function Date:days()
  return M.days_from_civil(self.year, self.month, self.day)
end

--- ISO weekday: 1 = Monday ... 7 = Sunday.
function Date:weekday()
  return (self:days() + 3) % 7 + 1
end

function Date:dayname()
  return M.DAY_NAMES[self:weekday()]
end

function Date:has_time()
  return self.hour ~= nil
end

--- Minutes since epoch (local wall time; time defaults to 00:00).
function Date:minutes()
  return self:days() * 1440 + (self.hour or 0) * 60 + (self.min or 0)
end

--- Minutes for the end of a time range, or nil.
function Date:end_minutes()
  if self.end_hour then
    return self:days() * 1440 + self.end_hour * 60 + (self.end_min or 0)
  end
end

--- Unix time of `d` by os.time (local timezone), or nil when the C library
--- can't represent it (the Windows runtime before 1970 or after 3000).
---@param d org.Date
---@return integer|nil
local function os_time(d)
  return os.time({
    year = d.year,
    month = d.month,
    day = d.day,
    hour = d.hour or 0,
    min = d.min or 0,
    sec = 0,
    isdst = nil,
  })
end

local utc_offset

--- Unix time (via os.time, local timezone). A date os.time can't represent
--- is its wall time as UTC less the zone's offset early in 1970, so the
--- order of dates and the minutes between them still hold.
---@return integer
function Date:to_time()
  return os_time(self) or (self:minutes() * 60 - utc_offset(2 * 86400))
end

--- Actual elapsed minutes between local timestamps. Civil minutes remain
--- useful for calendar arithmetic, but clock durations must account for DST.
function M.elapsed_minutes(start, stop)
  return (stop:to_time() - start:to_time()) / 60
end

--- Set the TZ environment variable (nil: unset it) and make local time
--- (`os.date`, `os.time`) follow it. Lua uses localtime_r(), which on glibc
--- keeps the zone it first read; Neovim's strftime() calls tzset() when TZ
--- changed.
---@param tz string?
function M.set_tz(tz)
  vim.env.TZ = tz
  vim.fn.strftime("%Z", 0)
end

---------------------------------------------------------------------------
-- Other calendars
---------------------------------------------------------------------------

--- Calendars a date can be shown in (`time_stamp_custom_calendar`):
--- the Gregorian one Org timestamps are written in, the Persian (Jalali,
--- Solar Hijri) one of Iran (|org.persian_calendar|) and the arithmetic
--- Islamic (Hijri) one of cal-islam.el.
M.CALENDARS = { "gregorian", "persian", "islamic" }

--- The date of day number `days` in `calendar` ("persian", "islamic"):
--- its year, month, day, day of the year and month name. nil for the
--- Gregorian calendar, an unknown one, or a day before the calendar's
--- first year.
---@param days integer
---@param calendar? string
---@return {year: integer, month: integer, day: integer, yday: integer, month_name: string}|nil
function M.calendar_date(days, calendar)
  if calendar ~= "persian" and calendar ~= "islamic" then
    return nil
  end
  if calendar == "persian" then
    local persian = require("org.persian_calendar")
    local y, m, d = persian.from_days(days)
    if not y then
      return nil
    end
    return { year = y, month = m, day = d, yday = days - persian.to_days(y, 1, 1) + 1, month_name = persian.MONTHS[m] }
  end
  local cal = require("org.agenda.calendars")
  local islamic = require("org.agenda.holidays.islamic")
  local abs = days + cal.EPOCH_ABS
  local m, d, y = islamic.from_absolute(abs)
  if y < 1 then
    return nil
  end
  return {
    year = y,
    month = m,
    day = d,
    yday = abs - islamic.to_absolute(1, 1, y) + 1,
    month_name = cal.ISLAMIC_MONTHS[m],
  }
end

--- format-time-string of the date (see |M.format_time_string|). With
--- `calendar` ("persian", "islamic"), the date directives (%Y %y %C %m %d
--- %e %j %b %B and those built on them: %D %F %x %c) are in that
--- calendar, %b being the full month name as these calendars have no
--- abbreviations. The weekday, time and week directives stay as they are
--- (the ISO week ones, %G %g %V, are Gregorian by definition). A date
--- before the calendar's first year is shown in the Gregorian one.
---@param fmt string
---@param calendar? string
---@return string
function Date:strftime(fmt, calendar)
  local cal = calendar and M.calendar_date(self:days(), calendar)
  local time = os_time(self)
  if time and not cal then
    return M.format_time_string(fmt, time)
  end
  -- out of the C library's range (os.date can't decode it either), or in
  -- another calendar: the fields come from the date itself
  local days = self:days()
  local y, m, d = M.civil_from_days(days)
  local fields = {
    year = y,
    month = m,
    day = d,
    hour = self.hour or 0,
    min = self.min or 0,
    sec = 0,
    wday = self:weekday() % 7 + 1,
    yday = days - M.days_from_civil(y, 1, 1) + 1,
  }
  if cal then
    fields.iso_year, fields.iso_yday = fields.year, fields.yday
    fields.year, fields.month, fields.day, fields.yday = cal.year, cal.month, cal.day, cal.yday
    fields.month_name = cal.month_name
  end
  return M.format_time_string(fmt, time or self:to_time(), fields)
end

---------------------------------------------------------------------------
-- format-time-string
---------------------------------------------------------------------------

local WDAY_SHORT = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
local WDAY_LONG = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }

--- UTC offset in seconds of the local zone at UNIX time T (0 when the C
--- library can't decode T).
function utc_offset(t)
  local l, u = os.date("*t", t), os.date("!*t", t)
  if not (l and u) then
    return 0
  end
  return (M.days_from_civil(l.year, l.month, l.day) - M.days_from_civil(u.year, u.month, u.day)) * 86400
    + (l.hour - u.hour) * 3600
    + (l.min - u.min) * 60
    + (l.sec - u.sec)
end

--- ISO 8601 week-based year and week number.
local function iso_week(year, yday, wday)
  local function p(y)
    return (y + floor(y / 4) - floor(y / 100) + floor(y / 400)) % 7
  end
  local function weeks(y)
    return (p(y) == 4 or p(y - 1) == 3) and 53 or 52
  end
  local isow = wday == 1 and 7 or wday - 1
  local w = floor((yday - isow + 10) / 7)
  if w < 1 then
    return year - 1, weeks(year - 1)
  elseif w > weeks(year) then
    return year + 1, 1
  end
  return year, w
end

--- Emacs `format-time-string` of FMT at TIME (UNIX seconds, default now)
--- in the local zone, with English names (Emacs in the C locale) and the
--- same directives on every platform: %a %A %b %B %c %C %d %D %e %F %g %G
--- %h %H %I %j %k %l %m %M %n %N %p %P %q %r %R %s %S %t %T %u %U %V %w %W
--- %x %X %y %Y %z %:z %::z %Z %%, the flags `-` (no padding), `_` (spaces),
--- `0` (zeros), `^` (upper case), `#` (swap case), a field width, and the
--- ignored E / O modifiers. `fields` (an os.date("*t") table) is used
--- in place of decoding TIME, for a date the C library can't decode or
--- one in another calendar: then `month_name` replaces the month names,
--- and `iso_year` / `iso_yday` (the Gregorian year and day of the year)
--- give the ISO week.
---@param fmt string
---@param time? integer
---@param fields? table
---@return string
function M.format_time_string(fmt, time, fields)
  time = time or os.time()
  local t = fields or os.date("*t", time)
  local out = {}
  local i, n = 1, #fmt
  while i <= n do
    local pct = fmt:find("%", i, true)
    if not pct then
      out[#out + 1] = fmt:sub(i)
      break
    end
    out[#out + 1] = fmt:sub(i, pct - 1)
    local j = pct + 1
    local flags = fmt:match("^[-_0^#]*", j)
    j = j + #flags
    local width = fmt:match("^%d+", j)
    j = j + (width and #width or 0)
    local colons = fmt:match("^:*", j)
    j = j + #colons
    local mod = fmt:match("^[EO]", j)
    j = j + (mod and 1 or 0)
    local c = fmt:sub(j, j)
    local pad = flags:gsub("[%^#]", ""):sub(-1) -- the last padding flag wins
    pad = pad ~= "" and pad or nil
    local upcase, swapcase = flags:find("^", 1, true), flags:find("#", 1, true)
    width = tonumber(width)
    --- A number with its default digits and padding character.
    local function num(v, digits, padch)
      local w = width or digits
      local s = tostring(v)
      if pad == "-" then
        return s
      end
      local ch = pad == "_" and " " or pad == "0" and "0" or padch or "0"
      return string.rep(ch, w - #s) .. s
    end
    local value, is_text
    if c == "a" then
      value, is_text = WDAY_SHORT[t.wday], true
    elseif c == "A" then
      value, is_text = WDAY_LONG[t.wday], true
    elseif c == "b" or c == "h" then
      value, is_text = t.month_name or M.MONTH_NAMES[t.month], true
    elseif c == "B" then
      value, is_text = t.month_name or M.MONTH_NAMES_LONG[t.month], true
    elseif c == "p" or c == "P" then
      value, is_text = t.hour < 12 and "AM" or "PM", true
      if c == "P" or swapcase then
        value, swapcase = value:lower(), nil
      end
    elseif c == "Z" then
      local zone = (os.date("%Z", time) or "") --[[@as string]]
      value, is_text = zone, true
      if swapcase then
        value, swapcase = value:lower(), nil
      end
    elseif c == "c" then
      value, is_text = M.format_time_string("%a %b %e %H:%M:%S %Y", time, fields), true
    elseif c == "D" or c == "x" then
      value, is_text = M.format_time_string("%m/%d/%y", time, fields), true
    elseif c == "F" then
      value, is_text = M.format_time_string("%Y-%m-%d", time, fields), true
    elseif c == "r" then
      value, is_text = M.format_time_string("%I:%M:%S %p", time, fields), true
    elseif c == "R" then
      value, is_text = M.format_time_string("%H:%M", time, fields), true
    elseif c == "T" or c == "X" then
      value, is_text = M.format_time_string("%H:%M:%S", time, fields), true
    elseif c == "n" then
      value = "\n"
    elseif c == "t" then
      value = "\t"
    elseif c == "%" then
      value = "%"
    elseif c == "C" then
      value = num(floor(t.year / 100), 2)
    elseif c == "d" then
      value = num(t.day, 2)
    elseif c == "e" then
      value = num(t.day, 2, " ")
    elseif c == "g" or c == "G" then
      local y = iso_week(t.iso_year or t.year, t.iso_yday or t.yday, t.wday)
      value = c == "g" and num(y % 100, 2) or num(y, 1)
    elseif c == "H" then
      value = num(t.hour, 2)
    elseif c == "I" then
      value = num((t.hour + 11) % 12 + 1, 2)
    elseif c == "j" then
      value = num(t.yday, 3)
    elseif c == "k" then
      value = num(t.hour, 2, " ")
    elseif c == "l" then
      value = num((t.hour + 11) % 12 + 1, 2, " ")
    elseif c == "m" then
      value = num(t.month, 2)
    elseif c == "M" then
      value = num(t.min, 2)
    elseif c == "N" then
      -- no sub-second precision: the width is the number of digits
      value = string.rep("0", width or 9)
    elseif c == "q" then
      value = num(floor((t.month - 1) / 3) + 1, 1)
    elseif c == "s" then
      value = num(time, 1)
    elseif c == "S" then
      value = num(t.sec, 2)
    elseif c == "u" then
      value = num(t.wday == 1 and 7 or t.wday - 1, 1)
    elseif c == "U" then
      value = num(floor((t.yday - 1 + 7 - (t.wday - 1)) / 7), 2)
    elseif c == "V" then
      local _, w = iso_week(t.iso_year or t.year, t.iso_yday or t.yday, t.wday)
      value = num(w, 2)
    elseif c == "w" then
      value = num(t.wday - 1, 1)
    elseif c == "W" then
      value = num(floor((t.yday - 1 + 7 - (t.wday + 5) % 7) / 7), 2)
    elseif c == "y" then
      value = num(t.year % 100, 2)
    elseif c == "Y" then
      value = num(t.year, 1)
    elseif c == "z" then
      local off = utc_offset(time)
      local sign = off < 0 and "-" or "+"
      off = math.abs(off)
      local h, m, s = floor(off / 3600), floor(off % 3600 / 60), off % 60
      if colons == "" then
        value = string.format("%s%02d%02d", sign, h, m)
      elseif colons == ":" then
        value = string.format("%s%02d:%02d", sign, h, m)
      else
        value = string.format("%s%02d:%02d:%02d", sign, h, m, s)
      end
    else
      -- unknown directive: copied as is
      value = fmt:sub(pct, j)
    end
    if is_text then
      if width and pad ~= "-" then
        value = string.rep(pad == "0" and "0" or " ", width - #value) .. value
      end
      if upcase or swapcase then
        value = value:upper()
      end
    end
    out[#out + 1] = value
    i = j + 1
  end
  return table.concat(out)
end

--- Compare two dates. With `day_only`, the time is ignored.
---@return integer -1, 0, 1
function Date:compare(other, day_only)
  local a, b
  if day_only then
    a, b = self:days(), other:days()
  else
    a, b = self:minutes(), other:minutes()
  end
  if a < b then
    return -1
  elseif a > b then
    return 1
  end
  return 0
end

function Date:is_same_day(other)
  return self:days() == other:days()
end

function Date.__eq(a, b)
  return a:minutes() == b:minutes()
end

function Date.__lt(a, b)
  return a:minutes() < b:minutes()
end

function Date.__le(a, b)
  return a:minutes() <= b:minutes()
end

--- Return a new date shifted by `n` units. Units: min, h, d, w, m, y.
--- Months and years keep the day and roll over like Emacs (`Jan 31` + 1m
--- = `Mar 3`); with `clamp`, the day is clamped to the month's last day
--- instead (calendar movement).
function Date:add(n, unit, clamp)
  unit = unit or "d"
  local c = self:clone()
  if n == 0 then
    return c
  end
  if unit == "d" or unit == "w" then
    local days = unit == "w" and n * 7 or n
    local y, m, d = M.civil_from_days(self:days() + days)
    c.year, c.month, c.day = y, m, d
  elseif unit == "m" or unit == "y" then
    local months = unit == "y" and n * 12 or n
    local total = self.year * 12 + (self.month - 1) + months
    local y, m = floor(total / 12), total % 12 + 1
    if clamp then
      c.year, c.month, c.day = y, m, math.min(self.day, M.days_in_month(y, m))
    else
      c.year, c.month, c.day = M.civil_from_days(M.days_from_civil(y, m, 1) + self.day - 1)
    end
  elseif unit == "h" or unit == "min" then
    local minutes = unit == "h" and n * 60 or n
    local dur = c.end_hour and ((c.end_hour * 60 + c.end_min) - (c.hour * 60 + c.min)) or nil
    local total = self:minutes() + minutes
    local days = floor(total / 1440)
    local rem = total - days * 1440
    local y, m, d = M.civil_from_days(days)
    c.year, c.month, c.day = y, m, d
    c.hour = floor(rem / 60)
    c.min = rem % 60
    if dur then
      local e = c.hour * 60 + c.min + dur
      c.end_hour, c.end_min = floor(e / 60) % 24, e % 60
    end
  else
    error("unknown date unit: " .. tostring(unit))
  end
  return c
end

--- `d` shifted like org-timestamp-change: hours or minutes on a date
--- without a time count from 00:00 and move the day only when they cross
--- one; the date keeps having no time.
---@param d org.Date
---@param n integer
---@param unit string
---@return org.Date
local function change(d, n, unit)
  local c = d:add(n, unit)
  if (unit == "h" or unit == "min") and not d.hour then
    c = c:clone({ hour = vim.NIL, min = vim.NIL, end_hour = vim.NIL, end_min = vim.NIL })
  end
  return c:normalize()
end

--- The date with a local time that doesn't exist (skipped by a daylight
--- saving change) moved to the one Emacs's encode-time gives: 02:30 on a
--- spring-forward day in New York is 03:30. A range's end time moves by
--- as much. Other dates are returned as they are.
---@return org.Date
function Date:normalize()
  local time = self.hour and os_time(self)
  if not time then
    -- no time, or one the C library can't represent: left as written
    return self
  end
  local t = os.date("*t", time) --[[@as osdate]]
  local min = self.min or 0
  if t.hour == self.hour and t.min == min and t.day == self.day then
    return self
  end
  -- only forward, out of a gap (encode-time); a C library that maps the
  -- time to an earlier one (the Windows runtime) leaves it as written
  local moved = (M.days_from_civil(t.year, t.month, t.day) - self:days()) * 1440
    + (t.hour * 60 + t.min)
    - (self.hour * 60 + min)
  if moved <= 0 then
    return self
  end
  local c = self:clone({ year = t.year, month = t.month, day = t.day, hour = t.hour, min = t.min })
  if self.end_hour then
    local delta = (t.hour * 60 + t.min) - (self.hour * 60 + min)
    if t.day ~= self.day then
      delta = delta + 1440 * (M.days_from_civil(t.year, t.month, t.day) - self:days())
    end
    local e = (self.end_hour * 60 + (self.end_min or 0) + delta) % 1440
    c.end_hour, c.end_min = floor(e / 60), e % 60
  end
  return c
end

--- Shift the start and range end together (org-timestamp-change: a date
--- without a time stays without one).
---@param n integer
---@param unit? string
---@return org.Date
function Date:add_with_range(n, unit)
  unit = unit or "d"
  local c = change(self, n, unit)
  if self.range_end then
    c.range_end = change(self.range_end, n, unit)
  end
  return c
end

function Date:start_of(what)
  if what == "week" then
    return M.from_days(self:days() - (self:weekday() - 1))
  elseif what == "month" then
    return Date.new({ year = self.year, month = self.month, day = 1 })
  elseif what == "year" then
    return Date.new({ year = self.year, month = 1, day = 1 })
  end
  return self:clone({ hour = vim.NIL, min = vim.NIL, end_hour = vim.NIL, end_min = vim.NIL })
end

--- Days from today to this date (positive = future).
function Date:days_from_today()
  return self:days() - M.today_days()
end

local function fmt_time(h, m)
  return string.format("%02d:%02d", h, m)
end

--- Format the timestamp in org syntax: `<2026-09-23 Wed 10:00-11:00 +1w -2d>`
---@param opts? { brackets?: boolean, range?: boolean } `range = false` leaves out a range's end
function Date:to_string(opts)
  opts = opts or {}
  local parts = { string.format("%04d-%02d-%02d %s", self.year, self.month, self.day, self:dayname()) }
  if self.hour then
    local t = fmt_time(self.hour, self.min or 0)
    if self.end_hour then
      t = t .. "-" .. fmt_time(self.end_hour, self.end_min or 0)
    end
    parts[#parts + 1] = t
  end
  local r = self.repeater
  if r then
    local s = r.type .. r.value .. r.unit
    local max = r.max
    if max then
      s = s .. "/" .. max.value .. max.unit
    end
    parts[#parts + 1] = s
  end
  if self.warning then
    parts[#parts + 1] = self.warning.type .. self.warning.value .. self.warning.unit
  end
  local body = table.concat(parts, " ")
  if opts.brackets == false then
    return body
  end
  local open, close = "<", ">"
  if not self.active then
    open, close = "[", "]"
  end
  local s = open .. body .. close
  if self.range_end and opts.range ~= false then
    s = s .. "--" .. self.range_end:to_string({ range = false })
  end
  return s
end

Date.__tostring = Date.to_string

--- Plain `YYYY-MM-DD`.
function Date:to_date_string()
  return string.format("%04d-%02d-%02d", self.year, self.month, self.day)
end

function Date:time_string()
  if not self.hour then
    return nil
  end
  local t = fmt_time(self.hour, self.min or 0)
  if self.end_hour then
    t = t .. "-" .. fmt_time(self.end_hour, self.end_min or 0)
  end
  return t
end

---------------------------------------------------------------------------
-- Parsing
---------------------------------------------------------------------------

local UNIT = "[hdwmy]"
local REPEATER = "^([%.%+]?%+)(%d+)(" .. UNIT .. ")(.*)$"
local REPEATER_MAX = "^/(%d+)(" .. UNIT .. ")$"
local WARNING = "^(%-%-?)(%d+)(" .. UNIT .. ")$"

--- A timestamp from its date fields (strings) and the text after the date.
local function parse_fields(y, mo, d, rest, active)
  local ts = Date.new({ year = tonumber(y), month = tonumber(mo), day = tonumber(d), active = active })
  if ts.month < 1 or ts.month > 12 or ts.day < 1 or ts.day > 31 then
    return nil
  end
  for token in rest:gmatch("%S+") do
    -- dispatch on the first character: day names (in any language) and
    -- other words are ignored without trying every pattern
    local c = token:byte(1)
    if c >= 48 and c <= 57 then -- a digit: a time or time range
      local h1, m1, h2, m2 = token:match("^(%d%d?):(%d%d)%-(%d%d?):(%d%d)$")
      if h1 then
        ts.hour, ts.min, ts.end_hour, ts.end_min = tonumber(h1), tonumber(m1), tonumber(h2), tonumber(m2)
      else
        local h, m = token:match("^(%d%d?):(%d%d)$")
        if h then
          ts.hour, ts.min = tonumber(h), tonumber(m)
        end
      end
    elseif c == 43 or c == 46 then -- "+" or ".": a repeater
      local rtype, rval, runit, rest2 = token:match(REPEATER)
      if rtype and (rtype == "+" or rtype == "++" or rtype == ".+") then
        -- the patterns capture digits only: tonumber can't fail
        ts.repeater = {
          type = rtype,
          value = tonumber(rval) --[[@as integer]],
          unit = runit,
        }
        local mv, mu = rest2:match(REPEATER_MAX)
        if mv then
          ts.repeater.max = {
            value = tonumber(mv) --[[@as integer]],
            unit = mu,
          }
        end
      end
    elseif c == 45 then -- "-": a warning or delay
      local wtype, wval, wunit = token:match(WARNING)
      if wtype then
        ts.warning = {
          type = wtype,
          value = tonumber(wval) --[[@as integer]],
          unit = wunit,
        }
      end
    end
  end
  return ts
end

-- `<` or `[`, the date (year, month, day), the rest, and `>` or `]`
local STAMP = "([<%[])(%d%d%d%d)%-(%d%d?)%-(%d%d?)([^<>%[%]\n]-)([>%]])"
local STAMP_AT = "^" .. STAMP
local RANGE_END_AT = "^%-%-" .. STAMP

--- Parse a single timestamp string like `<2026-09-23 Wed>` or `[2026-09-23]`.
---@param str string?
---@return org.Date|nil
function M.parse(str)
  if not str then
    return nil
  end
  local list = M.parse_all(str)
  return list[1] and list[1].date or nil
end

--- Where the next `<YYYY-` or `[YYYY-` at or after `init` starts. Plain
--- searches for the dash and an anchored check are much faster than an
--- unanchored pattern scan, and most lines have no timestamp.
local function stamp_start(line, init)
  local p = init + 5
  while true do
    p = line:find("-", p, true)
    if not p then
      return nil
    end
    if line:find("^[<%[]%d%d%d%d%-", p - 5) then
      return p - 5
    end
    p = p + 1
  end
end

--- Find every timestamp in a line.
--- Returns list of { date, start_col, end_col (1-based, inclusive), raw }.
--- `<a>--<b>` ranges yield one entry whose date has `range_end`.
function M.parse_all(line)
  local out = {}
  local init = 1
  while true do
    local s = stamp_start(line, init)
    if not s then
      break
    end
    local _, e, open, y, mo, d, rest, close = line:find(STAMP_AT, s)
    local active = open == "<"
    if not e then
      e = s
    elseif (active and close == ">") or (not active and close == "]") then
      local ts = parse_fields(y, mo, d, rest, active)
      if ts then
        local item = { date = ts, start_col = s, end_col = e, raw = line:sub(s, e) }
        -- range?
        local rs, re, ropen, ry, rmo, rd, rrest, rclose = line:find(RANGE_END_AT, e + 1)
        if rs and ((ropen == "<" and rclose == ">") or (ropen == "[" and rclose == "]")) then
          local ts2 = parse_fields(ry, rmo, rd, rrest, ropen == "<")
          if ts2 then
            ts.range_end = ts2
            item.end_col = re
            item.raw = line:sub(s, re)
            e = re
          end
        end
        out[#out + 1] = item
      end
    end
    init = e + 1
  end
  return out
end

--- Timestamp at a 1-based byte column of a line (or nil).
function M.at_col(line, col)
  for _, item in ipairs(M.parse_all(line)) do
    if col >= item.start_col and col <= item.end_col then
      return item
    end
  end
end

--- Duration string `H:MM` for minutes.
function M.format_duration(minutes)
  local neg = minutes < 0
  minutes = math.abs(floor(minutes + 0.5))
  local s = string.format("%d:%02d", floor(minutes / 60), minutes % 60)
  return neg and "-" .. s or s
end

--- Duration string for minutes (org-duration-from-minutes), formatted by
--- `fmt` or the `duration_format` option ("d h:mm" by default: `H:MM`, or
--- `Nd H:MM` from one day on). See |org.duration|.
---@param minutes number
---@param fmt? string|table
function M.duration_to_string(minutes, fmt)
  return require("org.duration").from_minutes(minutes, fmt)
end

--- Minutes of a duration (org-duration-to-minutes): `H:MM`, `H:MM:SS`,
--- `1h30min`, `90`, `1d 2:00`, `1.5h`, with the units of `duration_units`.
--- nil when the string is not a duration.
function M.parse_duration(str)
  if str == nil then
    return nil
  end
  return (require("org.duration").to_minutes(str))
end

---------------------------------------------------------------------------
-- Repeaters
---------------------------------------------------------------------------

local next_repeat

--- Next occurrence for a repeated timestamp when marked DONE
--- (org-auto-repeat-maybe). Like Emacs, a `--N` delay is dropped from the
--- shifted timestamp: it only postponed the first occurrence.
---@param ts org.Date
---@param now? org.Date defaults to M.now()
---@param today? org.Date the day `.+` and `++` count from (default: org-today of `now`)
function M.apply_repeater(ts, now, today)
  local r = ts.repeater
  if not r or r.value == 0 then
    return ts
  end
  local nxt = next_repeat(ts, now or M.now(), today)
  if nxt.warning and nxt.warning.type == "--" then
    nxt = nxt:clone({ warning = vim.NIL })
  end
  return nxt
end

function next_repeat(ts, now, today)
  local r = ts.repeater
  local unit = r.unit
  local n = r.value
  -- day repeaters count from org-today (`extend_today_until`)
  today = today or M.from_days(math.floor((now:minutes() - extend_today_until() * 60) / 1440))
  if r.type == "+" then
    return ts:add_with_range(n, unit)
  elseif r.type == "++" then
    -- org-auto-repeat-maybe advances at least once and strictly past
    -- now. Count complete hours directly, even after years of missed runs.
    if unit == "h" and ts:has_time() then
      -- A skipped local time can shift the phase of a multi-hour
      -- repeater. Normalize each occurrence, including a second date.
      if n > 1 or ts.range_end then
        local nxt = ts:add_with_range(n, unit)
        while nxt:minutes() <= now:minutes() do
          nxt = nxt:add_with_range(n, unit)
        end
        return nxt
      end
      local count = math.max(1, floor((now:minutes() - ts:minutes()) / (60 * n)) + 1)
      return ts:add_with_range(count * n, unit)
    end
    local nxt = ts:add_with_range(n, unit)
    local guard = 0
    while guard < 100000 and nxt:days() <= today:days() do
      nxt = nxt:add_with_range(n, unit)
      guard = guard + 1
    end
    return nxt
  elseif r.type == ".+" then
    local base
    if unit == "h" then
      -- moved to now by minutes (org-timestamp-change ... 'minute): the
      -- end of an HH:MM-HH:MM range moves with the start
      base = ts:add(now:minutes() - ts:minutes(), "min")
    else
      base = ts:clone({ year = today.year, month = today.month, day = today.day })
    end
    local shifted = base:add(n, unit):normalize()
    if ts.range_end then
      local delta = ts.range_end:days() - ts:days()
      shifted.range_end = ts.range_end:add(shifted:days() + delta - ts.range_end:days(), "d")
    end
    return shifted
  end
  return ts
end

--- All occurrences of a (possibly repeating) timestamp between two day numbers.
--- Returns list of dates (clones), each representing an occurrence.
function M.occurrences(ts, from_days, to_days)
  local out = {}
  if not ts.repeater or ts.repeater.value == 0 then
    local d = ts:days()
    if d >= from_days and d <= to_days then
      out[1] = ts
    end
    return out
  end
  local r = ts.repeater
  local start = ts:days()
  if start > to_days then
    return out
  end
  -- jump to the last occurrence before `from_days`; occurrence k is always
  -- computed from the start (no drift at month ends, like org-closest-date)
  local k = 0
  if start < from_days then
    if r.unit == "d" or r.unit == "w" then
      k = floor((from_days - start) / (r.unit == "w" and r.value * 7 or r.value))
    elseif r.unit == "h" then
      k = floor((from_days * 1440 - ts:minutes()) / (r.value * 60))
    elseif r.unit == "m" or r.unit == "y" then
      local from = M.from_days(from_days)
      local months = (from.year - ts.year) * 12 + from.month - ts.month - 1
      k = floor(months / (r.unit == "y" and r.value * 12 or r.value))
    end
    k = math.max(k, 0)
  end
  local base = ts
  local cur = k > 0 and base:add(k * r.value, r.unit) or base
  local guard = 0
  while cur:days() <= to_days and guard < 5000 do
    if cur:days() >= from_days then
      out[#out + 1] = cur
    end
    k = k + 1
    cur = base:add(k * r.value, r.unit)
    guard = guard + 1
  end
  -- (true: stopped at the guard with occurrences left before `to_days`)
  return out, cur:days() <= to_days
end

--- Warning days for a deadline: explicit `-Nd` or config default.
function M.warning_days(ts, default)
  if ts.warning then
    local w = ts.warning
    -- org-get-wdays: a month is 30.4 days, a year 365.25
    local mult = { h = 1 / 24, d = 1, w = 7, m = 30.4, y = 365.25 }
    return floor(w.value * (mult[w.unit] or 1))
  end
  return default or 14
end

--- org-get-wdays for a deadline: a `deadline_warning_days` (`default`) of 0
--- or less is enforced as its absolute value, over any -Nd cookie; else the
--- cookie, else the option.
function M.deadline_warning_days(ts, default)
  default = default or 14
  if default <= 0 then
    return -default
  end
  return M.warning_days(ts, default)
end

---------------------------------------------------------------------------
-- org-read-date: parse free-form date input relative to a default date
---------------------------------------------------------------------------
-- A port of `org-read-date-analyze` and of the parts of Emacs
-- `parse-time-string` it relies on.

-- parse-time-weekdays (0 = Sunday) and parse-time-months
local WEEKDAYS = {
  sun = 0,
  mon = 1,
  tue = 2,
  wed = 3,
  thu = 4,
  fri = 5,
  sat = 6,
  sunday = 0,
  monday = 1,
  tuesday = 2,
  wednesday = 3,
  thursday = 4,
  friday = 5,
  saturday = 6,
}
local MONTHS = {
  jan = 1,
  feb = 2,
  mar = 3,
  apr = 4,
  may = 5,
  jun = 6,
  jul = 7,
  aug = 8,
  sep = 9,
  oct = 10,
  nov = 11,
  dec = 12,
  january = 1,
  february = 2,
  march = 3,
  april = 4,
  june = 6,
  july = 7,
  august = 8,
  september = 9,
  october = 10,
  november = 11,
  december = 12,
}
-- zone names parse-time-string swallows
local ZONES = { z = true, ut = true, gmt = true, pst = true, pdt = true, mst = true, mdt = true }
for _, z in ipairs({ "cst", "cdt", "est", "edt" }) do
  ZONES[z] = true
end

--- Two-digit years become one of the next 30 years or a past one
--- (org-small-year-to-year).
function M.small_year_to_year(year)
  if year >= 100 then
    return year
  end
  local current = tonumber(os.date("%Y"))
  local century = floor(current / 100)
  local offset = year - current % 100
  if offset > 30 then
    return (century - 1) * 100 + year
  elseif offset > -70 then
    return century * 100 + year
  end
  return (century + 1) * 100 + year
end

--- Emacs `parse-time-string` for the forms org-read-date-analyze needs.
--- Returns { sec, min, hour, day, month, year, wday } (nil when unknown).
local function parse_time_string(s)
  local t = {}
  for tok in s:gmatch("[a-z0-9+%-:]+") do
    local num = tok:match("^%d+$") and tonumber(tok) or nil
    local function free(slot)
      return t[slot] == nil
    end
    if free("wday") and WEEKDAYS[tok] then
      t.wday = WEEKDAYS[tok]
    elseif free("day") and num and num >= 1 and num <= 31 then
      t.day = num
    elseif free("month") and MONTHS[tok] then
      t.month = MONTHS[tok]
    elseif free("year") and num and num >= 100 then
      t.year = num
    elseif free("hour") and #tok == 8 and tok:match("^%d%d:%d%d:%d%d$") then
      t.hour, t.min, t.sec = tonumber(tok:sub(1, 2)), tonumber(tok:sub(4, 5)), tonumber(tok:sub(7, 8))
    elseif free("zone") and ZONES[tok] then
      t.zone = tok
    elseif free("zone") and #tok == 5 and tok:match("^[%+%-]%d%d%d%d$") then
      t.zone = tok
    elseif free("year") and #tok == 10 and tok:match("^%d%d%d%d%-%d%d%-%d%d$") then
      t.year, t.month, t.day = tonumber(tok:sub(1, 4)), tonumber(tok:sub(6, 7)), tonumber(tok:sub(9, 10))
    elseif free("hour") and #tok == 5 and tok:match("^%d%d:%d%d$") then
      t.hour, t.min, t.sec = tonumber(tok:sub(1, 2)), tonumber(tok:sub(4, 5)), 0
    elseif free("hour") and #tok == 4 and tok:match("^%d:%d%d$") then
      t.hour, t.min, t.sec = tonumber(tok:sub(1, 1)), tonumber(tok:sub(3, 4)), 0
    elseif free("hour") and #tok == 7 and tok:match("^%d:%d%d:%d%d$") then
      t.hour, t.min, t.sec = tonumber(tok:sub(1, 1)), tonumber(tok:sub(3, 4)), tonumber(tok:sub(6, 7))
    elseif free("year") and num and num >= 50 and num <= 110 then
      t.year = 1900 + num
    elseif free("year") and num and num <= 49 then
      t.year = 2000 + num
    end
  end
  return t
end

--- The relative part at the start of the answer (org-read-date-get-relative):
--- `+3d`, `-2w`, `++1m`, `+4`, `fri`, `+2fri`, `-mon`. Returns
--- n, unit, from_default and the rest of the input.
---@param s string
---@param today org.Date
---@param default org.Date
---@return integer? n
---@return string? unit
---@return boolean? rel
---@return string? rest
local function get_relative(s, today, default)
  local sign, num, what, rest = s:match("^[ \t]*([%+%-]?[%+%-]?)(%d*)(%a*)(.*)$")
  if not sign or not (rest == "" or rest:match("^[ \t]")) then
    return nil
  end
  local unit, wday1
  if what == "" then
    unit = "d"
  elseif what:match("^[hdwmy]$") then
    unit = what
  elseif WEEKDAYS[what] then
    wday1 = WEEKDAYS[what]
  else
    return nil
  end
  if sign == "" and not wday1 then
    return nil
  end
  local dir = sign ~= "" and sign:sub(-1) or "+"
  local rel = #sign == 2
  local n = num ~= "" and tonumber(num) or 1
  if wday1 then
    local base = rel and default or today
    local wday = base:weekday() % 7
    local delta = (7 + wday1 - wday) % 7
    if delta == 0 then
      delta = 7
    end
    if dir == "-" then
      delta = delta - 7
      if delta == 0 then
        delta = -7
      end
    end
    if n > 1 then
      delta = delta + (n - 1) * (dir == "-" and -7 or 7)
    end
    return delta, "d", rel, rest
  end
  return n * (dir == "-" and -1 or 1), unit, rel, rest
end

--- Convert am/pm times (twice, for an end time) when there is no plain
--- HH:MM time yet.
local function convert_ampm(ans)
  for _ = 1, 2 do
    local has_plain = ans:match("^[012]?%d:%d%d%f[%s%z]") or ans:match("[^+][012]?%d:%d%d%f[%s%z]")
    if has_plain then
      break
    end
    local s, e, h, m, ap = ans:find("([012]?%d):?(%d?%d?)([ap]m)%f[^%w]")
    if not s or (m ~= "" and #m ~= 2) then
      break
    end
    local hour, minute = tonumber(h), tonumber(m) or 0
    local pm = ap == "pm"
    if hour == 12 and not pm then
      hour = 0
    elseif pm and hour < 12 then
      hour = hour + 12
    end
    ans = ans:sub(1, s - 1) .. string.format("%02d:%02d", hour, minute) .. ans:sub(e + 1)
  end
  return ans
end

--- Convert HHhMM times (15h30, 9h, h30) like am/pm times.
local function convert_hhmm(ans)
  for _ = 1, 2 do
    local has_plain = ans:match("^[012]?%d:%d%d%f[%s%z]") or ans:match("[^+][012]?%d:%d%d%f[%s%z]")
    if has_plain then
      break
    end
    local s, e, h, m = ans:find("%f[%w]([012]?%d?)h([0-5]%d)")
    if not s then
      s, e, h, m = ans:find("%f[%w]([012]?%d)h([0-5]?%d?)%f[^%w]")
      if s and m ~= "" and #m ~= 2 then
        s = nil
      end
    end
    if not s or (h == "" and m == "") then
      break
    end
    ans = ans:sub(1, s - 1) .. string.format("%02d:%02d", tonumber(h) or 0, tonumber(m) or 0) .. ans:sub(e + 1)
  end
  return ans
end

--- Normalize (year, month, day, hour, min) like `encode-time`: days,
--- months and hours out of range roll over.
local function normalize(year, month, day, hour, min)
  local months = year * 12 + (month - 1)
  year, month = floor(months / 12), months % 12 + 1
  local total = (hour or 0) * 60 + (min or 0)
  local dshift = floor(total / 1440)
  total = total - dshift * 1440
  local days = M.days_from_civil(year, month, 1) + day - 1 + dshift
  local y, m, d = M.civil_from_days(days)
  return y, m, d, floor(total / 60), total % 60
end

--- Parse org-read-date style input, like Emacs `org-read-date-analyze`.
---
--- Examples (relative to `default`, usually now):
---   ""/"."           today / the default   "+3d" "-2w" "+1m" "+4" "+2h"   relative to now
---   "++3d" "--1w"    relative to the default date
---   "fri" "+2fri"    next Friday / Friday in 2 weeks (a weekday name is never today)
---   "2026-10-01" "26-10-01" "10-01" "10/1" "10/1/2026" "15.3." "15" "oct"
---   "sep 15" "15 sep 2027" "2027"                     month names, years
---   "w40" "2026-w40-3" "w40 fri"                      ISO weeks
---   "14:00" "2pm" "15h30" "10:00-11:30" "10:00+1:30" "10am-11am" "24:00"
---   "2026-10-01T10:00"  "2026-10-01 Thu +1w"          ISO times; extra words are ignored
---   "today" "tomorrow" "yesterday" "now"              (extensions)
--- Missing parts come from the default; with `read_date_prefer_future`, a
--- day or month without a year is taken in the future. Dates out of range
--- roll over (`feb 30` = `mar 2`). Returns a date with a time only when
--- one was typed (`end_hour`/`end_min` for a range), or nil when nothing
--- in the input could be read.
---@param input string
---@param default? org.Date default date (defaults to now)
---@return org.Date|nil
function M.read_date(input, default)
  return (M.read_date_analyze(input, default))
end

--- `read_date`, also returning whether the date was pushed into the future
--- by `read_date_prefer_future` (org-read-date-analyze-futurep, shown as
--- "(=>F)" by the live date prompt).
---@param input string
---@param default? org.Date
---@return org.Date|nil date, boolean? futurep
function M.read_date_analyze(input, default)
  local now = M.now()
  local prefer = require("org.config").opts.read_date_prefer_future
  if prefer == nil then
    prefer = true
  end
  local def
  if default then
    def = default:clone({ range_end = vim.NIL })
    def.hour, def.min = default.hour or 0, default.min or 0
  else
    def = now:clone()
    local ext = tonumber(require("org.config").opts.extend_today_until) or 0
    if now.hour < ext then
      def = now:add(-1, "d"):clone({ hour = 23, min = 59 })
    end
  end
  local ans = (input or ""):lower()
  if ans:match("^[ \t]*%.[ \t]*$") then
    ans = "+0"
  end
  local recognized = vim.trim(ans) == ""
  -- extensions: today / tomorrow / yesterday / now
  local ext_delta, ext_now
  ans = ans:gsub("%f[%a](%a+)%f[^%a]", function(w)
    if w == "today" then
      ext_delta = 0
    elseif w == "tomorrow" then
      ext_delta = 1
    elseif w == "yesterday" then
      ext_delta = -1
    elseif w == "now" then
      ext_delta, ext_now = 0, true
    else
      return nil
    end
    return ""
  end)
  ans = ans:gsub("(%d)t(%d%d?:%d%d)", "%1 %2")

  local deltan, deltaw, deltadef
  local n, w, rel, rest = get_relative(ans, now, def)
  if n and rest then
    deltan, deltaw, deltadef, ans = n, w, rel, rest
    recognized = true
  elseif ext_delta then
    deltan, deltaw, deltadef = ext_delta, "d", false
    recognized = true
  end

  -- ISO week: w40, 2026-w40-3, w40 fri
  local iso_year, iso_week, iso_weekday
  do
    local s, e, y, wk, wd = ans:find("%f[%w](%d*)%-?w(%d%d?)%-?([0-6]?)%f[%s%z]")
    if s and not (y ~= "" and ans:sub(s + #y, s + #y) ~= "-") and not (wd ~= "" and ans:sub(e - 1, e - 1) ~= "-") then
      iso_year = y ~= "" and M.small_year_to_year(tonumber(y)) or nil
      iso_week, iso_weekday = tonumber(wk), wd ~= "" and tonumber(wd) or nil
      ans = ans:sub(1, s - 1) .. ans:sub(e + 2)
      recognized = true
    end
  end

  local kill_year = false
  local cur_year = now.year
  -- ISO dates with single digits, 10-01 (year of today)
  do
    local lead, y, mo, d = ans:match("^( *)(%d+)%-([01]?%d)%-([0-3]?%d)")
    local len
    if lead then
      len = #lead + #y + 1 + #mo + 1 + #d
    else
      lead, mo, d = ans:match("^( *)([01]?%d)%-([0-3]?%d)")
      len = lead and (#lead + #mo + 1 + #d)
    end
    if lead and not ans:sub(len + 1, len + 1):match("[%-%d]") then
      local year
      if y then
        year = tonumber(y)
      else
        kill_year = true
        year = cur_year
      end
      year = M.small_year_to_year(year)
      ans = string.format("%04d-%02d-%02d", year, tonumber(mo), tonumber(d)) .. ans:sub(len + 1)
    end
  end
  -- dotted european dates: 15.3. / 15.3.2027
  do
    local lead, d, mo, rest2 = ans:match("^( *)(%d%d?)%. ?(%d%d?)%.(.*)$")
    local dn, mn = tonumber(d or ""), tonumber(mo or "")
    if lead and dn >= 1 and dn <= 31 and mn >= 1 and mn <= 12 then
      local y = rest2:match("^ ?([1-9]%d%d%d)")
      local year
      if y then
        year = tonumber(y)
        rest2 = rest2:gsub("^ ?[1-9]%d%d%d", "", 1)
      else
        kill_year = true
        year = cur_year
      end
      ans = string.format("%04d-%02d-%02d", year, mn, dn) .. rest2
    end
  end
  -- american dates: 5/30, 5/30/7
  do
    local lead, mo, d, rest2 = ans:match("^( *)(%d%d?)/(%d%d?)(.*)$")
    local mn, dn = tonumber(mo or ""), tonumber(d or "")
    if lead and mn >= 1 and mn <= 12 and dn >= 1 and dn <= 31 then
      local y, rest3 = rest2:match("^/(%d+)(.*)$")
      if y then
        rest2 = rest3
      end
      if rest2 == "" or not rest2:match("^[/%d]") then
        local year
        if y then
          year = tonumber(y)
        else
          kill_year = true
          year = cur_year
        end
        year = M.small_year_to_year(year)
        ans = string.format("%04d-%02d-%02d", year, mn, dn) .. rest2
      end
    end
  end
  ans = convert_ampm(ans)
  ans = convert_hhmm(ans)
  -- a time range given as a duration: 10:00+1:30
  do
    local s, e, h, m, dh, dm = ans:find("([012]?%d):([0-6]%d)%+([012]?%d):?([0-5]?%d?)")
    if s then
      local hour, minute = tonumber(h), tonumber(m)
      local h2, m2 = hour + tonumber(dh), minute + (tonumber(dm) or 0)
      if m2 >= 60 then
        h2, m2 = h2 + 1, m2 - 60
      end
      ans = ans:sub(1, s - 1) .. string.format("%02d:%02d-%02d:%02d", hour, minute, h2, m2) .. ans:sub(e + 1)
    end
  end
  -- a time range: keep the end time, analyze the start
  local end_hour, end_min
  do
    local s = 1
    while true do
      local ts, te, h, m = ans:find("([012]?%d):([0-5]%d)%f[^%w]", s)
      if not ts then
        break
      end
      if ts == 1 or not ans:sub(ts - 1, ts - 1):match("[%w]") then
        local rs, re, eh, em = ans:find("^%-%-?([012]?%d):([0-5]%d)%f[^%w]", te + 1)
        if rs then
          end_hour, end_min = tonumber(eh), tonumber(em)
          ans = ans:sub(1, te) .. ans:sub(re + 1)
        end
        break
      end
      s = te + 1
    end
  end

  local tl = parse_time_string(ans)
  if next(tl) ~= nil then
    recognized = true
  end
  if not recognized then
    return nil
  end
  local futurep = false
  local day = tl.day or def.day
  local month
  if tl.month then
    month = tl.month
  elseif not prefer then
    month = def.month
  elseif tl.day then
    futurep = true
    month = day < now.day and now.month + 1 or now.month
  else
    month = def.month
  end
  local year
  if not kill_year and tl.year then
    year = tl.year
  elseif not prefer then
    year = def.year
  elseif futurep then
    year = (month > now.month or day >= now.day) and now.year or now.year + 1
  elseif tl.month then
    futurep = true
    if month > now.month then
      year = now.year
    elseif month < now.month then
      year = now.year + 1
    elseif day < now.day then
      year = now.year + 1
    else
      year = now.year
    end
  else
    year = def.year
  end
  local hour = tl.hour or def.hour
  local minute = tl.min or def.min
  local wday = tl.wday
  local time_given = tl.hour ~= nil

  if
    prefer == "time"
    and not tl.day
    and not tl.month
    and not tl.year
    and day == now.day
    and month == now.month
    and year == now.year
    and tl.hour
    and (tl.hour < now.hour or (tl.hour == now.hour and tl.min and tl.min < now.min))
  then
    day = day + 1
    futurep = true
  end

  if iso_week then
    futurep = false
    year = iso_year or year
    local d = iso_weekday or wday or 1
    local jan4 = M.days_from_civil(year, 1, 4)
    local monday1 = jan4 - ((jan4 + 3) % 7)
    local abs = monday1 + (iso_week - 1) * 7 + (d == 0 and 6 or d - 1)
    year, month, day = M.civil_from_days(abs)
  elseif deltan then
    futurep = false
    if not deltadef then
      day, month, year = now.day, now.month, now.year
    end
    if deltaw == "h" then
      time_given = true
      hour = hour + deltan
    elseif deltaw == "d" then
      day = day + deltan
    elseif deltaw == "w" then
      day = day + 7 * deltan
    elseif deltaw == "m" then
      month = month + deltan
    elseif deltaw == "y" then
      year = year + deltan
    end
  elseif wday and not tl.day then
    -- a weekday without a day: that day of the week on or after the date
    local y2, m2, d2 = normalize(year, month, day, 0, 0)
    local wday1 = M.days_from_civil(y2, m2, d2)
    wday1 = (wday1 + 4) % 7
    day = day + (wday - wday1 + 7) % 7
  end
  if ext_now then
    hour, minute, time_given = now.hour, now.min, true
  end
  if year < 100 then
    year = year + 2000
  end
  local y, m, d, h, mi = normalize(year, month, day, hour, minute)
  local result = Date.new({ year = y, month = m, day = d, active = def.active })
  if time_given then
    result.hour, result.min = h, mi
    if end_hour then
      result.end_hour, result.end_min = end_hour, end_min
    end
  end
  return result, futurep
end

return M

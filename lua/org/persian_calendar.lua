---@mod org.persian_calendar The Persian (Jalali) calendar
---
--- Conversions between day numbers (days since 1970-01-01) and the
--- Persian (Jalali, Solar Hijri) calendar, the official calendar of Iran,
--- for `time_stamp_custom_calendar` and |api.format_date()|.
---
--- Kazimierz M. Borkowski's algorithm ("The Persian calendar for 3000
--- years", Earth, Moon and Planets 74, 1996): the 33-year leap cycles
--- between the "breaks" below follow the astronomical calendar (the new
--- year on the day of the March equinox before noon in Tehran) from 61 BH
--- to 3177 AP. Emacs's cal-persia.el (`diary-persian-date`, `gC` in the
--- agenda) uses the 2820-year arithmetic rule instead, which from 1900 to
--- 2100 is a day ahead through 1404, 1437 and 1470 (Nowruz 1404 on
--- 2025-03-20, not 21).

local M = {}

local date = require("org.date")

--- Month names, in the common Latin spelling.
M.MONTHS = {
  "Farvardin",
  "Ordibehesht",
  "Khordad",
  "Tir",
  "Mordad",
  "Shahrivar",
  "Mehr",
  "Aban",
  "Azar",
  "Dey",
  "Bahman",
  "Esfand",
}

-- Persian years where the 33-year cycle is restarted.
local BREAKS = { -61, 9, 38, 199, 426, 686, 756, 818, 1111, 1181, 1210, 1635, 2060, 2097, 2192, 2262, 2324, 2394 }
vim.list_extend(BREAKS, { 2456, 3178 })

--- Years the calendar covers (BREAKS[1] to the last break, excluded).
M.FIRST_YEAR, M.LAST_YEAR = 1, BREAKS[#BREAKS] - 1

-- Integer division and remainder truncated toward zero, as the algorithm
-- is stated.
local function div(a, b)
  local q = a / b
  return q >= 0 and math.floor(q) or math.ceil(q)
end
local function mod(a, b)
  return a - div(a, b) * b
end

--- The Persian year `jy`: years since its last leap year (0 for a leap
--- year), its Gregorian year (that of its Nowruz) and the March day of its
--- Nowruz.
---@param jy integer
---@return integer leap, integer gy, integer march
local function jal_cal(jy)
  local gy = jy + 621
  local leap_j, jp, jump = -14, BREAKS[1], 0
  for i = 2, #BREAKS do
    local jm = BREAKS[i]
    jump = jm - jp
    if jy < jm then
      break
    end
    leap_j = leap_j + div(jump, 33) * 8 + div(mod(jump, 33), 4)
    jp = jm
  end
  local n = jy - jp
  leap_j = leap_j + div(n, 33) * 8 + div(mod(n, 33) + 3, 4)
  if mod(jump, 33) == 4 and jump - n == 4 then
    leap_j = leap_j + 1
  end
  local leap_g = div(gy, 4) - div((div(gy, 100) + 1) * 3, 4) - 150
  local march = 20 + leap_j - leap_g
  if jump - n < 6 then
    n = n - jump + div(jump + 4, 33) * 33
  end
  local leap = mod(mod(n + 1, 33) - 1, 4)
  if leap == -1 then
    leap = 4
  end
  return leap, gy, march
end

--- Is Persian year `jy` a leap year (Esfand has 30 days)?
---@param jy integer
---@return boolean
function M.is_leap(jy)
  return (jal_cal(jy)) == 0
end

--- Day number of Persian date `jy`-`jm`-`jd`.
---@param jy integer
---@param jm integer
---@param jd integer
---@return integer
function M.to_days(jy, jm, jd)
  local _, gy, march = jal_cal(jy)
  return date.days_from_civil(gy, 3, march) + (jm - 1) * 31 - div(jm, 7) * (jm - 7) + jd - 1
end

--- The Persian year, month and day of day number `days`; nil outside the
--- years the calendar covers.
---@param days integer
---@return integer|nil year, integer month, integer day
function M.from_days(days)
  local gy = date.civil_from_days(days)
  local jy = gy - 621
  if jy < M.FIRST_YEAR or jy > M.LAST_YEAR then
    return nil, 0, 0
  end
  local leap, _, march = jal_cal(jy)
  local k = days - date.days_from_civil(gy, 3, march)
  if k >= 0 then
    if k <= 185 then
      return jy, 1 + div(k, 31), mod(k, 31) + 1
    end
    k = k - 186
  else
    jy = jy - 1
    if jy < M.FIRST_YEAR then
      return nil, 0, 0
    end
    k = k + 179
    if leap == 1 then
      k = k + 1
    end
  end
  return jy, 7 + div(k, 30), mod(k, 30) + 1
end

return M

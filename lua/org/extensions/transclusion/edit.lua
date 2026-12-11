---@mod org.extensions.transclusion.edit Editing a transclusion's source
---
--- The source lines of a transclusion open in a float (or a split) whose
--- `:write` puts them back into the source: its buffer when it is loaded
--- (written too when it had no other unsaved changes), else the file on
--- disk. Every transclusion of that source is then shown again. With
--- `live`, the text goes into the source buffer as you type (loaded for
--- the purpose when it isn't), like org-transclusion-live-sync.
---
--- With `window = "inline"` the float lies where the virtual lines of the
--- keyword are drawn: they make way for it, leaving their indentation and
--- border beside it, for as many screen lines as its text takes.

local source = require("org.extensions.transclusion.source")
local utils = require("org.utils")

local api = vim.api

local M = {}

--- edit buffer -> { path, bufnr, first, last, orig, spec, ctx, live, o, title, inline }
M.edits = {}

--- Marks of the keywords edited inline: the room made for the float.
M.ns = api.nvim_create_namespace("org_transclusion_edit")

--- Called with the source path after a write (set by init.lua).
---@type fun(path: string|nil, bufnr: integer|nil)
M.on_written = function() end

--- Called with a buffer whose transclusions are to be drawn again (set by
--- init.lua).
---@type fun(buf: integer)
M.redraw = function() end

--- Debounced call (set by init.lua): later(key, fn).
---@type fun(key: string, fn: function)
M.later = function(_, fn)
  vim.schedule(fn)
end

local counter = 0

local function float_config(o, lines, title)
  local cols, rows = vim.o.columns, vim.o.lines - vim.o.cmdheight
  local w = o.width or 0.8
  if w <= 1 then
    w = math.floor(cols * w)
  end
  w = math.max(20, math.min(cols - 4, w))
  local maxh = o.height or 0.7
  if maxh <= 1 then
    maxh = math.floor(rows * maxh)
  end
  local h = math.max(3, math.min(maxh, #lines + 1, rows - 4))
  return {
    relative = "editor",
    hide = false,
    row = math.floor((rows - h) / 2) - 1,
    col = math.floor((cols - w) / 2),
    width = w,
    height = h,
    style = "minimal",
    border = o.border or "rounded",
    title = title,
    title_pos = "center",
    zindex = 45,
  }
end

---------------------------------------------------------------------------
-- Inline editing
---------------------------------------------------------------------------

---@class org.transclusion.Anchor
---@field win integer window showing the keyword
---@field buf integer buffer of the keyword
---@field row integer 1-based row of the keyword
---@field prefix table[] virtual text chunks left of the transcluded text (indentation and border)
---@field width integer width of `prefix` in cells

---@class org.transclusion.Inline: org.transclusion.Anchor
---@field mark integer extmark (in `M.ns`) on the keyword holding the room for the float
---@field hint table[] virtual text at the end of the keyword line
---@field float? integer the edit window
---@field augroup? integer autocommands keeping the float in place

-- Narrowest inline float; a narrower text area gets the centered float.
local MIN_WIDTH = 20

--- Whether the transclusion on 1-based `row` of `buf` is edited inline:
--- its virtual lines are then not drawn.
---@param buf integer
---@param row integer
---@return boolean
function M.editing(buf, row)
  -- a mark whose keyword line was deleted sits on the next line: invalid
  for _, m in ipairs(api.nvim_buf_get_extmarks(buf, M.ns, { row - 1, 0 }, { row - 1, -1 }, { details = true })) do
    if not m[4].invalid then
      return true
    end
  end
  return false
end

-- 1-based row of the keyword of `il`, or nil when its line was deleted
local function inline_row(il)
  if not api.nvim_buf_is_valid(il.buf) then
    return nil
  end
  local pos = api.nvim_buf_get_extmark_by_id(il.buf, M.ns, il.mark, { details = true })
  if pos[1] and not pos[3].invalid then
    return pos[1] + 1
  end
end

-- Make room for `n` screen lines under the keyword: blank virtual lines
-- keeping the indentation and border of the virtual lines they stand for.
local function reserve(il, row, n)
  local virt = {}
  for i = 1, n do
    virt[i] = il.prefix
  end
  il.mark = api.nvim_buf_set_extmark(il.buf, M.ns, row - 1, 0, {
    id = il.mark,
    virt_lines = virt,
    virt_text = il.hint,
    virt_text_pos = "eol",
    hl_mode = "combine",
    invalidate = true,
  })
end

-- Where the float of `il` goes, with the screen lines below the keyword
-- in its window (0 when the keyword is out of view or folded); nil when
-- the keyword is gone or its window can't hold the float.
local function inline_config(il)
  local row = inline_row(il)
  if not row or not api.nvim_win_is_valid(il.win) or api.nvim_win_get_buf(il.win) ~= il.buf then
    return nil
  end
  local info = vim.fn.getwininfo(il.win)[1]
  local width = info.width - info.textoff - il.width
  if width < MIN_WIDTH then
    return nil
  end
  -- screen lines of the keyword itself (it may wrap): start_vcol leaves
  -- out the virtual lines above it (another transclusion's), and its own
  -- below it are not counted
  local kw = api.nvim_win_text_height(il.win, { start_row = row - 1, start_vcol = 0, end_row = row - 1 }).all
  local folded = api.nvim_win_call(il.win, function()
    return vim.fn.foldclosed(row) ~= -1
  end)
  local top = vim.fn.screenpos(il.win, row, 1).row
  local below = 0
  if top > 0 and not folded then
    below = info.winrow + info.height - top - kw
  end
  return {
    relative = "win",
    win = il.win,
    bufpos = { row - 1, 0 },
    row = kw,
    col = il.width,
    width = width,
  },
    row,
    math.max(below, 0)
end

local to_center

-- Fit the float of edit buffer `b` to its text and its keyword's place:
-- as tall as its text on screen (at most the room left in the window),
-- with that many lines reserved under the keyword.
local function update(b)
  local e = M.edits[b]
  local il = e and e.inline
  if not il or not il.float or not api.nvim_win_is_valid(il.float) then
    return
  end
  local cfg, row, below = inline_config(il)
  if not cfg then
    to_center(b)
    return
  end
  -- the width first: it decides how many screen lines the text takes
  api.nvim_win_set_config(il.float, cfg)
  local rows = math.max(1, api.nvim_win_text_height(il.float, {}).all)
  reserve(il, row, rows)
  cfg.height = math.max(1, math.min(rows, below))
  cfg.hide = below < 1
  api.nvim_win_set_config(il.float, cfg)
  if cfg.height >= rows then
    -- all of it fits: none of it scrolled out at the top
    api.nvim_win_call(il.float, function()
      vim.fn.winrestview({ topline = 1 })
    end)
  end
end

-- Give the keyword of `il` back its virtual lines.
local function release(il)
  if il.augroup then
    api.nvim_del_augroup_by_id(il.augroup)
    il.augroup = nil
  end
  if api.nvim_buf_is_valid(il.buf) then
    api.nvim_buf_del_extmark(il.buf, M.ns, il.mark)
    M.redraw(il.buf)
  end
end

-- Move the inline float of edit buffer `b` to the center of the editor:
-- its keyword's window closed or shows another buffer, or the keyword is
-- gone.
to_center = function(b)
  local e = M.edits[b]
  local il = e and e.inline
  if not il then
    return
  end
  e.inline = nil
  release(il)
  if il.float and api.nvim_win_is_valid(il.float) then
    api.nvim_win_set_config(il.float, float_config(e.o, api.nvim_buf_get_lines(b, 0, -1, false), e.title))
    vim.wo[il.float].winhighlight = ""
    vim.wo[il.float].number = true
  end
end

-- Open edit buffer `b` (holding `lines`) inline at `at`; nil when the
-- keyword can't hold it there.
---@param b integer
---@param at org.transclusion.Anchor
---@param lines string[]
---@param hint string
---@return integer|nil win, org.transclusion.Inline|nil
local function inline_open(b, at, lines, hint)
  ---@type org.transclusion.Inline
  local il = vim.tbl_extend("force", at, { hint = { { "  ✎ " .. hint, "OrgTransclusionSource" } } })
  il.mark = api.nvim_buf_set_extmark(at.buf, M.ns, at.row - 1, 0, { invalidate = true })
  local cfg, row, below = inline_config(il)
  if cfg and below < #lines then
    -- the keyword goes to the top of its window to make room for the text
    api.nvim_win_call(at.win, function()
      vim.fn.winrestview({ topline = at.row })
    end)
    cfg, row, below = inline_config(il)
  end
  if not cfg or below < 1 then
    api.nvim_buf_del_extmark(at.buf, M.ns, il.mark)
    return nil
  end
  reserve(il, row, #lines)
  cfg.height = math.max(1, math.min(#lines, below))
  cfg.style = "minimal"
  cfg.border = "none"
  cfg.zindex = 45
  il.float = api.nvim_open_win(b, true, cfg)
  M.redraw(at.buf)
  return il.float, il
end

-- Gutter options a filetype plugin may set on the float; each would move
-- its text off the column of the virtual lines.
local GUTTER = { number = false, relativenumber = false, signcolumn = "no", foldcolumn = "0", statuscolumn = "" }

-- Window options and the autocommands keeping the inline float of `b`
-- in place.
local function inline_attach(b, il)
  for k, v in pairs(GUTTER) do
    vim.wo[il.float][k] = v
  end
  vim.wo[il.float].wrap = true
  vim.wo[il.float].cursorline = true
  vim.wo[il.float].winhighlight = "NormalFloat:Normal"
  il.augroup = api.nvim_create_augroup("org_transclusion_edit_" .. b, { clear = true })
  local function fit()
    update(b)
  end
  -- The keyword can move or disappear without scrolling its window.
  for _, buf in ipairs({ b, il.buf }) do
    api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, { group = il.augroup, buffer = buf, callback = fit })
  end
  api.nvim_create_autocmd(
    { "WinScrolled", "WinResized", "VimResized", "BufWinEnter" },
    { group = il.augroup, callback = fit }
  )
  api.nvim_create_autocmd("WinClosed", {
    group = il.augroup,
    pattern = tostring(il.win),
    callback = function()
      to_center(b)
    end,
  })
  update(b)
end

---------------------------------------------------------------------------
-- Opening, closing and writing
---------------------------------------------------------------------------

--- Open the source of `res` for editing. With `o.window = "inline"` and
--- `at` (the transclusion's virtual lines), the float goes over them;
--- otherwise, and when they have no room for it, it is centered.
---@param res org.transclusion.Result
---@param spec org.transclusion.Spec
---@param ctx org.transclusion.Context
---@param o table the extension's `edit` options
---@param at? org.transclusion.Anchor
---@return integer buf, integer win
function M.open(res, spec, ctx, o, at)
  o = o or {}
  counter = counter + 1
  local b = vim.api.nvim_create_buf(false, true)
  local where = res.path and vim.fn.fnamemodify(res.path, ":~:.") or "buffer"
  vim.api.nvim_buf_set_name(b, string.format("org-transclusion://%s:%d-%d#%d", where, res.first, res.last, counter))
  vim.api.nvim_buf_set_lines(b, 0, -1, false, res.raw)
  vim.bo[b].buftype = "acwrite"
  vim.bo[b].bufhidden = "wipe"
  vim.bo[b].swapfile = false
  if res.path then
    vim.b[b].org_base_dir = vim.fn.fnamemodify(res.path, ":h")
  end
  M.edits[b] = {
    path = res.path,
    bufnr = not res.path and res.bufnr or nil,
    first = res.first,
    last = res.last,
    orig = vim.deepcopy(res.raw),
    tail = res.tail,
    spec = spec,
    ctx = ctx,
    live = o.live and true or false,
  }
  local ft = "org"
  if res.kind ~= "org" then
    ft = res.lang and (vim.filetype.match({ filename = "x." .. res.lang }) or res.lang) or ""
  end
  local hint = string.format("%s  ·  :w writes the source  ·  <Esc> closes", res.label)
  local title = " " .. hint .. " "
  M.edits[b].o, M.edits[b].title = o, title
  local window = o.window or "float"
  local win, il
  if window == "inline" and at then
    win, il = inline_open(b, at, res.raw, hint)
  end
  if win then
    M.edits[b].inline = il
  elseif window == "float" or window == "inline" then
    win = vim.api.nvim_open_win(b, true, float_config(o, res.raw, title))
    vim.wo[win].number = true
    vim.wo[win].cursorline = true
  else
    vim.cmd(o.window)
    win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(win, b)
  end
  vim.bo[b].filetype = ft
  if il then
    inline_attach(b, il)
  end
  vim.bo[b].modified = false
  vim.api.nvim_create_autocmd("BufWriteCmd", {
    buffer = b,
    callback = function()
      M.write(b)
    end,
  })
  vim.api.nvim_create_autocmd("BufWipeout", {
    buffer = b,
    callback = function()
      local e = M.edits[b]
      M.edits[b] = nil
      if e and e.inline then
        release(e.inline)
      end
    end,
  })
  if M.edits[b].live then
    vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
      buffer = b,
      callback = function()
        M.later("edit:" .. b, function()
          if M.edits[b] and vim.api.nvim_buf_is_valid(b) then
            M.write(b, true)
          end
        end)
      end,
    })
  end
  -- <Esc> closes (in Normal mode; Insert mode keeps its <Esc>), never
  -- dropping unwritten text
  vim.keymap.set("n", "<Esc>", function()
    if vim.bo[b].modified then
      utils.warn("Unsaved changes: :w writes them to the source, :q! drops them")
      return
    end
    M.close(b)
  end, { buffer = b, nowait = true, desc = "org: close the transclusion source" })
  return b, win
end

function M.close(b)
  for _, w in ipairs(vim.fn.win_findbuf(b)) do
    if #vim.api.nvim_list_wins() > 1 then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  if vim.api.nvim_buf_is_valid(b) then
    pcall(vim.api.nvim_buf_delete, b, { force = true })
  end
end

--- Close the edit windows without unwritten changes (the extension is
--- turned off); the others stay, and `:w` still works in them.
function M.close_all()
  for b in pairs(M.edits) do
    if vim.api.nvim_buf_is_valid(b) and not vim.bo[b].modified then
      M.close(b)
    end
  end
end

-- Write `lines` over the file at `path`, keeping its line endings, byte
-- order mark and final newline (or its lack).
local function write_file(path, lines)
  local fd = io.open(path, "rb")
  local old = fd and fd:read("*a") or ""
  if fd then
    fd:close()
  end
  local eol = old:find("\r\n", 1, true) and "\r\n" or "\n"
  local final = old == "" or old:sub(-1) == "\n"
  local bom = old:sub(1, 3) == "\239\187\191" and lines[1] and lines[1]:sub(1, 3) ~= "\239\187\191"
  local out, err = io.open(path, "wb")
  if not out then
    error("cannot write " .. path .. ": " .. tostring(err), 0)
  end
  if bom then
    out:write("\239\187\191")
  end
  out:write(table.concat(lines, eol))
  if #lines > 0 and final then
    out:write(eol)
  end
  out:close()
end

-- Replace lines `old` of `buf` from 0-based row `row` by `new`, changing
-- only the lines that differ: marks on the others (a keyword's) stay.
local function replace_lines(buf, row, old, new)
  -- vim.text.diff is Neovim 0.12+; 0.11, still supported, has only vim.diff
  ---@diagnostic disable-next-line: deprecated
  local diff = (vim.text and vim.text.diff) or vim.diff
  local ok, hunks = pcall(diff, table.concat(old, "\n") .. "\n", table.concat(new, "\n") .. "\n", {
    result_type = "indices",
  })
  if not ok or type(hunks) ~= "table" then
    hunks = { { 1, #old, 1, #new } }
  end
  for i = #hunks, 1, -1 do
    local h = hunks[i]
    local start = h[2] == 0 and h[1] or h[1] - 1
    vim.api.nvim_buf_set_lines(buf, row + start, row + start + h[2], false, vim.list_slice(new, h[3], h[3] + h[4] - 1))
  end
end

-- `lines` with `tail` (the source text after a thing at point) put back
-- at the end of the last line
local function with_tail(lines, tail)
  if not tail or tail == "" then
    return lines
  end
  local out = vim.deepcopy(lines)
  if #out == 0 then
    out[1] = tail
  else
    out[#out] = out[#out] .. tail
  end
  return out
end

--- Write the edit buffer `b` back into its source. With `sync` (live
--- editing), the text only goes into the source buffer, loaded when it
--- isn't; nothing is written to disk.
---@param b integer
---@param sync? boolean
---@return boolean ok
function M.write(b, sync)
  local e = M.edits[b]
  if not e then
    return false
  end
  -- an Org source's own keywords show their text in the edit buffer too:
  -- that text is not the source's
  local edited = utils.file_lines(b)
  if sync and vim.deep_equal(edited, e.orig) then
    return true
  end
  local new = with_tail(edited, e.tail)
  local lines, sb = source.read(e.path, e.bufnr)
  if sync and not sb and e.path and lines then
    local nb = vim.fn.bufadd(e.path)
    vim.fn.bufload(nb)
    lines, sb = source.read(e.path, e.bufnr)
  end
  if not lines then
    utils.error("transclusion: cannot read the source")
    return false
  end
  local first, last = e.first, e.last
  if not vim.deep_equal(vim.list_slice(lines, first, last), with_tail(e.orig, e.tail)) then
    -- the source moved: find the same text again
    local r = source.resolve(e.spec, e.ctx)
    if r and vim.deep_equal(r.raw, e.orig) and r.tail == e.tail then
      first, last = r.first, r.last
    else
      if not sync or not e.warned then
        utils.error("transclusion: the source changed since it was opened; reopen it to edit")
      end
      e.warned = true
      return false
    end
  end
  if sb then
    if e.src_modified == nil then
      -- whether the source had changes of its own before this edit
      e.src_modified = vim.bo[sb].modified
    end
    -- The source's own inserted transclusions are taken out meanwhile:
    -- its lines are then the ones `first` and `last` count.
    local t = package.loaded["org.extensions.transclusion"]
    local without = t and t.without_inserted or function(_, fn)
      return fn()
    end
    local wrote = false
    local ok, err = pcall(without, sb, function()
      replace_lines(sb, first - 1, vim.list_slice(lines, first, last), new)
    end)
    if ok and not sync and not e.src_modified and vim.api.nvim_buf_get_name(sb) ~= "" then
      -- This runs in BufWriteCmd, where autocommands don't nest: the
      -- write hooks (inserted text left out, crypt) run through
      -- save_buffer.
      local saved, save_err = require("org.api").save_buffer(sb, { interactive = true })
      ok, err = saved == true, save_err
      wrote = ok
    end
    if not ok then
      utils.error("transclusion: cannot write the source: " .. tostring(err))
      return false
    end
    if wrote then
      e.src_modified = nil
    elseif not sync then
      utils.notify("transclusion: source buffer updated (it had unsaved changes, so it was not written)")
    end
  else
    local out = vim.list_slice(lines, 1, first - 1)
    vim.list_extend(out, new)
    vim.list_extend(out, vim.list_slice(lines, last + 1, #lines))
    local ok, err = pcall(write_file, e.path, out)
    if not ok then
      utils.error("transclusion: " .. tostring(err))
      return false
    end
    source.clear_cache(e.path)
    require("org.files").invalidate(e.path)
  end
  e.first, e.last = first, first + #new - 1
  e.orig = edited
  e.warned = nil
  if not sync then
    vim.bo[b].modified = false
  end
  M.on_written(e.path, sb)
  return true
end

return M

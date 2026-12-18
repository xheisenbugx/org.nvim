---@mod org.archive Archiving
---
--- `archive_subtree` moves a subtree to the archive location, which is
--- taken from (in order) the inherited `ARCHIVE` property, `#+ARCHIVE:` and
--- `archive_location`. The location format is `file::heading`:
---   "%s_archive::"            -> <file>.org_archive, top level
---   "::* Archived Tasks"      -> same file, under that heading
---   "~/org/archive.org::* %s" -> other file (%s = source file name)
---   "archive.org::datetree/"  -> other file, in a date tree (CLOSED date)
--- `archive_to_sibling` moves the subtree under an "Archive" sibling
--- (org-archive-to-archive-sibling), `archive_all_done` / `archive_all_old`
--- offer to archive every child without open TODOs / with old time stamps
--- (C-u / C-u C-u C-c C-x C-s) and `toggle_archive_tag` toggles the
--- ARCHIVE tag instead.
---
--- User autocmds: `OrgArchive` (org-archive-hook) in the source buffer
--- before the subtree is removed and `OrgArchiveFinalize`
--- (org-archive-finalize-hook) in the archive buffer, both with
--- `data = { bufnr, lnum, title, archive_file }`.

local config = require("org.config")
local date = require("org.date")
local edit = require("org.edit")
local files = require("org.files")
local marks = require("org.marks")
local utils = require("org.utils")

local M = {}

--- The raw archive location for a headline.
function M.location_for(hl)
  local h = hl
  while h do
    if h.properties.ARCHIVE and h.properties.ARCHIVE ~= "" then
      return h.properties.ARCHIVE
    end
    h = h.parent
  end
  if hl.file.settings.archive and hl.file.settings.archive ~= "" then
    return hl.file.settings.archive
  end
  return config.opts.archive_location or "%s_archive::"
end

--- Resolve a location string into { filename, heading, level, datetree,
--- stars } for a source file. `stars` is the heading with its stars (the
--- line searched for); a date tree location has 3 levels of its own.
---@param location string
---@param source_file string|nil absolute path of the source file
function M.parse_location(location, source_file)
  local file_part, heading = location:match("^(.-)::(.*)$")
  if not file_part then
    file_part, heading = location, ""
  end
  local filename
  -- %s is the source file's name without its directory, in both parts
  -- (org-archive--compute-location)
  local base = vim.fn.fnamemodify(source_file or "", ":t")
  local function subst()
    return base
  end
  if file_part == "" then
    filename = source_file
  else
    local src = source_file or ""
    file_part = file_part:gsub("%%s", subst)
    -- relative to the source file's directory (expand-file-name). Never
    -- vim.fn.expand(): the location comes from document text, and Vim
    -- expansion runs `backticks` and globs.
    filename = utils.expand(file_part, src ~= "" and vim.fn.fnamemodify(src, ":h") or vim.fn.getcwd())
  end
  heading = vim.trim(heading or ""):gsub("%%s", subst)
  local datetree = false
  local dt_rest = heading:match("^datetree/(.*)$")
  if dt_rest then
    datetree = true
    heading = vim.trim(dt_rest)
  end
  local level, title = 0, nil
  if heading ~= "" then
    local stars, rest = heading:match("^(%*+)%s+(.*)$")
    if stars then
      level, title = #stars, vim.trim(rest)
    else
      level, title = 1, heading
    end
  end
  if datetree and title then
    -- "datetree/* Sub": the heading goes under the day (level 4)
    level = level + 3
  end
  return {
    filename = filename,
    heading = title,
    level = level,
    datetree = datetree,
    stars = title and (string.rep("*", level) .. " " .. title) or nil,
  }
end

--- ARCHIVE_TIME style timestamp (no brackets, like Emacs).
local function archive_time()
  local s = date.now():clone({ active = false }):to_string()
  return (s:gsub("^%[", ""):gsub("%]$", ""))
end

local function context_properties(hl)
  local info = config.opts.archive_save_context_info or { "time", "file", "olpath", "category", "todo", "itags" }
  local props = {}
  for _, k in ipairs(info) do
    local name, value = "ARCHIVE_" .. k:upper(), nil
    if k == "time" then
      value = archive_time()
    elseif k == "file" then
      value = hl.file.filename and utils.abbreviate(hl.file.filename)
    elseif k == "olpath" then
      value = table.concat(hl:outline_path(), "/")
    elseif k == "olid" then
      value = hl.parent and hl.parent:id()
    elseif k == "category" then
      value = hl:get_category()
    elseif k == "todo" then
      value = hl.todo
    elseif k == "itags" then
      value = table.concat(hl:get_inherited_tags(), " ")
    elseif k == "ltags" then
      value = table.concat(hl.tags, " ")
    end
    if value and value ~= "" then
      props[#props + 1] = { name, value }
    end
  end
  return props
end

local function fire(pattern, data)
  utils.user_event(pattern, data)
end

local function get_line(bufnr, lnum)
  return vim.api.nvim_buf_get_lines(bufnr, lnum - 1, lnum, false)[1]
end

--- A missing line (past the end of the buffer) is not blank here.
local function is_blank(l)
  return l ~= nil and utils.is_blank(l)
end

local function line_count(bufnr)
  local n = vim.api.nvim_buf_line_count(bufnr)
  if n == 1 and get_line(bufnr, 1) == "" then
    return 0
  end
  return n
end

--- Insert lines after line `at`; an empty buffer is replaced.
local function put(bufnr, at, lines)
  if line_count(bufnr) == 0 then
    vim.api.nvim_buf_set_lines(bufnr, 0, 1, false, lines)
    return 0
  end
  vim.api.nvim_buf_set_lines(bufnr, at, at, false, lines)
  return at
end

--- Text lines of `s` (which is inserted at a line start). Returns the
--- lines and whether the text ended in the middle of a line.
local function text_lines(s)
  local lines = vim.split(s, "\n", { plain = true })
  if lines[#lines] == "" then
    table.remove(lines)
    return lines, false
  end
  return lines, true
end

--- Replace the blank lines after line `last` (up to `limit`) by `n` blank
--- lines (Emacs replaces the whitespace after the subtree by "\n\n").
local function normalize_blanks_after(bufnr, last, limit, n)
  local e = last
  while e < limit and is_blank(get_line(bufnr, e + 1)) do
    e = e + 1
  end
  local blanks = {}
  for _ = 1, n do
    blanks[#blanks + 1] = ""
  end
  vim.api.nvim_buf_set_lines(bufnr, last, e, false, blanks)
  return last + n
end

--- Where the archived subtree goes in `abuf`: returns the insertion point
--- (insert after that line) and the level. Creates the heading (and the
--- date tree) of the location when needed.
local function archive_point(abuf, loc, d, open_line)
  local reversed = config.opts.archive_reversed_order
  local s, e = 1, line_count(abuf)
  if loc.datetree then
    local day = require("org.capture").ensure_datetree(abuf, nil, d, "day")
    local hl = assert(files.get_buffer(abuf):headline_at(day))
    s, e = hl.line, hl.end_line
    if not loc.stars then
      return reversed and hl.body_end or e, hl.level + 1
    end
  end
  if loc.stars then
    local hline
    local pat = "^" .. vim.pesc(loc.stars) .. "%s*$"
    local pat_tags = "^" .. vim.pesc(loc.stars) .. "%s+:[%w_@#%%:\128-\255]+:%s*$"
    for i = s, e do
      local l = get_line(abuf, i)
      if l and (l:match(pat) or l:match(pat_tags)) then
        hline = i
        break
      end
    end
    if not hline then
      local new = loc.datetree and { loc.stars } or { "", loc.stars }
      local at = put(abuf, e, new)
      hline = at + #new
      e = e + #new
    end
    local file = files.get_buffer(abuf)
    local hl = assert(file:headline_at(hline))
    local limit = loc.datetree and e or line_count(abuf)
    local n = loc.datetree and 0 or 1
    local last
    if reversed then
      last = hl.body_end
    else
      last = hl.end_line
    end
    -- back over the whitespace before the insertion point
    while last > hl.line and is_blank(get_line(abuf, last)) do
      last = last - 1
    end
    return normalize_blanks_after(abuf, last, limit, n), loc.level + 1
  end
  if reversed then
    local file = files.get_buffer(abuf)
    return file.headlines[1] and file.preamble_end or line_count(abuf), 1
  end
  -- point-max, then a newline: a blank line unless the file didn't end in
  -- a newline (that one ends its last line)
  return line_count(abuf), 1, not open_line and vim.bo[abuf].eol
end

--- Mark the archived entry done (org-archive-mark-done), without logging.
local function mark_done(abuf, lnum, todo_cfg)
  local want = config.opts.archive_mark_done
  if not want then
    return
  end
  local line = get_line(abuf, lnum)
  local p = require("org.parser").parse_headline_line(line, todo_cfg)
  if not p or (p.todo and todo_cfg:is_done(p.todo)) then
    return
  end
  local done = todo_cfg:done_names()
  local kw = type(want) == "string" and vim.tbl_contains(done, want) and want or done[1] or "DONE"
  p.todo = kw
  vim.api.nvim_buf_set_lines(abuf, lnum - 1, lnum, false, { edit.build_headline(p) })
end

--- With `attach.archive_delete` (org-attach-archive-delete), delete the
--- attachments of an archived entry.
local function delete_attachments(bufnr, lnum)
  local mode = (config.opts.attach or {}).archive_delete
  if not mode then
    return
  end
  local ok, attach = pcall(require, "org.attach")
  if not ok then
    return
  end
  attach.delete_all({ bufnr = bufnr, lnum = lnum }, mode == true)
end

--- In Visual mode with `loop_over_headlines_in_active_region`, run
--- `fn(target)` on the headlines of the selection (like Emacs's
--- org-map-entries over the region) and return true; nil otherwise.
--- `whole_subtree` leaves out headlines inside an earlier one's subtree
--- (it moves with it); `skip_archived` leaves out archived subtrees.
local function loop_region(fn, whole_subtree, skip_archived)
  local stop = 0
  local targets = edit.region_headlines(function(hl)
    if hl.line <= stop then
      return true
    end
    if skip_archived and hl:is_archived() then
      stop = hl.end_line
      return true
    end
    if whole_subtree then
      stop = hl.end_line
    end
    return false
  end)
  if not targets then
    return nil
  end
  for _, t in ipairs(targets) do
    local l = t.lnum()
    if l then
      fn({ bufnr = t.bufnr, lnum = l })
    end
  end
  return true
end

--- Archive the subtree at target. A count works like Emacs's prefix
--- argument: 4 (C-u) runs `archive_all_done`, 16 (C-u C-u)
--- `archive_all_old`.
---@param target? org.Target
---@param opts? { from_agenda?: boolean }
function M.archive_subtree(target, opts)
  opts = opts or {}
  if target == nil then
    if loop_region(M.archive_subtree, true) then
      return
    end
    if vim.v.count == 4 then
      return M.archive_all_done()
    elseif vim.v.count == 16 then
      return M.archive_all_old()
    end
  end
  local bufnr, file, hl = edit.resolve_headline(target)
  if not (bufnr and file and hl) then
    return
  end
  local loc = M.parse_location(M.location_for(hl), file.filename)
  if not loc.filename then
    utils.warn("No file associated to buffer")
    return
  end
  local s, e = hl.line, hl.end_line
  local lines = utils.file_lines(bufnr, s, e)
  local same = file.filename and vim.fs.normalize(loc.filename) == file.filename
  local title = hl:plain_title()
  local closed = hl.planning.closed
  local props = context_properties(hl)
  local all_tags = hl:get_tags()
  local itags = hl:get_inherited_tags()

  local abuf, open_line
  -- the subtree moves when text is added above it (same-file archives)
  local source = assert(marks.range(bufnr, s, e))
  if same then
    abuf = bufnr
  else
    local new_file = not utils.exists(loc.filename)
    abuf = utils.load_buffer(loc.filename)
    if new_file and line_count(abuf) == 0 then
      local header = {}
      if not loc.filename:match("%.org$") then
        -- Emacs puts Org mode in the mode line of a new non-.org file
        header = { "#    -*- mode: org -*-", "" }
      end
      local fmt = config.opts.archive_file_header_format
      if fmt then
        local text = fmt:gsub("%%s", function()
          return file.filename
        end)
        local tl
        tl, open_line = text_lines(text)
        vim.list_extend(header, tl)
      end
      if #header > 0 then
        vim.api.nvim_buf_set_lines(abuf, 0, -1, false, header)
      end
    end
  end
  -- Alternate spellings and symlinks can load the source buffer too.
  same = abuf == bufnr
  local original = vim.api.nvim_buf_get_lines(abuf, 0, -1, false)
  local modified = vim.bo[abuf].modified
  local at, level, blank = archive_point(abuf, loc, closed or date.today(), open_line)
  if same then
    local s1, e1 = source:rows()
    local parent = files.get_buffer(abuf):headline_at(at)
    while parent and parent.level >= level do
      parent = parent.parent
    end
    if parent and s1 and e1 and parent.line >= s1 and parent.line <= e1 then
      source:del()
      utils.restore_buffer(abuf, original, modified)
      utils.warn("Cannot archive to a position inside the source subtree")
      return
    end
  end
  local new = edit.paste_relevel(lines, level, files.get_buffer(abuf).settings.todo)
  if blank then
    table.insert(new, 1, "")
  end
  at = put(abuf, at, new)
  local lnum = at + 1 + (blank and 1 or 0)
  -- org-archive-subtree-add-inherited-tags: "infile" (default) | true | false
  local add_itags = config.opts.archive_subtree_add_inherited_tags
  if add_itags == nil then
    add_itags = "infile"
  end
  if #itags > 0 and (add_itags == true or (add_itags == "infile" and same)) then
    -- (an OrgTagsChanged handler may move the entry)
    lnum = select(2, edit.update_headline(abuf, lnum, { tags = all_tags }))
  end
  mark_done(abuf, lnum, file.settings.todo)
  for _, p in ipairs(props) do
    edit.set_property(abuf, lnum, p[1], p[2])
  end
  local data = { bufnr = bufnr, lnum = s, title = title, archive_file = loc.filename }
  fire("OrgArchiveFinalize", vim.tbl_extend("force", data, { bufnr = abuf, lnum = lnum }))
  -- org-archive-subtree-save-file-p
  ---@type boolean|"from_org"|"from_agenda"
  local save = config.opts.archive_subtree_save_file
  if save == "from_org" or save == "from_agenda" then
    save = save == (opts.from_agenda and "from_agenda" or "from_org")
  end
  if not same and save then
    local ok, err = utils.save_buffer(abuf)
    if not ok then
      source:del()
      utils.restore_buffer(abuf, original, modified)
      utils.error("Archive not saved, subtree kept: " .. err)
      return
    end
  end
  require("org.id").register_lines(new, vim.fs.normalize(loc.filename))
  local parent = hl.parent and marks.set(bufnr, hl.parent.line)
  fire("OrgArchive", data)
  local first = source:rows()
  if first then
    delete_attachments(bufnr, first)
  end
  -- back in the source, wherever the archived copy pushed it
  local rs, re = source:rows()
  source:del()
  if rs and re then
    -- org-cut-subtree takes the blank lines up to the next heading too
    -- (blank lines the archived copy put after the subtree, in the same file)
    local n = vim.api.nvim_buf_line_count(bufnr)
    while re < n and is_blank(get_line(bufnr, re + 1)) do
      re = re + 1
    end
    vim.api.nvim_buf_set_lines(bufnr, rs - 1, re, false, {})
  else
    utils.warn("The archived subtree was removed from " .. utils.abbreviate(file.filename))
  end
  if parent then
    local pline = parent:lnum()
    parent:del()
    if pline then
      utils.try("archive: update statistics cookies", require("org.lists").update_statistics_for, bufnr, pline)
    end
  end
  -- (nowhere to put the cursor when an OrgArchive handler removed the entry)
  if rs and bufnr == vim.api.nvim_get_current_buf() then
    local n = vim.api.nvim_buf_line_count(bufnr)
    pcall(vim.api.nvim_win_set_cursor, 0, { math.max(1, math.min(rs, n)), 0 })
  end
  utils.notify(string.format('Subtree "%s" archived in %s', title, utils.abbreviate(loc.filename)))
  return abuf
end

--- Move the subtree at target under its "Archive" sibling
--- (org-archive-to-archive-sibling). The sibling gets the ARCHIVE tag and
--- is created at the end of the parent's subtree when missing.
---@param target? org.Target
function M.archive_to_sibling(target)
  if target == nil and loop_region(M.archive_to_sibling, true, true) then
    return
  end
  local bufnr, file, hl = edit.resolve_headline(target)
  if not (bufnr and file and hl) then
    return
  end
  local name = config.opts.archive_sibling_heading or "Archive"
  -- the first sibling whose line starts with the stars, the name and the
  -- ARCHIVE tag, as org-archive-to-archive-sibling searches the parent's
  -- subtree for it ("^** *Archive *:ARCHIVE:", the ARCHIVE tag first)
  local siblings = hl.parent and hl.parent.children or file.children
  local pat = "^" .. string.rep("%*", hl.level) .. " [ \t]*" .. vim.pesc(name) .. "[ \t]*:ARCHIVE:"
  local sib
  for _, c in ipairs(siblings) do
    if c.level == hl.level and c.raw:match(pat) then
      sib = c
      break
    end
  end
  local s, e = hl.line, hl.end_line
  if sib == hl then
    local lines = vim.api.nvim_buf_get_lines(bufnr, s - 1, e, false)
    -- the archive sibling itself: Emacs goes to its end, cuts it and
    -- pastes it there one level deeper, so it moves under the sibling
    -- before it (under the parent when it is the first child)
    vim.api.nvim_buf_set_lines(
      bufnr,
      s - 1,
      e,
      false,
      edit.paste_relevel(lines, hl.level + 1, files.get_buffer(bufnr).settings.todo)
    )
    edit.set_property(bufnr, s, "ARCHIVE_TIME", archive_time())
    local up = files.get_buffer(bufnr):headline_at(s)
    up = up and up.parent
    if up then
      utils.try("archive: update TODO statistics", require("org.lists").update_parent_todo_statistics, bufnr, up.line)
    end
    if bufnr == vim.api.nvim_get_current_buf() then
      pcall(vim.api.nvim_win_set_cursor, 0, { s, 0 })
      if up then
        pcall(vim.api.nvim_command, up.line .. "foldclose")
      end
    end
    utils.notify(string.format('Subtree "%s" moved to archive sibling', hl:plain_title()))
    return up and up.line or s
  end
  -- the copy leaves out text shown in the buffer only (transclusion)
  local lines = utils.file_lines(bufnr, s, e)
  local source = assert(marks.range(bufnr, s, e))
  local parent = hl.parent and marks.set(bufnr, hl.parent.line)
  local sib_line
  if sib then
    sib_line = sib.line
  else
    -- created at the end of the parent's subtree (after the source), then
    -- tagged like org-toggle-tag tags it: OrgTagsChanged fires, and its
    -- handlers may move the sibling
    local at = hl.parent and hl.parent.end_line or vim.api.nvim_buf_line_count(bufnr)
    vim.api.nvim_buf_set_lines(bufnr, at, at, false, { string.rep("*", hl.level) .. " " .. name })
    sib_line = select(2, edit.update_headline(bufnr, at + 1, { tags = { "ARCHIVE" } }))
  end
  local sibling = assert(marks.set(bufnr, sib_line))
  local shl = assert(files.get_buffer(bufnr):headline_at(sib_line))
  local at = config.opts.archive_reversed_order and shl.body_end or shl.end_line
  vim.api.nvim_buf_set_lines(
    bufnr,
    at,
    at,
    false,
    edit.paste_relevel(lines, hl.level + 1, files.get_buffer(bufnr).settings.todo)
  )
  edit.set_property(bufnr, at + 1, "ARCHIVE_TIME", archive_time())
  local rs, re = source:rows()
  s, e = assert(rs), assert(re)
  vim.api.nvim_buf_set_lines(bufnr, s - 1, e, false, {})
  sib_line = sibling:lnum()
  local pline = parent and parent:lnum()
  marks.del(source, sibling, parent)
  if pline and sib_line then
    -- the parent's TODO cookies (org-update-parent-todo-statistics from
    -- the Archive sibling)
    utils.try("archive: update TODO statistics", require("org.lists").update_parent_todo_statistics, bufnr, sib_line)
  end
  if bufnr == vim.api.nvim_get_current_buf() then
    local n = vim.api.nvim_buf_line_count(bufnr)
    pcall(vim.api.nvim_win_set_cursor, 0, { math.max(1, math.min(s, n)), 0 })
    -- the sibling's mark is gone when something deleted its line
    if sib_line then
      pcall(vim.api.nvim_command, sib_line .. "foldclose")
    end
  end
  utils.notify(string.format('Subtree "%s" moved to archive sibling', hl:plain_title()))
  return sib_line
end

local function has_open_todo(hl)
  if hl:is_todo() then
    return true
  end
  for _, c in ipairs(hl.children) do
    if has_open_todo(c) then
      return true
    end
  end
  return false
end

--- The first active time stamp in the subtree, when it (and the end of a
--- range) lies before today (org-archive-all-old's test).
local function old_timestamp(hl)
  local today = date.today_days()
  for _, l in ipairs(hl:subtree_lines()) do
    local a, b = l:match("(<%d%d%d%d%-%d%d%-%d%d[^>]*>)%-%-(<%d%d%d%d%-%d%d%-%d%d[^>]*>)")
    local ts = a or l:match("<%d%d%d%d%-%d%d%-%d%d[^>]*>")
    if ts then
      local d = date.parse(ts)
      if not d or d:days() >= today then
        return nil
      end
      if b then
        local d2 = date.parse(b)
        if not d2 or d2:days() >= today then
          return nil
        end
        return "old timestamp " .. a .. "--" .. b
      end
      return "old timestamp " .. ts
    end
  end
end

--- Offer to archive (or tag) every child of the headline at the cursor
--- (every top-level tree when not on a headline) for which `predicate`
--- returns a reason (org-archive-all-matches).
local function archive_all_matches(predicate, opts)
  opts = opts or {}
  local bufnr = vim.api.nvim_get_current_buf()
  local file = files.get_buffer(bufnr)
  local lnum = vim.api.nvim_win_get_cursor(0)[1]
  local on = file:headline_at(lnum)
  local list = (on and on.line == lnum) and on.children or file.children
  local confirm = opts.confirm
    or function(hl, reason)
      local q = opts.tag and "Set ARCHIVE tag? " or "Move subtree to archive? "
      return utils.confirm(q .. "(" .. reason .. ") " .. hl:plain_title())
    end
  local n = marks.with(function(track)
    local candidates = {}
    for _, c in ipairs(list) do
      local reason = predicate(c)
      if reason and not (opts.tag and c:is_archived()) then
        -- archiving (to this file, too) moves the others: follow them
        candidates[#candidates + 1] = { mark = track(bufnr, c.line, nil, { invalidate = true }), reason = reason }
      end
    end
    local count = 0
    -- in buffer order, like org-archive-all-matches
    for _, c in ipairs(candidates) do
      local l = c.mark:lnum()
      local hl = l and files.get_buffer(bufnr):headline_on(l)
      if hl and confirm(hl, c.reason) then
        if opts.tag then
          if not hl:is_archived() then
            M.toggle_archive_tag({ bufnr = bufnr, lnum = hl.line })
          end
        else
          M.archive_subtree({ bufnr = bufnr, lnum = hl.line })
        end
        count = count + 1
      end
    end
    return count
  end)
  utils.notify(string.format("%d trees archived", n))
  return n
end

--- Offer to archive every child of the headline at the cursor (every
--- top-level tree when not on a headline) that has no open TODO entries
--- (org-archive-all-done, C-u C-c C-x C-s). With `opts.tag`, set the
--- ARCHIVE tag instead (C-u C-c C-x a).
---@param opts? { tag?: boolean, confirm?: fun(hl: org.Headline, reason: string): boolean }
---@return integer count of archived entries
function M.archive_all_done(opts)
  return archive_all_matches(function(hl)
    return not has_open_todo(hl) and "no open TODO items" or nil
  end, opts)
end

--- Offer to archive every child of the headline at the cursor (every
--- top-level tree when not on a headline) whose first active time stamp
--- lies before today (org-archive-all-old, C-u C-u C-c C-x C-s).
---@param opts? { tag?: boolean, confirm?: fun(hl: org.Headline, reason: string): boolean }
---@return integer count of archived entries
function M.archive_all_old(opts)
  return archive_all_matches(old_timestamp, opts)
end

--- Toggle the ARCHIVE tag of the headline at target. With a count (C-u
--- C-c C-x a), offer to tag every child without open TODOs instead.
---@param target? org.Target
function M.toggle_archive_tag(target)
  if target == nil and loop_region(M.toggle_archive_tag) then
    return
  end
  if target == nil and vim.v.count > 0 then
    return M.archive_all_done({ tag = true })
  end
  local bufnr, _, hl = edit.resolve_headline(target)
  if not hl then
    return
  end
  local tags = vim.deepcopy(hl.tags)
  local idx
  for i, t in ipairs(tags) do
    if t == "ARCHIVE" then
      idx = i
    end
  end
  if idx then
    table.remove(tags, idx)
  else
    tags[#tags + 1] = "ARCHIVE"
  end
  -- (an OrgTagsChanged handler may move the headline)
  local _, lnum = edit.update_headline(bufnr, hl.line, { tags = tags })
  if not idx and bufnr == vim.api.nvim_get_current_buf() then
    require("org.fold")
    require("org.fold.shared").close_at(lnum)
  end
  if not target then
    utils.notify(idx and "Subtree unarchived" or "Subtree archived")
  end
  return not idx
end

--- Add the ARCHIVE tag to the headline at target (org-archive-set-tag;
--- unlike `toggle_archive_tag`, it never removes it).
---@param target? org.Target
function M.set_archive_tag(target)
  if target == nil and loop_region(M.set_archive_tag) then
    return
  end
  local bufnr, _, hl = edit.resolve_headline(target)
  if not hl then
    return
  end
  if vim.tbl_contains(hl.tags, "ARCHIVE") then
    return true
  end
  return M.toggle_archive_tag({ bufnr = bufnr, lnum = hl.line })
end

--- Archive with `archive_default_command` (org-archive-subtree-default):
--- "archive_subtree", "archive_to_sibling", "set_tag" or a function
--- receiving the target.
---@param target? org.Target
---@param opts? { from_agenda?: boolean }
function M.archive_subtree_default(target, opts)
  local cmd = config.opts.archive_default_command or "archive_subtree"
  if type(cmd) == "function" then
    return cmd(target)
  elseif cmd == "archive_to_sibling" then
    return M.archive_to_sibling(target)
  elseif cmd == "set_tag" then
    return M.set_archive_tag(target)
  end
  return M.archive_subtree(target, opts)
end

return M

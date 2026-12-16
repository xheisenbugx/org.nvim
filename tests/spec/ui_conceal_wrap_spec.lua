-- Conceal-aware 'wrap' (Neovim 0.13+, neovim#42370): persistent conceal
-- marks populated on demand via `_on_conceal` and `nvim__buf_set_conceal_provider`,
-- invalidation on edits/undo/render/toggles, attach/detach/wipeout cleanup,
-- and unchanged behavior on Neovim 0.10-0.12.
local deco = require("org.ui.decorations")

local has_conceal_provider = (vim.api --[[@as table]])["nvim__buf_set_conceal_provider"] ~= nil
local ns_conceal = vim.api.nvim_create_namespace("org.decorations.conceal")

local function skip_without_013()
  if not has_conceal_provider then
    error({ skip = "requires Neovim 0.13+ (nvim__buf_set_conceal_provider)" }, 0)
  end
end

--- Open a 40-column floating window showing `buf` with 'wrap' and
--- 'conceallevel' 2 (never touches global 'columns' or 'lines').
local function open_narrow_win(buf, cursor)
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = 0,
    col = 0,
    width = 40,
    height = 10,
  })
  vim.wo[win].wrap = true
  vim.wo[win].linebreak = false
  vim.wo[win].conceallevel = 2
  vim.wo[win].concealcursor = "nc"
  vim.wo[win].number = false
  vim.wo[win].relativenumber = false
  vim.wo[win].signcolumn = "no"
  vim.wo[win].foldcolumn = "0"
  if cursor then
    vim.api.nvim_win_set_cursor(win, cursor)
  end
  return win
end

local function row_height(win, row)
  return vim.api.nvim_win_text_height(win, { start_row = row, end_row = row }).all
end

local function conceal_marks(buf, row)
  if row ~= nil then
    return vim.api.nvim_buf_get_extmarks(buf, ns_conceal, { row, 0 }, { row, -1 }, { details = true })
  end
  return vim.api.nvim_buf_get_extmarks(buf, ns_conceal, 0, -1, { details = true })
end

describe("conceal-aware wrap (Neovim 0.13+)", function()
  with_config({ ui = { hide_emphasis_markers = true, pretty_entities = true } })

  local wins = {}
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")

  after_each(function()
    for _, w in ipairs(wins) do
      if vim.api.nvim_win_is_valid(w) then
        pcall(vim.api.nvim_win_close, w, true)
      end
    end
    wins = {}
    pcall(vim.cmd, "silent! %bwipeout!")
  end)

  local function track_win(buf, cursor)
    local win = open_narrow_win(buf, cursor)
    wins[#wins + 1] = win
    return win
  end

  it("reflows wrapped height of concealed descriptive links", function()
    skip_without_013()
    local target = "https://example.com/" .. string.rep("segment/", 9)
    -- 100+ bytes raw (3 rows at 40 cols), "See Description end" = 19 cols (1 row)
    local line = "See [[" .. target .. "][Description]] end"
    ok(#line > 80)
    local buf = org_buffer({ line, "other" }, { 2, 0 })
    local win = track_win(buf, { 2, 0 })
    eq(1, row_height(win, 0))
    local marks = conceal_marks(buf, 0)
    ok(#marks >= 2, "expected persistent conceal marks for link target and closing brackets")
    for _, m in ipairs(marks) do
      eq("", m[4].conceal)
      eq(nil, m[4].hl_group)
      eq(nil, m[4].spell)
    end
  end)

  it("reflows wrapped height of concealed emphasis markers and pretty entities", function()
    skip_without_013()
    -- 20 bold single-letter words: raw "*a* " * 15 = 60 cols (2 rows), visible "a " * 15 = 30 cols (1 row)
    local emph = string.rep("*a* ", 15)
    -- 6 "\leftrightarrow " = 96 cols raw (3 rows), visible "↔ " * 6 = 12 cols (1 row)
    local ents = string.rep("\\leftrightarrow ", 6)
    local buf = org_buffer({ emph, ents, "cursor" }, { 3, 0 })
    local win = track_win(buf, { 3, 0 })
    eq(1, row_height(win, 0))
    eq(1, row_height(win, 1))
  end)

  it("respects concealcursor when cursor reveals the line", function()
    skip_without_013()
    local target = "https://example.com/" .. string.rep("segment/", 9)
    local line = "See [[" .. target .. "][Description]] end"
    local buf = org_buffer({ line, "other" }, { 2, 0 })
    local win = track_win(buf, { 2, 0 })
    eq(1, row_height(win, 0))
    vim.wo[win].concealcursor = ""
    vim.api.nvim_win_set_cursor(win, { 1, 0 })
    eq(3, row_height(win, 0))
    vim.api.nvim_win_set_cursor(win, { 2, 0 })
    eq(1, row_height(win, 0))
  end)

  it("invalidates persistent conceal marks on edits, split, join and undo", function()
    skip_without_013()
    local target = "https://example.com/" .. string.rep("segment/", 9)
    local line = "See [[" .. target .. "][Description]] end"
    local buf = org_buffer({ line, "other" }, { 2, 0 })
    -- Break the initial undo block from org_buffer() so undo stops at the initial text
    vim.bo[buf].undolevels = vim.bo[buf].undolevels
    local win = track_win(buf, { 2, 0 })
    eq(1, row_height(win, 0))
    ok(#conceal_marks(buf, 0) > 0)

    -- Single-line edit: break the link closing brackets so no conceal marks remain
    vim.api.nvim_win_set_cursor(win, { 1, #line - 5 })
    vim.cmd("normal! x")
    vim.api.nvim_win_set_cursor(win, { 2, 0 })
    eq(3, row_height(win, 0))
    eq(0, #conceal_marks(buf, 0))

    -- Undo restores the link and reflowed height cleanly
    vim.cmd("silent undo")
    vim.api.nvim_win_set_cursor(win, { 2, 0 })
    eq(1, row_height(win, 0))
    ok(#conceal_marks(buf, 0) > 0)

    -- Replace with plain text via multi-line edit, then undo
    vim.bo[buf].undolevels = vim.bo[buf].undolevels
    vim.api.nvim_buf_set_lines(buf, 0, 1, false, { "plain first", "plain second" })
    eq(1, row_height(win, 0))
    eq(1, row_height(win, 1))
    eq(0, #conceal_marks(buf))

    vim.cmd("silent undo")
    vim.api.nvim_win_set_cursor(win, { 2, 0 })
    eq(1, row_height(win, 0))
    ok(#conceal_marks(buf, 0) > 0)

    -- Split the line inside the link, then join back with gJ
    vim.api.nvim_win_set_cursor(win, { 1, 10 })
    vim.cmd('exe "normal! i\\<CR>\\<Esc>"')
    eq(3, vim.api.nvim_buf_line_count(buf))
    vim.api.nvim_win_set_cursor(win, { 3, 0 })
    eq(1, row_height(win, 0))
    eq(1, row_height(win, 1))
    vim.api.nvim_win_set_cursor(win, { 1, 0 })
    vim.cmd("normal! gJ")
    vim.api.nvim_win_set_cursor(win, { 2, 0 })
    eq(1, row_height(win, 0))
    eq(0, #conceal_marks(buf, 1))
  end)

  it("invalidates persistent conceal marks on M.render() and buffer-var toggles", function()
    skip_without_013()
    local target = "https://example.com/" .. string.rep("segment/", 9)
    local link_line = "See [[" .. target .. "][Description]] end"
    local emph_line = string.rep("*a* ", 15)
    local ent_line = string.rep("\\leftrightarrow ", 6)
    local buf = org_buffer({ link_line, emph_line, ent_line, "cursor" }, { 4, 0 })
    local win = track_win(buf, { 4, 0 })

    eq(1, row_height(win, 0))
    eq(1, row_height(win, 1))
    eq(1, row_height(win, 2))

    -- M.render() clears stale marks and rebuilds cleanly on next measurement
    deco.render(buf, true)
    eq(0, #conceal_marks(buf))
    eq(1, row_height(win, 0))
    ok(#conceal_marks(buf, 0) > 0)

    -- Toggle org_link_descriptive via command and via direct buffer var
    require("org.links").toggle_link_display()
    eq(3, row_height(win, 0))
    eq(0, #conceal_marks(buf, 0))
    require("org.links").toggle_link_display()
    eq(1, row_height(win, 0))
    vim.b[buf].org_link_descriptive = false
    eq(3, row_height(win, 0))
    eq(0, #conceal_marks(buf, 0))
    vim.b[buf].org_link_descriptive = nil
    eq(1, row_height(win, 0))

    -- Toggle org_hide_emphasis_markers directly (without calling M.render())
    vim.b[buf].org_hide_emphasis_markers = false
    eq(2, row_height(win, 1))
    eq(0, #conceal_marks(buf, 1))
    vim.b[buf].org_hide_emphasis_markers = true
    eq(1, row_height(win, 1))
    ok(#conceal_marks(buf, 1) > 0)

    -- Toggle org_pretty_entities via command and via direct buffer var
    deco.toggle_pretty_entities()
    eq(3, row_height(win, 2))
    eq(0, #conceal_marks(buf, 2))
    deco.toggle_pretty_entities()
    eq(1, row_height(win, 2))
    vim.b[buf].org_pretty_entities = false
    eq(3, row_height(win, 2))
    eq(0, #conceal_marks(buf, 2))
    vim.b[buf].org_pretty_entities = nil
    eq(1, row_height(win, 2))
  end)

  it("balances nvim__buf_set_conceal_provider across attach, detach, reload and wipeout", function()
    skip_without_013()
    local f = dir .. "/lifecycle.org"
    local target = "https://example.com/" .. string.rep("segment/", 9)
    vim.fn.writefile({ "See [[" .. target .. "][Description]] end", "other" }, f)
    vim.cmd("edit! " .. vim.fn.fnameescape(f))
    local buf = vim.api.nvim_get_current_buf()
    local win = track_win(buf, { 2, 0 })

    eq(true, deco.has_conceal_provider(buf))
    eq(1, vim.api.nvim__buf_stats(buf).conceal_providers)
    eq(1, row_height(win, 0))

    -- Repeated attach does not double-increment the conceal provider counter
    deco.attach(buf, true)
    eq(1, vim.api.nvim__buf_stats(buf).conceal_providers)

    -- :edit! resets Neovim's buffer state; re-attach re-enables the provider
    vim.cmd("edit!")
    vim.wo[win].wrap = true
    vim.api.nvim_win_set_cursor(win, { 2, 0 })
    eq(true, deco.has_conceal_provider(buf))
    eq(1, vim.api.nvim__buf_stats(buf).conceal_providers)
    eq(1, row_height(win, 0))

    -- :bunload + :buffer also keeps the conceal provider balanced
    vim.cmd("enew")
    vim.cmd("bunload " .. buf)
    vim.cmd("buffer " .. buf)
    vim.wo[win].wrap = true
    vim.api.nvim_win_set_cursor(win, { 2, 0 })
    eq(true, deco.has_conceal_provider(buf))
    eq(1, vim.api.nvim__buf_stats(buf).conceal_providers)
    eq(1, row_height(win, 0))

    -- Detach decrements back to 0 and clears persistent conceal marks; repeated detach is safe
    deco.detach(buf)
    eq(false, deco.has_conceal_provider(buf))
    eq(0, vim.api.nvim__buf_stats(buf).conceal_providers)
    eq(0, #conceal_marks(buf))
    deco.detach(buf)
    eq(0, vim.api.nvim__buf_stats(buf).conceal_providers)

    -- Re-attach then wipeout cleans up without error
    deco.attach(buf)
    eq(1, vim.api.nvim__buf_stats(buf).conceal_providers)
    vim.cmd("bwipeout! " .. buf)
    eq(false, deco.has_conceal_provider(buf))
    deco.detach(buf)
  end)
end)

describe("conceal-aware wrap fallback and cross-version safety", function()
  with_config({ ui = { hide_emphasis_markers = true, pretty_entities = true } })

  local wins = {}
  after_each(function()
    for _, w in ipairs(wins) do
      if vim.api.nvim_win_is_valid(w) then
        pcall(vim.api.nvim_win_close, w, true)
      end
    end
    wins = {}
    pcall(vim.cmd, "silent! %bwipeout!")
  end)

  it("keeps Neovim 0.10-0.12 behavior completely unchanged when conceal provider API is absent", function()
    if has_conceal_provider then
      error({ skip = "tests pre-0.13 fallback only" }, 0)
    end
    local target = "https://example.com/" .. string.rep("segment/", 9)
    local line = "See [[" .. target .. "][Description]] end"
    local buf = org_buffer({ line, "other" }, { 2, 0 })
    local win = open_narrow_win(buf, { 2, 0 })
    wins[#wins + 1] = win

    eq(false, deco.has_conceal_provider(buf))
    eq(3, row_height(win, 0))
    eq(0, #conceal_marks(buf))
    eq("", deco.concealed(buf, 0, 4))
  end)

  it("follows direct b:org_pretty_entities changes without M.render()", function()
    local buf = org_buffer({ "see \\alpha end" }, { 1, 0 })
    local function has_alpha()
      for _, m in ipairs(deco.line_marks(buf, 0)) do
        if m[2].conceal == "α" then
          return true
        end
      end
      return false
    end
    eq(true, has_alpha())
    vim.b[buf].org_pretty_entities = false
    eq(false, has_alpha())
    vim.b[buf].org_pretty_entities = nil
    eq(true, has_alpha())
  end)

  it("handles repeated attach, detach and BufWipeout safely on all Neovim versions", function()
    local buf = org_buffer({ "[[https://example.com][link]]" }, { 1, 0 })
    deco.attach(buf, true)
    deco.detach(buf)
    deco.detach(buf)
    eq(false, deco.has_conceal_provider(buf))
    deco.attach(buf)
    vim.cmd("bwipeout! " .. buf)
    eq(false, deco.has_conceal_provider(buf))
    deco.detach(buf)
  end)
end)

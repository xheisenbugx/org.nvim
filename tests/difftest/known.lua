-- Known differences between org.nvim and Emacs Org 9.8.13 that `make
-- difftest` finds on generated documents. A diff hunk matching an entry
-- doesn't fail the run (the report counts it); any other hunk does.
--
-- Intentional differences belong in NORMALISE (tests/emacs_parity.lua,
-- documented under :h org-differences), not here. This list is for real
-- bugs not fixed yet (or Emacs behaviour still to decide on): each entry
-- says what differs, and goes away with the fix. Keep the entries narrow,
-- so that they don't hide other bugs.
--
--   oracle  Lua pattern for the oracle name (anchored), e.g. "export%-.*"
--   emacs   Lua pattern searched in the hunk's Emacs lines (joined by \n)
--   ours    the same for org.nvim's lines
--   either  Lua pattern searched in the Emacs or in org.nvim's lines
--   input   Lua pattern one line of the input document must match, or a
--           function(lines) -> boolean
--   same    function(text) -> string: the hunk matches when both sides
--           (their lines joined by \n) are equal once rewritten by it
--   broad   the `same` rewrite erases a lot (digits, whitespace, line
--           order): when several rewrites apply to one hunk, it goes last
--   moves   the `same` rewrite sorts lines: the hunks left unknown (lines
--           moved between them) match together when it makes all their
--           lines equal
--   reason  what's wrong
-- Every field given must match. A hunk that no entry matches alone but
-- that all applicable `same` rewrites together make equal (two known
-- differences next to each other) is known too.
---@class difftest.Known
---@field oracle? string
---@field emacs? string
---@field ours? string
---@field either? string
---@field input? string|fun(lines: string[]): boolean
---@field same? fun(text: string): string
---@field broad? boolean
---@field moves? boolean
---@field reason string

local function item(rest)
  return rest:match("^[-+*]%s") or rest:match("^[-+*]$") or rest:match("^%w+[.)]%s") or rest:match("^%w+[.)]$")
end

---@type difftest.Known[]
return {
  {
    oracle = "export%-org",
    reason = [[Org export of a list nested in an item: org-list-repair
      re-indents the sub-list's text lines with indent-line-to, a tab from
      column 8 on (indent-tabs-mode), and the outer item then puts its
      indentation in front of that tab, which absorbs it: the line stays
      at column 8 while its item moves right, and with deeper nesting it
      ends up at its bullet's column, which hands it to the parent item.
      org.nvim indents with spaces (:h org-differences), so the line moves
      with its item. Intentional; NORMALISE can't express it (it rewrites
      one line at a time, for every export). Text lines indented 8 columns
      or more are compared at 8.]],
    input = function(lines)
      for _, l in ipairs(lines) do
        local ws, rest = l:match("^([ \t]*)(.*)$")
        if ws ~= "" and item(rest) then
          return true
        end
      end
      return false
    end,
    broad = true,
    same = function(s)
      return (
        s:gsub("[^\n]+", function(l)
          local ws, rest = l:match("^( *)(.*)$")
          if #ws >= 8 and rest ~= "" and not item(rest) then
            return string.rep(" ", 8) .. rest
          end
          return l
        end)
      )
    end,
  },
}

-- Capture from Visual mode with real keys: the global capture keys work on
-- a selection (Emacs org-capture uses the active region for %i) instead of
-- falling through to Normal-mode keys that change the selected text.
local Screen = require("tests.screen")

describe("capture from Visual mode", function()
  local target

  local function start()
    target = vim.fn.tempname() .. ".org"
    vim.fn.writefile({ "* Inbox" }, target)
    return Screen.new({
      width = 80,
      height = 20,
      setup = {
        capture = {
          templates = {
            t = { description = "Quote", target = target, template = "* Q\n%i", immediate_finish = false },
          },
        },
      },
    })
  end

  -- select the second line with V, press `keys`, choose the template
  local function capture_line(screen, keys, file, selection, text)
    if file then
      screen:lua("local f, l = ...; vim.fn.writefile(l, f); vim.cmd.edit(f)", file, { "one", "two words", "three" })
    else
      screen:org({ "* Notes", text or "two words", "three" })
    end
    screen:lua("vim.api.nvim_win_set_cursor(0, { 2, 0 })")
    screen:input((selection or "V") .. keys)
    -- type the template key once the menu is up (a key typed earlier is
    -- run when Visual mode ends: fix/visual-typeahead)
    ok(
      vim.wait(5000, function()
        return screen:snapshot():find("Quote", 1, true) ~= nil
      end, 20),
      "capture menu did not open"
    )
    screen:input("t")
    -- wait on the rendered screen rather than an RPC, so we never call into
    -- the child Neovim while it may still sit inside the menu's getchar()
    ok(
      vim.wait(5000, function()
        return screen:snapshot():find("* Q", 1, true) ~= nil
      end, 20),
      "capture buffer did not open"
    )
    return screen:lua([[
      local source = vim.fn.bufnr("#")
      return {
        capture = vim.api.nvim_buf_get_lines(0, 0, -1, false),
        line = vim.api.nvim_buf_get_lines(source, 1, 2, false)[1],
        modified = vim.bo[source].modified,
        mode = vim.api.nvim_get_mode().mode,
      }]])
  end

  for _, keys in ipairs({ "<Space>oc", "<C-c>c" }) do
    it(keys .. " captures the selected line as %i and leaves it alone", function()
      local screen = start()
      local st = capture_line(screen, keys)
      screen:close()
      eq({ "* Q", "two words" }, st.capture)
      eq("two words", st.line)
      eq(false, st.modified)
      eq("n", st.mode)
    end)
  end

  it("uses just the selected columns of a Visual block", function()
    local screen = start()
    local st = capture_line(screen, "<Space>oc", nil, "<C-v>jl")
    screen:close()
    eq({ "* Q", "tw", "th" }, st.capture)
  end)

  it("respects exclusive character selections", function()
    local screen = start()
    screen:lua("vim.o.selection='exclusive'")
    local st = capture_line(screen, "<Space>oc", nil, "v2l")
    screen:close()
    eq({ "* Q", "tw" }, st.capture)
  end)

  it("preserves tabs, wide characters and combining marks in reverse selections", function()
    local screen = start()
    screen:lua([[
      local capture = require("org.capture")
      local start_capture = capture.capture
      capture.capture = function(tpl, opts)
        vim.g.selected_text = opts.initial
        return start_capture(tpl, opts)
      end
    ]])
    capture_line(screen, "<Space>oc", nil, "3lv2h", "a界é\tz")
    local initial = screen:lua("return vim.g.selected_text")
    screen:close()
    eq("界é\t", initial)
  end)

  it("works in a buffer that is not org", function()
    local screen = start()
    local st = capture_line(screen, "<Space>oc", vim.fn.tempname() .. ".txt")
    screen:close()
    eq({ "* Q", "two words" }, st.capture)
    eq("two words", st.line)
    eq(false, st.modified)
  end)
end)

-- reveal.js back-end (a port of ox-reveal). The .html files next to the
-- fixtures were written by Emacs 31.1 with Org 9.8.7 and ox-reveal f55c851
-- (github.com/yjwen/org-reveal): tests/fixtures/export/reveal/gen.el, with
-- user-full-name "Jane Doe" and, for config.org, the org-reveal-*
-- variables mirrored in the test below.

local export = require("org.export")
local ox = require("org.export.ox")
local root = vim.fs.normalize(vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h"))
local dir = root .. "/fixtures/export/reveal"

local function read(path)
  local f = assert(io.open(path, "rb"))
  local s = f:read("*a")
  f:close()
  return s
end

-- the ids Org makes up for elements without one differ from run to run
local function ids(s)
  return (s:gsub('id="org%x%x%x%x%x%x%x"', 'id="orgID"'))
end

local function reveal(lines, opts)
  return (ox.export_as("reveal", lines, opts or {}))
end

local function has(s, sub)
  ok(s:find(sub, 1, true), "missing: " .. sub .. "\n---\n" .. s)
end
local function hasnt(s, sub)
  ok(not s:find(sub, 1, true), "unexpected: " .. sub .. "\n---\n" .. s)
end

local function golden(name, opts, expected)
  local src = dir .. "/" .. name .. ".org"
  opts = vim.tbl_extend("force", { filename = src }, opts or {})
  eq(ids(read(dir .. "/" .. (expected or name) .. ".html")), ids(reveal(vim.fn.readfile(src), opts)))
end

-- export options merged over the defaults (with_config replaces `export`)
local function with_export(overrides)
  local saved
  before_each(function()
    local opts = require("org.config").opts
    saved = opts.export
    opts.export = vim.tbl_deep_extend("force", vim.deepcopy(saved), overrides)
  end)
  after_each(function()
    require("org.config").opts.export = saved
  end)
end

local function tmpdir()
  local d = vim.fn.tempname()
  vim.fn.mkdir(d, "p")
  return require("org.utils").realpath(d)
end

describe("export reveal: Emacs ox-reveal output", function()
  with_export({ author = "Jane Doe", email = "jane@example.com" })

  it("reveal.js 4 from a URL: plugins, fragments, split, notes, source blocks", function()
    golden("basic")
  end)

  it("reveal.js 3: dependencies, backgrounds, headers, lists, vertical slides", function()
    golden("legacy")
  end)

  it("a single file embeds the scripts, the stylesheets and the images", function()
    golden("single/single")
  end)

  it("the presenter's file of a multiplexed presentation, and the audience's", function()
    golden("multiplex")
    golden("multiplex", { ext = { reveal_client_multiplex = true } }, "multiplex_client")
  end)

  it("the narrowed subtree: its headline is a slide, no title or TOC slide", function()
    golden("subtree", { narrow_line = 12, ext = { reveal_subtree = true } })
  end)
end)

describe("export reveal: options", function()
  with_export({
    author = "Jane Doe",
    reveal = {
      root = "https://example.com/reveal",
      reveal_js_version = 4,
      hlevel = 2,
      title_slide = false,
      theme = "night",
      plugins = { "highlight", "zoom", "CopyCode" },
      external_plugins = { CopyCode = { "https://example.com/copycode.js" } },
      extra_script_src = { "after.js" },
      extra_script = "console.log(1);",
      default_frag_style = "grow",
      slide_id_head = "s-",
      ignore_speaker_notes = true,
      klipsify_src = true,
    },
  })

  it("export.reveal sets what the org-reveal-* variables do", function()
    golden("config")
  end)
end)

describe("export reveal", function()
  it("is the reveal format of the dispatcher", function()
    local out = export.to_string("reveal", { lines = { "#+OPTIONS: toc:nil", "* One", "Text." } })
    has(out, '<div class="reveal">')
    has(out, "./reveal.js/css/theme/moon.css")
    has(out, "plugin/notes/notes.js")
  end)

  it("finds reveal.js 4 by its dist/ directory", function()
    local d = tmpdir()
    vim.fn.mkdir(d .. "/reveal.js/dist", "p")
    vim.fn.writefile({ "" }, d .. "/reveal.js/dist/reveal.css")
    local out = reveal({ "* One" }, { filename = d .. "/talk.org" })
    has(out, "./reveal.js/dist/reveal.css")
    has(out, '<script src="./reveal.js/dist/reveal.js">')
    has(out, "plugins: [RevealMarkdown, RevealZoom, RevealNotes]")
    hasnt(out, "dependencies:")
  end)

  it("takes a remote root without a version as reveal.js 4, its plugins too", function()
    local out = reveal({
      "#+REVEAL_ROOT: https://cdn.jsdelivr.net/npm/reveal.js@4.6.1",
      "#+REVEAL_PLUGINS: (highlight notes)",
      "* One",
    })
    has(out, "https://cdn.jsdelivr.net/npm/reveal.js@4.6.1/dist/reveal.css")
    has(out, '<script src="https://cdn.jsdelivr.net/npm/reveal.js@4.6.1/dist/reveal.js">')
    has(out, '<script src="https://cdn.jsdelivr.net/npm/reveal.js@4.6.1/plugin/highlight/highlight.js">')
    has(out, "plugins: [RevealHighlight, RevealNotes]")
    hasnt(out, "dependencies:")
    hasnt(out, "css/print/pdf.css")
  end)

  it("keeps an explicit reveal.js 3 for a remote root", function()
    local out = reveal({
      "#+REVEAL_ROOT: https://example.com/reveal.js",
      "#+REVEAL_REVEAL_JS_VERSION: 3",
      "* One",
    })
    has(out, "https://example.com/reveal.js/css/reveal.css")
    has(out, "https://example.com/reveal.js/js/reveal.js")
    has(out, "dependencies:")
  end)

  it("takes a file: URL root as a file name for the reveal.js script", function()
    local win = vim.fn.has("win32") == 1
    local url = win and "file:///C:/reveal" or "file:///opt/reveal"
    local out = reveal({ "#+REVEAL_ROOT: " .. url, "#+REVEAL_REVEAL_JS_VERSION: 4", "* One" })
    has(out, '<link rel="stylesheet" href="' .. url .. '/dist/reveal.css"/>')
    has(out, '<script src="' .. (win and "C:/reveal" or "/opt/reveal") .. '/dist/reveal.js">')
  end)

  it("reads a footnote defined outside the narrowed subtree", function()
    local out = reveal(
      { "* A", "Text[fn:1]", "* B", "* Footnotes", "[fn:1] def" },
      { narrow_line = 1, ext = { reveal_subtree = true } }
    )
    has(out, "<sup>")
  end)

  it("makes an empty title slide of reveal_title_slide:t, as ox-reveal does", function()
    has(reveal({ "#+OPTIONS: reveal_title_slide:t", "* One" }), '<section id="sec-title-slide">\n</section>')
  end)

  it("takes an upper case image name and an empty root as ox-reveal does", function()
    local out = reveal({
      "#+REVEAL_ROOT:",
      "* One",
      ":PROPERTIES:",
      ":reveal_background: ./IMG.PNG",
      ":reveal_background_iframe: x",
      ":END:",
    })
    has(out, "./css/reveal.css")
    has(out, "background-image: url('./IMG.PNG');")
  end)

  it("fails when a single file presentation can't read a file", function()
    local good, err = pcall(reveal, { "#+OPTIONS: reveal_single_file:t", "* One" }, { filename = tmpdir() .. "/t.org" })
    ok(not good)
    ok(tostring(err):find("Cannot read ./reveal.js/css/reveal.css", 1, true), err)
  end)

  it("keeps the fragment class when the element has a class of its own", function()
    local out = reveal({ "* One", "#+ATTR_HTML: :class mine", "#+ATTR_REVEAL: :frag grow", "Text." })
    has(out, '<p class="fragment grow">')
  end)

  it("warns about an obsolete option", function()
    local utils = require("org.utils")
    local warn, msg = utils.warn, nil
    utils.warn = function(m)
      msg = m
    end
    local good, err = pcall(reveal, { "#+OPTIONS: reveal_control:t", "* One" })
    utils.warn = warn
    ok(good, err)
    ok(msg and msg:find("reveal_control", 1, true), msg)
  end)

  it("writes FILE.html and, with multiplexing, FILE_client.html", function()
    local d = tmpdir()
    local src = d .. "/multiplex.org"
    vim.fn.writefile(vim.fn.readfile(dir .. "/multiplex.org"), src)
    vim.cmd.edit(vim.fn.fnameescape(src))
    local out = export.export("reveal")
    eq(d .. "/multiplex.html", out)
    has(read(out), "/master.js")
    has(read(d .. "/multiplex_client.html"), "secret: null")
    vim.cmd("bwipeout!")
  end)

  it("exports the narrowed subtree in the background too (R S with async on)", function()
    local d = tmpdir()
    local src = d .. "/subtree.org"
    vim.fn.writefile(vim.fn.readfile(dir .. "/subtree.org"), src)
    vim.cmd.edit(vim.fn.fnameescape(src))
    local entry = export.export_async("reveal", { narrow_line = 12, ext = { reveal_subtree = true } })
    ok(vim.wait(20000, function()
      return not entry.running
    end, 10))
    eq(d .. "/subtree.html", vim.fn.fnamemodify(entry.source, ":p"))
    local out = read(d .. "/subtree.html")
    has(out, '<section id="slide-exported">')
    has(out, '<section id="slide-child">')
    hasnt(out, "sec-title-slide")
    hasnt(out, "slide-skipped")
    export.stack_clear()
    vim.cmd("bwipeout!")
  end)

  it("publishes with the reveal function, the client file too", function()
    local d = tmpdir()
    local out = require("org.export.publish").functions.reveal({}, dir .. "/multiplex.org", d)
    eq(d .. "/multiplex.html", out)
    has(read(d .. "/multiplex_client.html"), "/client.js")
  end)

  it("reveal_manual_toc inserts links to every headline", function()
    local buf = org_buffer({ "", "* TODO One :tag:", "** Two" }, { 1, 0 })
    require("org.export.reveal").manual_toc()
    eq({ "  - [[One][One]]", "    - [[Two][Two]]", "* TODO One :tag:", "** Two" }, buf_lines(buf))
  end)
end)

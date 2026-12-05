---@mod org.export.reveal reveal.js back-end (port of ox-reveal.el)
---
--- Not part of Emacs Org: a port of ox-reveal (github.com/yjwen/org-reveal),
--- derived from `html`. Headlines become reveal.js slides (those deeper
--- than `#+REVEAL_HLEVEL` stack vertically under their parent), with a
--- title slide, a table of contents slide, fragments (`#+ATTR_REVEAL:
--- :frag`), speaker notes (`#+begin_notes`), slide backgrounds
--- (`:reveal_background:` properties), `#+REVEAL: split`, plugins,
--- multiplexing and single file export. The output follows ox-reveal's,
--- its quirks included.

local ox = require("org.export.ox")
local element = require("org.export.element")
local html = require("org.export.html")
local shared = require("org.export.html.shared")
local utils = require("org.utils")

local M = {}

M.extension = "html"

local fmt = string.format
local nw = ox.nw
local trim = ox.trim
local H = html.transcoders
local attribute_string = html.attribute_string
local encode = html.encode_plain_text

local DEFAULT_PLUGINS = { "markdown", "zoom", "notes" }
local MATHJAX_URL = "https://cdnjs.cloudflare.com/ajax/libs/mathjax/2.7.5/MathJax.js?config=TeX-AMS-MML_HTMLorMML"

local function rcfg()
  return (require("org.config").opts.export or {}).reveal or {}
end

--- The reveal option `name`, or `default` when it is unset.
---@param name string
---@param default any
---@return any
local function opt(name, default)
  local v = rcfg()[name]
  if v == nil then
    return default
  end
  return v
end

--- The option `name`, with false (the "unset" of a string option) as nil.
local function opt_string(name)
  return opt(name, false) or nil
end

--- `f` formatted with `v`, or "" without one (if-format).
local function if_format(f, v)
  return v and fmt(f, v) or ""
end

--- Attribute string of `{ { key, value }, ... }`, the pairs without a
--- value left out.
local function attrs(pairs_)
  local a = { _keys = {} }
  for _, kv in ipairs(pairs_) do
    if kv[2] then
      a._keys[#a._keys + 1] = kv[1]
      a[kv[1]] = kv[2]
    end
  end
  return attribute_string(a)
end

---------------------------------------------------------------------------
-- Files
---------------------------------------------------------------------------

--- org-reveal--file-url-to-path
local function strip_file_url(url)
  return (url:gsub(vim.fn.has("win32") == 1 and "^file:///" or "^file://", ""))
end

--- `path` (or file: URL) as a file name, a relative one from the
--- directory of the exported file.
local function local_file(path, info)
  path = strip_file_url(path)
  if utils.is_absolute(path) then
    return path
  end
  local dir = info.input_file and vim.fn.fnamemodify(info.input_file, ":p:h") or vim.fn.getcwd()
  return dir .. "/" .. path
end

---@return string|nil
local function read_file(path)
  local f = io.open(path, "rb")
  if not f then
    return nil
  end
  local s = f:read("*a")
  f:close()
  return s
end

--- org-reveal--replace-first-%s: the first `%s` of `f` becomes `str` (or
--- the first `%%` a `%`, whichever comes first).
local function replace_first_s(f, str)
  local i = 1
  while true do
    local a = f:find("%", i, true)
    if not a or a == #f then
      return f
    end
    local c = f:sub(a + 1, a + 1)
    if c == "s" or c == "%" then
      return f:sub(1, a - 1) .. (c == "%" and "%" or str) .. f:sub(a + 2)
    end
    i = a + 2
  end
end

---------------------------------------------------------------------------
-- Options read at export time
---------------------------------------------------------------------------

--- org-reveal--get-hlevel
local function hlevel(info)
  if info.reveal_hlevel then
    -- string-to-number: the leading digits
    return tonumber(tostring(info.reveal_hlevel):match("^%s*(%d+)")) or 0
  end
  return opt("hlevel", 1)
end

--- org-reveal--get-reveal-js-version: 3, 4 or nil (find out). ox-reveal
--- remembers a version it found in `org-reveal-reveal-js-version`; here it
--- is remembered for the rest of this export only. A remote root (http or
--- https) without a version is reveal.js 4 everywhere: ox-reveal takes it
--- as 4 for the paths only, and loads the plugins the reveal.js 3 way,
--- which reveal.js 4 ignores (see |org-export-reveal|).
local function js_version(info)
  if info.reveal_reveal_js_version then
    return tonumber(info.reveal_reveal_js_version)
  end
  local version = info.reveal_found_version or opt("reveal_js_version", false) or nil
  if not version and (info.reveal_root or ""):match("^https?://") then
    return 4
  end
  return version
end

--- org-reveal-root-path
local function root_path(info)
  -- file-name-as-directory: "" is "./"
  return info.reveal_root == "" and "./" or (info.reveal_root:gsub("/?$", "/", 1))
end

--- org-reveal--choose-path: `root .. v4` for reveal.js 4 (given, or found
--- under a local `root`; a remote one is taken to be 4), else `root .. v3`.
local function choose_path(root, version, v4, v3, info)
  local use4 = version == 4
  if not use4 and not version then
    if root:match("^https?://") then
      use4 = true
    elseif vim.uv.fs_stat(local_file(root .. v4, info)) then
      info.reveal_found_version = 4
      use4 = true
    end
  end
  return root .. (use4 and v4 or v3)
end

--- The list a keyword holds as a Lisp list ("(markdown notes)"), or nil.
local function read_list(s)
  if type(s) ~= "string" or not s:match("^%s*%(") then
    return nil
  end
  local list = ox.read_sexp(s, (s:find("(", 1, true)))
  return type(list) == "table" and list or nil
end

--- org-reveal--get-plugins
local function plugins(info)
  local list = read_list(info.reveal_plugins)
  if list and #list > 0 then
    return vim.tbl_map(tostring, list)
  end
  return opt("plugins", DEFAULT_PLUGINS)
end

--- org-reveal--using-highlight.js
local function using_highlight(info)
  return vim.tbl_contains(plugins(info), "highlight")
end

--- `export.reveal.external_plugins` as `{ name, value }` pairs, by name.
local function external_plugins()
  local out = {}
  for name, value in pairs(opt("external_plugins", {})) do
    out[#out + 1] = { name, value }
  end
  table.sort(out, function(a, b)
    return a[1] < b[1]
  end)
  return out
end

---------------------------------------------------------------------------
-- Fragments
---------------------------------------------------------------------------

--- frag-style
local function frag_style(frag, info)
  if frag == "t" then
    local default = info.reveal_default_frag_style
    return default and ("fragment " .. default) or "fragment"
  end
  return "fragment " .. frag
end

--- frag-class: ` class="fragment ..."` of an element with `:frag`, or nil.
local function frag_class(el, info)
  local frag = ox.read_attribute("attr_reveal", el, "frag")
  if not frag then
    return nil
  end
  return fmt(' class="%s"', frag_style(frag, info))
    .. if_format(' data-fragment-index="%s"', ox.read_attribute("attr_reveal", el, "frag_idx"))
end

--- org-reveal--update-attr-html: the fragment as #+ATTR_HTML of `el`,
--- before its own. With a `:class` there too, ox-reveal writes two class
--- attributes and the browser keeps the first, the fragment's: here the
--- fragment goes last, where the last `:class` is the one written.
local function update_attr_html(el, frag, default_style, frag_index)
  if not frag or frag == "none" then
    return
  end
  local attr = {}
  if frag_index then
    attr[#attr + 1] = ":data-fragment-index " .. frag_index
  end
  if frag == true or frag == "t" then
    attr[#attr + 1] = ":class fragment" .. (default_style and (" " .. default_style) or "")
  else
    attr[#attr + 1] = ":class fragment " .. frag
  end
  if ox.read_attribute("attr_html", el, "class") then
    el.attr_html = vim.list_extend(el.attr_html, attr)
  else
    el.attr_html = vim.list_extend(attr, el.attr_html or {})
  end
end

--- org-reveal-append-frag: `#+ATTR_REVEAL: :frag` as an HTML class of the
--- element, or of each item for a list of styles on a plain list.
local function append_frag(el, default_style)
  local frag = ox.read_attribute("attr_reveal", el, "frag")
  if not frag then
    return
  end
  local frag_index = ox.read_attribute("attr_reveal", el, "frag_idx")
  local frags = el.type == "plain-list" and read_list(frag)
  if not frags then
    return update_attr_html(el, frag, default_style, frag_index)
  end
  if default_style then
    for i, f in ipairs(frags) do
      if f == true then
        frags[i] = default_style
      end
    end
  end
  local items = el.contents
  local indexes = read_list(frag_index)
  if indexes then
    for i = 1, math.min(#items, #frags, #indexes) do
      update_attr_html(items[i], frags[i], default_style, indexes[i])
    end
    return
  end
  -- the last style goes on for the items left
  for i = 1, #items do
    update_attr_html(items[i], frags[math.min(i, #frags)], default_style)
  end
end

local OBSOLETE = {
  "reveal_control",
  "reveal_progress",
  "reveal_history",
  "reveal_center",
  "reveal_slide_number",
  "reveal_rolling_links",
  "reveal_keyboard",
  "reveal_overview",
  "reveal_width",
  "reveal_height",
  "reveal_margin",
  "reveal_min_scale",
  "reveal_max_scale",
  "reveal_trans",
  "reveal_speed",
}

--- org-reveal-filter-parse-tree
local function filter_parse_tree(tree, _, info)
  local default_style = info.reveal_default_frag_style
  element.map(tree, "*", function(el)
    if el.attr_reveal and el.type ~= "item" then
      append_frag(el, default_style)
    end
  end)
  for _, key in ipairs(OBSOLETE) do
    if info[key] == true then
      utils.warn(
        "The "
          .. key
          .. " option of ox-reveal is obsolete and does nothing: "
          .. "give the reveal.js options in #+REVEAL_INIT_OPTIONS (width:1200, height:800, ...)"
      )
      break
    end
  end
  return tree
end

---------------------------------------------------------------------------
-- Slides
---------------------------------------------------------------------------

--- org-reveal-is-background-img
local function background_img_p(s)
  if not s then
    return false
  end
  s = s:lower() -- string-match-p under case-fold-search
  if s:match("^https?://") or s:match("^file://") then
    return true
  end
  for _, ext in ipairs({ "svg", "png", "jpg", "jpeg", "gif", "bmp" }) do
    if s:match("%." .. ext .. "$") or s:match("%." .. ext .. "[?#%s]") then
      return true
    end
  end
  return false
end

--- org-reveal-slide-section-tag: the <section> opening the slide of
--- `headline` (`for_split`: its next part after `#+REVEAL: split`).
local function slide_section_tag(headline, info, for_split)
  local p = headline.props or {}
  local id = opt("slide_id_head", "slide-")
    .. (p.CUSTOM_ID or ox.get_reference(headline, info))
    .. (for_split and "-split" or "")
  local background = p.REVEAL_BACKGROUND or info.reveal_default_slide_background
  local iframe = p.REVEAL_BACKGROUND_IFRAME
  if iframe then
    -- the slide is wrapped in a <div> that takes its background settings
    -- (the size, position and opacity fall back on the default background
    -- itself, as in ox-reveal)
    local default = info.reveal_default_slide_background
    return fmt(
      "<section %s data-background-interactive>\n<div %s>\n",
      attrs({
        { "id", id },
        { "class", p.HTML_CONTAINER_CLASS },
        { "data-transition", p.REVEAL_DATA_TRANSITION },
        { "data-state", p.REVEAL_DATA_STATE },
        { "data-background-iframe", iframe },
      }),
      'style="'
        .. (background_img_p(background) and fmt("background-image: url('%s'); ", background) or if_format(
          "background: %s; ",
          background
        ))
        .. if_format(
          "background-repeat: %s; ",
          p.REVEAL_BACKGROUND_REPEAT or info.reveal_default_slide_background_repeat
        )
        .. if_format("background-size: %s; ", p.REVEAL_BACKGROUND_SIZE or default)
        .. if_format("position: %s; ", p.REVEAL_BACKGROUND_POSITION or default)
        .. if_format("opacity: %s; ", p.REVEAL_BACKGROUND_OPACITY or default)
        .. if_format("%s;", p.REVEAL_EXTRA_ATTR)
        .. '"'
    )
  end
  return fmt(
    "<section %s%s>\n",
    attrs({
      { "id", id },
      { "class", p.HTML_CONTAINER_CLASS },
      { "data-transition", p.REVEAL_DATA_TRANSITION },
      { "data-state", p.REVEAL_DATA_STATE },
      { "data-background", background },
      { "data-background-size", p.REVEAL_BACKGROUND_SIZE or info.reveal_default_slide_background_size },
      { "data-background-position", p.REVEAL_BACKGROUND_POSITION or info.reveal_default_slide_background_position },
      { "data-background-repeat", p.REVEAL_BACKGROUND_REPEAT or info.reveal_default_slide_background_repeat },
      { "data-background-transition", p.REVEAL_BACKGROUND_TRANS or info.reveal_default_slide_background_transition },
      { "data-background-opacity", p.REVEAL_BACKGROUND_OPACITY or info.reveal_default_slide_background_opacity },
    }),
    if_format(" %s", p.REVEAL_EXTRA_ATTR)
  )
end

local function header_div(info)
  return if_format('<div class="slide-header">%s</div>\n', info.reveal_slide_header)
end

local function footer_div(info)
  return if_format('<div class="slide-footer">%s</div>\n', info.reveal_slide_footer)
end

local T = {}

--- org-reveal-headline
T.headline = function(el, contents, info)
  if el.footnote_section_p then
    return nil
  end
  if ox.low_level_p(el, info) then
    return H.headline(el, contents, info)
  end
  local level = ox.get_relative_level(el, info)
  local hl = hlevel(info)
  local iframe = el.props and el.props.REVEAL_BACKGROUND_IFRAME
  local out = {}
  if level ~= 1 or not ox.first_sibling_p(el, info) then
    -- close the previous slide, and its vertical group
    out[#out + 1] = footer_div(info) .. "</section>\n" .. (level <= hl and "</section>\n" or "")
  end
  if level <= hl then
    -- the <section> grouping the vertical slides that follow
    local a = attrs({ { "data-transition", el.props and el.props.REVEAL_DATA_TRANSITION } })
    out[#out + 1] = a == "" and "<section>\n" or fmt("<section %s>\n", a)
  end
  out[#out + 1] = slide_section_tag(el, info, false)
  out[#out + 1] = header_div(info)
  -- the headline as ox-html writes it, without its container <div>
  local h = H.headline(el, contents, info) or ""
  out[#out + 1] = h:sub(1, 4) == "<div" and (h:match("^<[^<]*(<.*)<[^<]*$") or "") or h
  if level == 1 and ox.last_sibling_p(el, info) then
    -- the last slide: close everything
    out[#out + 1] = footer_div(info) .. (iframe and "</div>" or "") .. "</section>\n</section>\n"
  elseif iframe then
    out[#out + 1] = "</div>"
  end
  return table.concat(out)
end

--- org-reveal-section: the contents, without ox-html's <div>.
T.section = function(_, contents)
  return contents
end

--- "#/slide-" links: reveal.js addresses a slide by the id of its section.
local function slide_links(s)
  return (s:gsub('<a href="#', '<a href="#/slide-'))
end

--- data-background attributes of the title or TOC slide (`kind`).
local function slide_background(kind, info)
  local out = {}
  for _, name in ipairs({ "", "-size", "-position", "-repeat", "-transition", "-opacity" }) do
    local v = info["reveal_" .. kind .. "_slide_background" .. name:gsub("%-", "_")]
    out[#out + 1] = if_format(" data-background" .. name .. '="%s"', v)
  end
  return table.concat(out)
end

--- org-reveal-toc
local function toc(depth, info)
  local s = html.toc(depth, info)
  if not s then
    return ""
  end
  return '<section id="sec-table-of-contents"'
    .. slide_background("toc", info)
    .. ">"
    .. (info.reveal_slide_global_header and header_div(info) or "")
    .. slide_links(s)
    .. (info.reveal_slide_global_footer and footer_div(info) or "")
    .. "</section>\n"
end

--- org-reveal-inner-template
T.inner_template = function(contents, info)
  local depth = info.with_toc
  if depth and not info.reveal_subtree then
    return toc(type(depth) == "number" and depth or nil, info) .. contents
  end
  return contents
end

--- org-reveal-parse-token: `#+REVEAL: split` closes the slide and opens
--- another with the same settings; `split:t` repeats the title on it.
local function parse_token(keyword, info, key, value)
  if key ~= "split" then
    return ""
  end
  local headline = element.lineage(keyword, "headline")
  if not headline then
    return ""
  end
  local out = "</section>\n" .. slide_section_tag(headline, info, true)
  if value ~= "t" then
    return out
  end
  local level = ox.get_relative_level(headline, info) + info.html_toplevel_hlevel - 1
  local number = ""
  if ox.numbered_headline_p(headline, info) then
    number = fmt(
      '<span class="section-number-%d">%s</span> ',
      level,
      table.concat(vim.tbl_map(tostring, ox.get_headline_number(headline, info) or {}), ".")
    )
  end
  return out .. fmt("\n<h%d>%s</h%d>", level, number .. ox.data(headline.title, info), level)
end

--- org-reveal-keyword
T.keyword = function(el, _, info)
  local key, value = el.key, el.value
  if key == "REVEAL" then
    local out = {}
    for token in value:gmatch("%S+") do
      local parts = vim.split(token, ":", { plain = true })
      out[#out + 1] = parse_token(el, info, parts[1], parts[2])
    end
    return table.concat(out)
  elseif key == "REVEAL_HTML" or key == "HTML" then
    return value
  end
end

---------------------------------------------------------------------------
-- Lists, blocks
---------------------------------------------------------------------------

--- org-reveal-format-list-item: ox-html's, with the item's own attributes
--- (a fragment class) in place of its checkbox class.
T.item = function(el, contents, info)
  local ltype = el.parent.list_type
  local a = ox.read_attribute("attr_html", el)
  local checkbox = el.checkbox
  local attr = #a._keys > 0 and (" " .. attribute_string(a)) or (checkbox and fmt(' class="%s"', checkbox) or "")
  local box = checkbox
      and ((shared.CHECKBOXES[info.html_checkbox_type] or shared.CHECKBOXES.ascii)[checkbox] or "") .. " "
    or ""
  local term = (el.tag and ox.data(el.tag, info)) or el.counter
  local body = contents and trim(contents) or ""
  if ltype == "descriptive" then
    return fmt("<dt%s>%s</dt><dd%s>%s</dd>", attr, box .. (term or "(no term)"), attr, body)
  end
  local extra = term and fmt(ltype == "ordered" and ' value="%s"' or ' id="%s"', term) or ""
  return fmt("<li%s%s>%s</li>", attr, extra, box .. body)
end

--- org-reveal-plain-list: the list with its #+ATTR_HTML attributes only.
T["plain-list"] = function(el, contents)
  local tag = ({ ordered = "ol", unordered = "ul", descriptive = "dl" })[el.list_type]
  local a = attribute_string(ox.read_attribute("attr_html", el))
  return fmt("<%s%s>\n%s\n</%s>", tag, a ~= "" and (" " .. a) or "", contents or "", tag)
end

--- org-reveal-quote-block
T["quote-block"] = function(el, contents, info)
  return fmt("<blockquote %s>\n%s</blockquote>", frag_class(el, info) or "", contents or "")
end

--- org-reveal-special-block: a NOTES block is the speaker notes of its slide.
T["special-block"] = function(el, contents, info)
  if (el.block_type or ""):upper() ~= "NOTES" then
    return H["special-block"](el, contents, info)
  end
  if opt("ignore_speaker_notes", false) then
    return ""
  end
  return fmt('<aside class="notes">\n%s\n</aside>\n', contents or "")
end

--- org-reveal-latex-environment
T["latex-environment"] = function(el, contents, info)
  info.reveal_mathjax = true
  local a = attribute_string(ox.read_attribute("attr_html", el))
  return fmt("<div%s>\n%s\n</div>\n", a ~= "" and (" " .. a) or "", H["latex-environment"](el, contents, info) or "")
end

T["latex-fragment"] = function(el, contents, info)
  info.reveal_mathjax = true
  return H["latex-fragment"](el, contents, info)
end

local KLIPSE_LANGS = { "javascript", "js", "ruby", "scheme", "clojure", "php", "html" }
local KLIPSE_SELECTORS = {
  js = "selector_eval_js",
  javascript = "selector_eval_js",
  clojure = "selector",
  python = "selector_eval_python_client",
  scheme = "selector_eval_scheme",
  ruby = "selector_eval_ruby",
  html = "selector_eval_html",
}

--- The code of a source block for highlight.js: plain text, the line
--- numbers of `-n` written before each line (tags would show as code).
local function plain_code(el, info)
  local code = ox.unravel_code(el)
  local num_start = ox.get_loc(el, info)
  local num_fmt = num_start and ("%" .. #tostring(#vim.split(code, "\n", { plain = true }) + num_start) .. "d: ")
  return ox.format_code(encode(code), function(loc, num)
    return (num_start and fmt(num_fmt, num) or "") .. loc
  end, num_start)
end

--- org-reveal-src-block
T["src-block"] = function(el, contents, info)
  if ox.read_attribute("attr_html", el, "textarea") then
    return H["src-block"](el, contents, info)
  end
  local highlight = using_highlight(info)
  local lang = el.language
  local code = highlight and plain_code(el, info) or html.format_code_of(el, info)
  local code_attribs = ox.read_attribute("attr_reveal", el, "code_attribs") or ""
  local data_id = if_format(' data-id="%s"', ox.read_attribute("attr_reveal", el, "data_id"))
  local label = if_format('id="%s"', el.name)
  local frag = frag_class(el, info)
  if not lang then
    return fmt("<pre %s>\n%s</pre>", (frag or ' class="example"') .. " " .. label, code)
  end
  if opt("klipsify_src", false) and vim.tbl_contains(KLIPSE_LANGS, lang) then
    -- an HTML block is escaped twice: once for the srcdoc attribute, once
    -- for the <code> inside it
    local body = (lang == "html" and encode(encode(ox.unravel_code(el))) .. "\n" or code):gsub("'", "&#39;")
    return '<iframe style="background-color:white;" height="500px" width= "100%" srcdoc=\'<html><body><pre><code '
      .. (lang == "html" and 'data-editor-type="html"  ' or "")
      .. 'class="klipse" '
      .. code_attribs
      .. ">\n"
      .. body
      .. '\n</code></pre>\n<link rel= "stylesheet" type= "text/css" href="'
      .. opt("klipse_css", "")
      .. '">\n<style>\n.CodeMirror { font-size: 2em; }\n</style>\n<script>\nwindow.klipse_settings = { '
      .. (KLIPSE_SELECTORS[lang] or "")
      .. ': ".klipse" };\n</script>\n<script src= "'
      .. opt("klipse_js", "")
      .. "\"></script></body></html>\n'>\n</iframe>"
  end
  local caption = ox.get_caption(el)
  local pre
  if highlight then
    pre = fmt(
      '\n<pre %s><code class="%s" %s>%s</code></pre>',
      table.concat({ frag or "", label, data_id }, " "),
      lang,
      code_attribs,
      code
    )
  else
    pre = fmt(
      "\n<pre %s><code trim>%s</code></pre>",
      table.concat({ frag or fmt(' class="src src-%s"', lang), label, data_id, code_attribs }, " "),
      code
    )
  end
  return fmt(
    '<div class="org-src-container">\n%s%s\n</div>',
    caption and fmt('<label class="org-src-name">%s</label>', ox.data(caption, info)) or "",
    pre
  )
end

---------------------------------------------------------------------------
-- Links, embedded images
---------------------------------------------------------------------------

--- org-reveal-embedded-svg: the <svg> element of an SVG file.
local function embedded_svg(source)
  local _, a = source:find("<%s*svg%s")
  local _, b = source:find("<%s*/svg%s*>", a or 1)
  if not a or not b then
    return nil
  end
  return "<svg " .. source:sub(a + 1, b)
end

--- org-reveal--format-image-data-uri: the image of `link` as a data: URI
--- (an SVG as its markup), with the #+ATTR_HTML of its paragraph.
local function image_data_uri(link, path, source, info)
  local ext = vim.fn.fnamemodify(path, ":e"):lower()
  if ext == "svg" then
    return embedded_svg(source)
  end
  local a = { _keys = { "src" }, src = "data:image/" .. ext .. ";base64," .. vim.base64.encode(source) }
  local parent = element.parent_element(link)
  local target = link
  if link.parent and link.parent.type == "link" and html.inline_image_p(link, info) then
    target = link.parent
  end
  local first = parent and element.map(parent.contents, "link", function(x)
    return x
  end, { first_match = true })
  if first == target then
    local own = ox.read_attribute("attr_html", parent)
    for _, k in ipairs(own._keys) do
      if a[k] == nil then
        a._keys[#a._keys + 1] = k
        a[k] = own[k]
      end
    end
  end
  return html.close_tag("img", attribute_string(a), info)
end

--- org-reveal-link: ox-html's, with links to headlines as slide links; in
--- a single file presentation an image file is embedded.
T.link = function(el, desc, info)
  local embed = info.reveal_single_file
    and info.html_inline_images
    and el.link_type == "file"
    and ox.inline_image_p(el, info.html_inline_image_rules, true)
  if embed then
    local path = local_file(el.path, info)
    local source = read_file(path)
    local image = source and image_data_uri(el, path, source, info)
    if not image then
      error("Cannot embed image " .. el.path, 0)
    end
    return image
  end
  local out = H.link(el, desc, info)
  return out and slide_links(out)
end

---------------------------------------------------------------------------
-- Template
---------------------------------------------------------------------------

--- org-reveal--css-label
local function css_label(single, file, id, info)
  if not nw(file) then
    return ""
  end
  if single then
    local source = read_file(local_file(file, info))
    if not source then
      error("Cannot read " .. file, 0)
    end
    return '<style type="text/css">\n' .. source .. "\n</style>\n"
  end
  return '<link rel="stylesheet" href="' .. file .. '"' .. if_format(' id="%s"', id) .. "/>\n"
end

--- org-reveal-stylesheets
local function stylesheets(info)
  local root = root_path(info)
  local version = js_version(info)
  local single = info.reveal_single_file
  local theme = info.reveal_theme
  local theme_css = theme
  if not (theme:match("^https?://") or theme:match("^file://")) then
    theme_css = choose_path(root, version, "dist/theme/" .. theme .. ".css", "css/theme/" .. theme .. ".css", info)
  end
  local sheets = {
    css_label(single, choose_path(root, version, "dist/reveal.css", "css/reveal.css", info), nil, info),
    css_label(single, theme_css, "theme", info),
  }
  for _, extra in ipairs(vim.split(info.reveal_extra_css or "", "\n", { plain = true })) do
    sheets[#sheets + 1] = css_label(single, extra, nil, info)
  end
  local out = '<style type="text/css">\n.underline { text-decoration: underline; }\n</style>\n'
    .. table.concat(sheets, "\n")
  if using_highlight(info) then
    out = out
      .. fmt(
        '<link rel="stylesheet" href="%s"/>',
        (info.reveal_highlight_css:gsub("%%r", utils.gsub_escape((root:gsub("/$", "")))))
      )
  end
  if single or version == 4 then
    return out
  end
  return out
    .. fmt(
      [[

<!-- If the query includes 'print-pdf', include the PDF print sheet -->
<script>
    if( window.location.search.match( /print-pdf/gi ) ) {
        var link = document.createElement( 'link' );
        link.rel = 'stylesheet';
        link.type = 'text/css';
        link.href = '%scss/print/pdf.css';
        document.getElementsByTagName( 'head' )[0].appendChild( link );
    }
</script>
]],
      root
    )
end

--- org-reveal--script-tag-by-file-name
local function script_tag(file, single, info)
  if not single then
    return fmt('<script src="%s"></script>\n', file)
  end
  local source = read_file(local_file(file, info))
  if not source then
    error("Cannot generate single file presentation due to " .. strip_file_url(file) .. " is not readable", 0)
  end
  return "<script>\n" .. source .. "\n</script>\n"
end

--- org-reveal--script-tags-by-auto-file-names: `files` is a name or a
--- (nested) list of names.
local function script_tags(files, single, info)
  if type(files) == "string" then
    return script_tag(files, single, info)
  end
  local out = {}
  for _, f in ipairs(files or {}) do
    out[#out + 1] = script_tags(f, single, info)
  end
  return table.concat(out)
end

local LEGACY_PLUGINS = {
  classList = " { src: '%slib/js/classList.js', condition: function() { return !document.body.classList; } }",
  markdown = " { src: '%splugin/markdown/marked.js', condition: function() { return !!document.querySelector( '[data-markdown]' ); } },\n"
    .. " { src: '%splugin/markdown/markdown.js', condition: function() { return !!document.querySelector( '[data-markdown]' ); } }",
  highlight = " { src: '%splugin/highlight/highlight.js', async: true, callback: function() { hljs.initHighlightingOnLoad(); } }",
  zoom = " { src: '%splugin/zoom-js/zoom.js', async: true, condition: function() { return !!document.body.classList; } }",
  notes = " { src: '%splugin/notes/notes.js', async: true, condition: function() { return !!document.body.classList; } }",
  search = " { src: '%splugin/search/search.js', async: true, condition: function() { return !!document.body.classList; } }",
  remotes = " { src: '%splugin/remotes/remotes.js', async: true, condition: function() { return !!document.body.classList; } }",
}

--- org-reveal--legacy-dependency: the `dependencies` of reveal.js 3.
local function legacy_dependency(root, list, info)
  local codes = {}
  local extra_js = info.reveal_extra_js or ""
  if extra_js ~= "" then
    codes[#codes + 1] = extra_js
  end
  for _, p in ipairs(external_plugins()) do
    codes[#codes + 1] = replace_first_s(type(p[2]) == "table" and table.concat(p[2], ",\n") or p[2], root)
  end
  if info.reveal_external_plugins then
    codes[#codes + 1] = replace_first_s(info.reveal_external_plugins, root)
  end
  for _, p in ipairs(list) do
    if p == "multiplex" then
      -- the presenter's file loads master.js, the audience's client.js
      local js = info.reveal_client_multiplex and "client.js" or "master.js"
      info.reveal_client_multiplex = true
      codes[#codes + 1] = fmt(" { src: '%s', async: true },\n", info.reveal_multiplex_socketio_url)
        .. fmt(" { src: '%splugin/multiplex/%s', async: true }", root, js)
    else
      codes[#codes + 1] = ((LEGACY_PLUGINS[p] or ""):gsub("%%s", utils.gsub_escape(root)))
    end
  end
  return "\n// Optional libraries used to extend on reveal.js\ndependencies: [\n" .. table.concat(codes, ",\n") .. "]\n"
end

local V4_NAMES = {
  highlight = "RevealHighlight",
  markdown = "RevealMarkdown",
  search = "RevealSearch",
  notes = "RevealNotes",
  math = "RevealMath",
  zoom = "RevealZoom",
}
local V4_PLUGINS = {
  RevealHighlight = "%splugin/highlight/highlight.js",
  RevealMarkdown = "%splugin/markdown/markdown.js",
  RevealSearch = "%splugin/search/search.js",
  RevealNotes = "%splugin/notes/notes.js",
  RevealMath = "%splugin/math/math.js",
  RevealZoom = "%splugin/zoom/zoom.js",
}

--- The scripts of #+REVEAL_EXTERNAL_PLUGINS for reveal.js 4, by plugin:
--- `(Name . "url")` or `(Name "url" "url")`, any number of them.
local function local_plugins(info)
  local out = {}
  local s = info.reveal_external_plugins or ""
  local pos = s:find("(", 1, true)
  while pos do
    local list, nxt = ox.read_sexp(s, pos)
    if type(list) == "table" and list[1] and out[list[1]] == nil then
      out[list[1]] = vim.tbl_filter(function(x)
        return x ~= "."
      end, vim.list_slice(list, 2))
    end
    pos = s:find("(", nxt, true)
  end
  return out
end

--- org-reveal-plugin-scripts-4: the <script> tags of the plugins and the
--- `plugins: [...]` statement of Reveal.initialize, or nil.
---@return string|nil tags, string|nil statement
local function plugin_scripts_4(list, info, single)
  local available = vim.tbl_extend("keep", {}, V4_PLUGINS, opt("external_plugins", {}), local_plugins(info))
  local root = root_path(info)
  local tags, names = {}, {}
  local function add(files)
    if type(files) == "table" then
      vim.iter(files):each(add)
    else
      tags[#tags + 1] = script_tag(replace_first_s(files, root), single, info)
    end
  end
  for _, p in ipairs(list) do
    p = V4_NAMES[p] or p
    if available[p] then
      add(available[p])
    end
    -- the multiplex plugin is no longer part of reveal.js
    if p ~= "multiplex" then
      names[#names + 1] = p
    end
  end
  if #tags == 0 then
    return nil, nil
  end
  return table.concat(tags), fmt("plugins: [%s]", table.concat(names, ", "))
end

--- org-reveal-scripts
local function scripts(info)
  local root = root_path(info)
  local version = js_version(info)
  local single = info.reveal_single_file
  local list = plugins(info)
  local plugin_tags, plugin_statement
  if version == 4 then
    plugin_tags, plugin_statement = plugin_scripts_4(list, info, single)
  end
  local multiplex
  local id = info.reveal_multiplex_id or ""
  if id ~= "" then
    local url = info.reveal_multiplex_url
    local client = info.reveal_client_multiplex
    info.reveal_client_multiplex = true
    multiplex = fmt(
      "multiplex: {\n    secret: %s, // null if client\n    id: '%s', // id, obtained from socket.io server\n"
        .. "    url: '%s' // Location of socket.io server\n},\n",
      client and "null" or fmt("'%s'", info.reveal_multiplex_secret),
      id,
      url
    ) .. fmt(
      "dependencies: [ { src: '%s/socket.io/socket.io.js', async: true }, { src: '%s/%s', async: true } ]",
      url,
      url,
      client and "client.js" or "master.js"
    )
  end
  local statements = vim.tbl_filter(nw, {
    plugin_statement or "",
    info.reveal_init_options or "",
    multiplex or "",
    replace_first_s(info.reveal_extra_initial_js or "", root),
    (single or version == 4) and "" or legacy_dependency(root, list, info),
  })
  return script_tag(choose_path(strip_file_url(root), version, "dist/reveal.js", "js/reveal.js", info), single, info)
    .. if_format("%s\n", plugin_tags)
    .. script_tags(info.reveal_extra_script_before_src, single, info)
    .. fmt(
      "\n<script>\n// Full list of configuration options available here:\n"
        .. "// https://github.com/hakimel/reveal.js#configuration\nReveal.initialize({\n%s\n});\n%s\n</script>\n",
      table.concat(statements, ",\n"),
      info.reveal_extra_script or ""
    )
    .. script_tags(info.reveal_extra_script_src, single, info)
end

--- org-reveal--build-pre/postamble: `kind` is preamble, head_preamble,
--- postamble, prologue or epilogue; a string takes ox-html's `%t`, `%a`,
--- ... and a function is called with `info`.
local function pre_postamble(kind, info)
  local section = info["reveal_" .. kind]
  if not section then
    return ""
  end
  local s = type(section) == "function" and section(info) or html.format_spec_apply(section, html.format_spec(info))
  return nw(s) and ox.normalize_string(s) or ""
end

--- org-reveal--auto-title-slide-template
local function auto_title_slide(info)
  local spec = html.format_spec(info)
  local out = {}
  if info.with_title and nw(spec.t) then
    out[#out + 1] = '<h1 class="title">' .. spec.t .. "</h1>" .. fmt('<p class="subtitle">%s</p>\n', spec.s)
  end
  for _, part in ipairs({ { "author", spec.a }, { "email", spec.e }, { "date", spec.d } }) do
    if info["with_" .. part[1]] and nw(part[2]) then
      out[#out + 1] = fmt('<h2 class="%s">%s</h2>', part[1], part[2])
    end
  end
  if info.time_stamp_file then
    out[#out + 1] = '<p class="date">'
      .. shared.translate("Created", info)
      .. ": "
      .. ox.format_time(info.html_metadata_timestamp_format)
      .. "</p>"
  end
  return table.concat(out)
end

local function title_slide(info)
  local title = info.reveal_title_slide
  if not title or info.reveal_subtree then
    return ""
  end
  return '<section id="sec-title-slide"'
    .. slide_background("title", info)
    .. if_format(' data-state="%s"', info.reveal_title_slide_state)
    .. ">"
    .. (info.reveal_slide_global_header and header_div(info) or "")
    -- neither a string nor auto (reveal_title_slide:t): an empty slide
    .. (title == "auto" and auto_title_slide(info) or type(title) == "string" and html.format_spec_apply(
      title,
      html.format_spec(info)
    ) or "")
    .. "\n"
    .. (info.reveal_slide_global_footer and footer_div(info) or "")
    .. "</section>\n"
end

--- org-reveal-template
T.template = function(contents, info)
  return table.concat({
    fmt("<!DOCTYPE html>\n<html%s>\n<head>\n", if_format(' lang="%s"', info.language)),
    '<meta charset="utf-8"/>\n',
    fmt("<title>%s</title>\n", ox.data(info.title, info)),
    fmt('<meta name="author" content="%s"/>\n', ox.data(info.author, info)),
    fmt('<meta name="description" content="%s"/>\n', ox.data(info.description, info)),
    fmt('<meta name="keywords" content="%s"/>\n', ox.data(info.keywords_meta, info)),
    stylesheets(info),
    if_format('<script type="text/javascript" src="%s"></script>\n', info.reveal_mathjax and info.reveal_mathjax_url),
    pre_postamble("head_preamble", info),
    ox.normalize_string(info.html_head or "") or "",
    ox.normalize_string(info.html_head_extra or "") or "",
    "</head>\n<body>\n",
    pre_postamble("preamble", info),
    '<div class="reveal">\n',
    pre_postamble("prologue", info),
    '<div class="slides">\n',
    title_slide(info),
    contents,
    "</div>\n",
    pre_postamble("epilogue", info),
    "</div>\n",
    pre_postamble("postamble", info),
    scripts(info),
    "</body>\n</html>\n",
  })
end

M.transcoders = T

---------------------------------------------------------------------------
-- Back-end
---------------------------------------------------------------------------

function M.options()
  local out = {
    { "reveal_root", "REVEAL_ROOT", nil, opt("root", "./reveal.js"), "t" },
    { "reveal_theme", "REVEAL_THEME", nil, opt("theme", "moon"), "t" },
    { "reveal_extra_css", "REVEAL_EXTRA_CSS", nil, opt("extra_css", ""), "newline" },
    { "reveal_extra_js", "REVEAL_EXTRA_JS", nil, opt("extra_js", "") },
    { "reveal_extra_initial_js", "REVEAL_EXTRA_INITIAL_JS", nil, opt("extra_initial_js", ""), "newline" },
    { "reveal_hlevel", "REVEAL_HLEVEL", nil, nil, "t" },
    { "reveal_title_slide", "REVEAL_TITLE_SLIDE", "reveal_title_slide", opt("title_slide", "auto"), "newline" },
    { "reveal_slide_global_header", nil, "reveal_global_header", opt("global_header", false) },
    { "reveal_slide_global_footer", nil, "reveal_global_footer", opt("global_footer", false) },
    { "reveal_title_slide_state", "REVEAL_TITLE_SLIDE_STATE", nil, nil, "t" },
    { "reveal_mathjax_url", "REVEAL_MATHJAX_URL", nil, opt("mathjax_url", MATHJAX_URL), "t" },
    { "reveal_preamble", "REVEAL_PREAMBLE", nil, opt_string("preamble"), "t" },
    { "reveal_head_preamble", "REVEAL_HEAD_PREAMBLE", nil, opt_string("head_preamble"), "newline" },
    { "reveal_postamble", "REVEAL_POSTAMBLE", nil, opt_string("postamble"), "t" },
    { "reveal_prologue", "REVEAL_PROLOGUE", nil, opt_string("prologue"), "t" },
    { "reveal_epilogue", "REVEAL_EPILOGUE", nil, opt_string("epilogue"), "t" },
    { "reveal_multiplex_id", "REVEAL_MULTIPLEX_ID", nil, opt("multiplex_id", "") },
    { "reveal_multiplex_secret", "REVEAL_MULTIPLEX_SECRET", nil, opt("multiplex_secret", "") },
    { "reveal_multiplex_url", "REVEAL_MULTIPLEX_URL", nil, opt("multiplex_url", "") },
    { "reveal_multiplex_socketio_url", "REVEAL_MULTIPLEX_SOCKETIO_URL", nil, opt("multiplex_socketio_url", "") },
    { "reveal_slide_header", "REVEAL_SLIDE_HEADER", nil, opt_string("slide_header"), "t" },
    { "reveal_slide_footer", "REVEAL_SLIDE_FOOTER", nil, opt_string("slide_footer"), "t" },
    { "reveal_plugins", "REVEAL_PLUGINS", nil, nil, "t" },
    { "reveal_external_plugins", "REVEAL_EXTERNAL_PLUGINS", nil, nil, "space" },
    { "reveal_default_frag_style", "REVEAL_DEFAULT_FRAG_STYLE", nil, opt_string("default_frag_style"), "t" },
    { "reveal_single_file", nil, "reveal_single_file", opt("single_file", false) },
    { "reveal_extra_script", "REVEAL_EXTRA_SCRIPT", nil, opt_string("extra_script"), "space" },
    { "reveal_extra_script_src", "REVEAL_EXTRA_SCRIPT_SRC", nil, opt("extra_script_src", {}), "split" },
    {
      "reveal_extra_script_before_src",
      "REVEAL_EXTRA_SCRIPT_BEFORE_SRC",
      nil,
      opt("extra_script_before_src", {}),
      "split",
    },
    { "reveal_init_options", "REVEAL_INIT_OPTIONS", nil, opt("init_options", ""), "newline" },
    { "reveal_highlight_css", "REVEAL_HIGHLIGHT_CSS", nil, opt("highlight_css", "%r/plugin/highlight/zenburn.css") },
    { "reveal_reveal_js_version", "REVEAL_REVEAL_JS_VERSION", nil, nil, "t" },
    -- obsolete in ox-reveal: read, reported and otherwise ignored
    { "reveal_control", nil, "reveal_control" },
    { "reveal_progress", nil, "reveal_progress" },
    { "reveal_history", nil, "reveal_history" },
    { "reveal_center", nil, "reveal_center" },
    { "reveal_rolling_links", nil, "reveal_rolling_links" },
    { "reveal_slide_number", nil, "reveal_slide_number" },
    { "reveal_keyboard", nil, "reveal_keyboard" },
    { "reveal_overview", nil, "reveal_overview" },
    { "reveal_width", nil, "reveal_width" },
    { "reveal_height", nil, "reveal_height" },
    { "reveal_margin", "REVEAL_MARGIN", nil, nil, "t" },
    { "reveal_min_scale", "REVEAL_MIN_SCALE", nil, nil, "t" },
    { "reveal_max_scale", "REVEAL_MAX_SCALE", nil, nil, "t" },
    { "reveal_trans", "REVEAL_TRANS", nil, nil, "t" },
    { "reveal_speed", "REVEAL_SPEED", nil, nil, "t" },
  }
  for _, kind in ipairs({ "title", "toc", "default" }) do
    for _, name in ipairs({ "", "_size", "_position", "_repeat", "_transition", "_opacity" }) do
      local key = "reveal_" .. kind .. "_slide_background" .. name
      out[#out + 1] = { key, key:upper(), nil, nil, "t" }
    end
  end
  return out
end

--- org-reveal-manual-toc: insert a list of links to every headline of the
--- buffer at the cursor.
function M.manual_toc()
  local lines = {}
  for _, h in ipairs(require("org.files").get_buffer(0).headlines) do
    lines[#lines + 1] = string.rep(" ", 2 * h.level) .. "- [[" .. h.title .. "][" .. h.title .. "]]"
  end
  if #lines == 0 then
    return false
  end
  vim.api.nvim_put(lines, "c", false, true)
end

M.backend = ox.define_backend("reveal", {
  parent = "html",
  transcoders = T,
  options = M.options,
  filters = {
    options = {
      -- org-reveal-export-to-html: a :noexport_reveal: tree is left out
      function(info)
        info.exclude_tags = vim.list_extend({ "noexport_reveal" }, info.exclude_tags or {})
        return info
      end,
    },
    ["parse-tree"] = { filter_parse_tree },
  },
})

return M

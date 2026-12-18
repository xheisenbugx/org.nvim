-- Visibility cycling and folds (feature map:
-- .claude/skills/verify-org/features/folding.md).
local outline = {
  "* Projects",
  "** Garden",
  "Plant the bulbs.",
  "** Kitchen",
  "Fix the tap.",
  "* Errands",
  "Post office.",
}

return {
  {
    name = "Tab cycles a subtree: folded, children, subtree",
    files = { ["outline.org"] = outline },
    open = "outline.org",
    setup = { startup_folded = "overview" },
    steps = {
      { expect = { screen = { "* Projects", "* Errands" }, no_screen = "** Garden" } },
      { key = "{{org.cycle}}", expect = { screen = { "** Garden", "** Kitchen" }, no_screen = "Plant the bulbs." } },
      {
        key = "{{org.cycle}}",
        expect = { screen = { "Plant the bulbs.", "Fix the tap." }, no_screen = "Post office." },
      },
      { key = "{{org.cycle}}", expect = { no_screen = "** Garden" } },
    },
  },
  {
    name = "S-Tab cycles the whole buffer: overview, contents, show all",
    files = { ["outline.org"] = outline },
    open = "outline.org",
    setup = { startup_folded = "showeverything" },
    steps = {
      { expect = { screen = { "Plant the bulbs.", "Post office." } } },
      { key = "{{org.global_cycle}}", expect = { screen = "* Errands", no_screen = { "** Garden", "Post office." } } },
      {
        key = "{{org.global_cycle}}",
        expect = { screen = { "** Garden", "** Kitchen" }, no_screen = "Plant the bulbs." },
      },
      { key = "{{org.global_cycle}}", expect = { screen = { "Plant the bulbs.", "Post office." } } },
    },
  },
  {
    name = "a heading inserted in a folded tree folds with it",
    files = { ["outline.org"] = outline },
    open = "outline.org",
    setup = { startup_folded = "overview" },
    steps = {
      { at = "* Errands" },
      { key = "{{org.insert_heading}}", expect = { mode = "i", line = "^%* $" } },
      { type = "Chores" },
      { key = "<Esc>", expect = { screen = { "* Projects", "* Errands", "* Chores" }, no_screen = "** Garden" } },
    },
  },
  {
    name = "typing at the start of the line below a folded drawer",
    files = { ["drawer.org"] = { "* TODO Task", ":PROPERTIES:", ":ID: 1", ":END:", "- first" } },
    open = "drawer.org",
    setup = { startup_folded = "showall" },
    steps = {
      { at = "- first", expect = { screen = { ":PROPERTIES:", "- first" }, no_screen = ":ID: 1" } },
      { key = "i", expect = { mode = "i" } },
      { type = "X" },
      {
        key = "<Esc>",
        expect = {
          line = "^X%- first$",
          screen = "X- first",
          no_screen = { ":ID: 1", "invisible region" },
        },
      },
    },
  },
  {
    name = "C-RET in Insert mode leaves the next folded heading folded",
    files = { ["outline.org"] = outline },
    open = "outline.org",
    setup = { startup_folded = "overview" },
    steps = {
      { at = "* Projects" },
      { key = "A<C-CR>", expect = { mode = "i", line = "^%* $" } },
      { type = "Chores" },
      {
        key = "<Esc>",
        expect = { screen = { "* Projects", "* Chores", "* Errands" }, no_screen = "Post office." },
      },
    },
  },
  {
    name = "a list item's first sub-item stays visible in a fully shown file",
    files = { ["items.org"] = { "* Day", "- first", "- second", "- third" } },
    open = "items.org",
    setup = { startup_folded = "showeverything" },
    steps = {
      { at = "- first" },
      { key = "{{org.insert_subheading}}", expect = { mode = "i" } },
      { type = "new" },
      {
        key = "<Esc>",
        expect = { line = "^  %- new$", screen = { "- first", "  - new", "- second" }, no_screen = "invisible region" },
      },
      { at = "- third" },
      { key = "<M-Right>", expect = { screen = { "  - new", "- second", "  - third" } } },
    },
  },
  {
    name = "a list with no heading above it takes a new sub-item's text",
    files = { ["plain.org"] = { "- first", "- second", "- third" } },
    open = "plain.org",
    setup = { startup_folded = "showeverything" },
    steps = {
      { at = "- first" },
      { key = "{{org.insert_subheading}}", expect = { mode = "i" } },
      { type = "new" },
      {
        key = "<Esc>",
        expect = { line = "^  %- new$", screen = { "- first", "  - new", "- second" }, no_screen = "invisible region" },
      },
    },
  },
  {
    name = "a block inserted below a heading stays visible in a fully shown file",
    files = { ["block.org"] = { "* Heading 1", "", "* Heading 2" } },
    open = "block.org",
    setup = { startup_folded = "showeverything" },
    steps = {
      { cmd = "2" },
      { key = "{{org.insert_structure_template}}s", expect = { mode = "i", line = "^#%+begin_src $" } },
      { type = "lua" },
      {
        key = "<Esc>",
        expect = {
          line = "^#%+begin_src lua$",
          screen = { "* Heading 1", "#+begin_src lua", "#+end_src", "* Heading 2" },
          no_screen = "invisible region",
        },
      },
    },
  },
  {
    name = "a block expanded with <e keeps a new heading open",
    files = { ["tempo.org"] = { "" } },
    open = "tempo.org",
    setup = { startup_folded = "showeverything", tempo = true },
    steps = {
      { key = "i" },
      { type = "* Heading 1" },
      { key = "<CR>" },
      { type = "<e" },
      { key = "<Tab>", expect = { mode = "i", line = "^$" } },
      { type = "text" },
      {
        key = "<Esc>",
        expect = {
          screen = { "* Heading 1", "#+begin_example", "text", "#+end_example" },
          no_screen = "invisible region",
        },
      },
    },
  },
}

---@mod org.actions Action registry
---
--- Every user-facing operation has a name. Mappings (`mappings.org.<name>`)
--- and `:Org <name>` resolve through this table. Each entry points at a
--- module function that is called with no arguments and operates at the
--- cursor. Returning `false` means "not applicable here": key mappings then
--- fall back to the key's default behaviour.

local M = {}

---@class org.Action
---@field [1] string module
---@field [2] string function name
---@field desc string
---@field modes? string[] default { "n" }
---@field global? boolean available outside org buffers
---@field sync? boolean call synchronously (no coroutine) - for text objects / expr
---@field toggle? boolean the function returns the new on/off state, so `false` (toggled off) is still handled
---@field repeatable? boolean an edit that `.` repeats when it ran from a Normal-mode key (see `repeatable` below)
---@field group? string section title in `g?` (set by `group`)

M.list = {}

--- Section titles in the order `g?` lists them; each action's `group`
--- is one of these.
---@type string[]
M.groups = {}

---@param title string
---@param actions table<string, org.Action>
local function group(title, actions)
  M.groups[#M.groups + 1] = title
  for name, a in pairs(actions) do
    a.group = title
    M.list[name] = a
  end
end

group("Anywhere", {
  agenda = { "org.agenda", "prompt", desc = "Agenda dispatcher", global = true },
  capture = {
    "org.capture",
    "prompt",
    desc = "Capture (count: 4 go to target, 16 last stored, 1 ask date)",
    global = true,
    -- org-capture: the active region is %i
    modes = { "n", "x" },
  },
  capture_here = {
    "org.capture",
    "prompt_here",
    desc = "Capture at the cursor (C-0 C-c c)",
    global = true,
    modes = { "n", "x" },
  },
  capture_goto_target = { "org.capture", "goto_target", desc = "Go to a capture template's target", global = true },
  capture_goto_last = { "org.capture", "goto_last_stored", desc = "Go to the last captured entry", global = true },
  capture_string = { "org.capture", "capture_string", desc = "Capture a string typed at a prompt", global = true },
  protocol_create = { "org.protocol", "create", desc = "Create an org-protocol project", global = true },
  protocol_create_for_org = {
    "org.protocol",
    "create_for_org",
    desc = "Create an org-protocol project for this file's publishing project",
  },
  bookmark_jump = { "org.bookmarks", "jump", desc = "Jump to a capture / refile bookmark", global = true },
  store_link = {
    "org.links",
    "store_link",
    desc = "Store link to current location",
    global = true,
    modes = { "n", "x" },
  },
  goto_heading = { "org.agenda.search", "goto_heading", desc = "Go to heading in agenda files", global = true },
  clock_goto = { "org.clock", "goto_clock", desc = "Go to clocked task", global = true },
  clock_out = { "org.clock", "clock_out", desc = "Clock out", global = true },
  clock_cancel = { "org.clock", "clock_cancel", desc = "Cancel clock", global = true },
  help = { "org.mappings", "show_help", desc = "Show org keymaps", global = true },
  version = { "org.version", "show", desc = "Show the org.nvim version (count: insert it)", global = true },
  customize = { "org.customize", "open", desc = "Browse and set options (org-customize)", global = true },
  customize_menu = {
    "org.customize",
    "create_menu",
    desc = "List every option in the Org menu (org-create-customize-menu)",
    global = true,
  },
  bug_report = { "org.bug_report", "submit", desc = "Report a bug (org-submit-bug-report)", global = true },
  log = { "org.log", "open", desc = "Show the session log of caught errors, for a bug report", global = true },
  tutor = {
    "org.tutor",
    "start",
    desc = "Interactive tutorial (:Org tutor [lesson] [reset])",
    global = true,
  },
  tutor_hint = {
    "org.tutor",
    "hint",
    desc = "Show the keys that solve the tutor exercise at the cursor",
  },
  clock_menu = { "org.menu", "clock_menu", desc = "Pop up the clock menu (org-clock-menu)", global = true },
  migrate_config = {
    "org.migrate",
    "command",
    desc = "Convert an nvim-orgmode setup (:Org migrate_config [file])",
    global = true,
  },
})

-- fuzzy pickers (snacks.nvim / fzf-lua / telescope / mini.pick / vim.ui.select)
group("Pickers", {
  pick_headline = { "org.pickers.sources", "headlines", desc = "Pick a headline of this file" },
  pick_headline_all = {
    "org.pickers.sources",
    "headlines_all",
    desc = "Pick a headline of the agenda files",
    global = true,
  },
  pick_tag = { "org.pickers.sources", "tag", desc = "Pick a tag, then a headline with it", global = true },
  pick_set_tags = { "org.pickers.sources", "set_tags", desc = "Toggle the headline's tags in a picker" },
  pick_agenda = { "org.pickers.sources", "agenda_day", desc = "Pick an entry of today's agenda", global = true },
  pick_agenda_week = {
    "org.pickers.sources",
    "agenda_week",
    desc = "Pick an agenda entry of the next 7 days",
    global = true,
  },
  pick_todo = { "org.pickers.sources", "todo", desc = "Pick an open TODO of the agenda files", global = true },
  pick_agenda_file = { "org.pickers.sources", "agenda_file", desc = "Pick an agenda file", global = true },
  pick_capture_template = {
    "org.pickers.sources",
    "capture_template",
    desc = "Pick a capture template and capture",
    global = true,
  },
})

group("Visibility", {
  cycle = { "org.fold", "cycle", desc = "Cycle visibility" },
  global_cycle = { "org.fold", "global_cycle", desc = "Cycle global visibility" },
  show_branches = { "org.fold", "show_branches", desc = "Show all branches of subtree" },
  show_children = { "org.context", "ctrl_c_tab", desc = "Show children / shrink table column" },
  reveal = { "org.fold", "reveal", desc = "Reveal context around cursor" },
  force_cycle_archived = { "org.fold", "force_cycle_archived", desc = "Cycle subtree, even when archived" },
  set_startup_visibility = { "org.fold", "set_startup_visibility", desc = "Restore startup visibility" },
  show_everything = { "org.fold", "show_everything", desc = "Show everything, including drawers" },
  copy_visible = { "org.fold", "copy_visible", desc = "Copy visible text", modes = { "n", "x" } },
  hide_entry = { "org.fold", "hide_entry", desc = "Hide the text of the entry" },
  hide_block_all = { "org.fold", "hide_block_all", desc = "Fold all blocks" },
  hide_drawer_all = { "org.fold", "hide_drawer_all", desc = "Fold all drawers", modes = { "n", "x" } },
})

group("At point", {
  context_action = { "org.context", "context_action", desc = "Context action (C-c C-c)" },
  open_at_point = { "org.context", "open_at_point", desc = "Open link / footnote / date at point" },
})

group("Structure", {
  meta_return = { "org.context", "meta_return", desc = "New heading / item / row", modes = { "n", "i" } },
  insert_tab = {
    "org.context",
    "insert_tab",
    desc = "Table: next field / empty heading or item: cycle level",
    modes = { "i" },
  },
  meta_shift_return = {
    "org.context",
    "meta_shift_return",
    desc = "New TODO heading / checkbox item",
    modes = { "n", "i" },
  },
  insert_heading = { "org.structure", "insert_heading", desc = "Insert heading after subtree" },
  insert_todo_heading = { "org.structure", "insert_todo_heading", desc = "Insert TODO heading" },
  insert_subheading = { "org.structure", "insert_subheading", desc = "Insert subheading" },
  insert_todo_subheading = { "org.structure", "insert_todo_subheading", desc = "Insert TODO subheading" },
  edit_headline = { "org.structure", "edit_headline", desc = "Edit the headline's title" },
  convert_to_odd_levels = { "org.structure", "convert_to_odd_levels", desc = "Convert the file to odd levels only" },
  convert_to_oddeven_levels = {
    "org.structure",
    "convert_to_oddeven_levels",
    desc = "Convert an odd-levels file to odd and even levels",
  },
  insert_drawer = {
    "org.structure",
    "insert_drawer",
    desc = "Insert drawer (Visual: around the selection)",
    modes = { "n", "x" },
  },
  insert_structure_template = {
    "org.structure",
    "insert_structure_template",
    desc = "Insert block (#+begin_...)",
    modes = { "n", "x" },
  },
  insert_footnote = { "org.footnotes", "footnote_action", desc = "Footnote: jump / new / menu (count)" },
  cite_insert = { "org.cite", "insert", desc = "Insert / edit a citation (count: delete it, or pick a style)" },
  cite_mouse_click = { "org.cite", "mouse_click", desc = "Mouse click on a citation key" },
  promote_heading = { "org.context", "promote", desc = "Promote heading / item" },
  demote_heading = { "org.context", "demote", desc = "Demote heading / item" },
  promote_subtree = { "org.context", "promote_subtree", desc = "Promote subtree" },
  demote_subtree = { "org.context", "demote_subtree", desc = "Demote subtree" },
  meta_left = { "org.context", "meta_left", desc = "Promote / move column left", modes = { "n", "x" } },
  meta_right = { "org.context", "meta_right", desc = "Demote / move column right", modes = { "n", "x" } },
  meta_up = { "org.context", "meta_up", desc = "Move subtree / item / row / element up", modes = { "n", "x" } },
  meta_down = {
    "org.context",
    "meta_down",
    desc = "Move subtree / item / row / element down",
    modes = { "n", "x" },
  },
  shift_meta_left = { "org.context", "shift_meta_left", desc = "Promote subtree / delete column" },
  shift_meta_right = { "org.context", "shift_meta_right", desc = "Demote subtree / insert column" },
  shift_meta_up = { "org.context", "shift_meta_up", desc = "Delete table row / move up" },
  shift_meta_down = { "org.context", "shift_meta_down", desc = "Insert table row / move down" },
  move_subtree_up = { "org.structure", "move_subtree_up", desc = "Move subtree up" },
  move_subtree_down = { "org.structure", "move_subtree_down", desc = "Move subtree down" },
  copy_subtree = { "org.structure", "copy_subtree", desc = "Copy subtree" },
  cut_subtree = { "org.structure", "cut_subtree", desc = "Cut subtree" },
  paste_subtree = { "org.structure", "paste_subtree", desc = "Paste subtree" },
  yank = { "org.structure", "yank", desc = "Put, folding / adjusting subtrees (org-yank)" },
  yank_before = { "org.structure", "yank_before", desc = "Put before, folding / adjusting subtrees" },
  clone_subtree = { "org.structure", "clone_subtree", desc = "Clone subtree with time shift" },
  sort = { "org.structure", "sort", desc = "Sort entries / items" },
  indent_region = {
    "org.indent",
    "indent_region_action",
    desc = "Indent the buffer / selection (org-indent-region)",
    modes = { "n", "x" },
  },
  indent_operator = {
    "org.indent",
    "indent_operator",
    desc = "= with org-indent-region (indent-region-function)",
    modes = { "n", "x", "o" },
  },
  beginning_of_line = { "org.lineedit", "beginning_of_line", desc = "Start of line / headline title" },
  end_of_line = { "org.lineedit", "end_of_line", desc = "End of line / before the tags" },
  kill_line = { "org.lineedit", "kill_line", desc = "Kill to the end of the line / the tags" },
  indent_block = { "org.indent", "indent_block", desc = "Indent the block at point" },
  indent_drawer = { "org.indent", "indent_drawer", desc = "Indent the drawer at point" },
  unindent_buffer = { "org.indent", "unindent_buffer", desc = "Remove the common indentation of elements" },
  narrow_subtree = { "org.structure", "narrow_subtree", desc = "Narrow to subtree (edit buffer)" },
  indirect_subtree = { "org.structure", "tree_to_indirect_buffer", desc = "Subtree in split edit buffer" },
  mark_subtree = { "org.structure", "mark_subtree", desc = "Select subtree", modes = { "n", "x" } },
  toggle_comment = { "org.structure", "toggle_comment", desc = "Toggle COMMENT keyword" },
  toggle_archive_tag = {
    "org.archive",
    "toggle_archive_tag",
    desc = "Toggle ARCHIVE tag (Visual: all headlines)",
    modes = { "n", "x" },
    toggle = true,
  },
  toggle_heading = { "org.structure", "toggle_heading", desc = "Toggle heading", modes = { "n", "x" } },
  toggle_item = { "org.lists", "toggle_item", desc = "Toggle list item", modes = { "n", "x" } },
  ctrl_c_star = { "org.context", "ctrl_c_star", desc = "Recalc table / toggle heading", modes = { "n", "x" } },
  ctrl_c_minus = {
    "org.context",
    "ctrl_c_minus",
    desc = "Table hline / cycle bullet / toggle item",
    modes = { "n", "x" },
  },
  ctrl_c_ret = { "org.context", "ctrl_c_ret", desc = "Table hline and move / insert heading" },
  copy_special = { "org.context", "copy_special", desc = "Copy table region / subtree", modes = { "n", "x" } },
  cut_special = { "org.context", "cut_special", desc = "Cut table region / subtree", modes = { "n", "x" } },
  paste_special = { "org.context", "paste_special", desc = "Paste table rectangle / subtree" },
  ctrl_c_caret = { "org.context", "ctrl_c_caret", desc = "Sort table column / entries / items" },
  emphasize = { "org.structure", "emphasize", desc = "Emphasize selection / insert markers", modes = { "n", "x" } },
})

group("Navigation & elements", {
  forward_element = { "org.element", "forward", desc = "Next element", modes = { "n", "x" } },
  backward_element = { "org.element", "backward", desc = "Previous element", modes = { "n", "x" } },
  up_element = { "org.element", "up", desc = "Parent element" },
  down_element = { "org.element", "down", desc = "First child element" },
  mark_element = { "org.element", "mark", desc = "Select element", modes = { "n", "x" } },
  transpose_element = { "org.element", "transpose", desc = "Swap element with the previous one" },
  drag_element_up = { "org.element", "drag_backward", desc = "Drag element up" },
  drag_element_down = { "org.element", "drag_forward", desc = "Drag element down" },
  narrow_block = { "org.element", "narrow_to_block", desc = "Narrow to block (edit buffer)" },
  narrow_element = { "org.element", "narrow_to_element", desc = "Narrow to element (edit buffer)" },
  next_block = { "org.element", "next_block", desc = "Next block" },
  previous_block = { "org.element", "previous_block", desc = "Previous block" },
  toggle_fixed_width = { "org.element", "toggle_fixed_width", desc = "Toggle fixed-width (:)", modes = { "n", "x" } },
  list_make_subtree = { "org.lists", "make_subtree", desc = "Turn the list into a subtree" },
  toggle_radio_button = { "org.lists", "toggle_radio_button", desc = "Toggle radio button" },
  checkbox_radio_mode = {
    "org.lists",
    "checkbox_radio_mode",
    desc = "Toggle checkboxes as radio buttons (org-list-checkbox-radio-mode)",
    toggle = true,
  },
  toggle_pretty_entities = { "org.ui.decorations", "toggle_pretty_entities", desc = "Toggle pretty entities" },
  num_mode = { "org.ui.decorations", "toggle_num_mode", desc = "Toggle headline numbering (org-num-mode)" },
  indent_mode = { "org.ui.decorations", "toggle_indent_mode", desc = "Toggle virtual indentation (org-indent-mode)" },
  context_toggle = {
    "org.ui.context",
    "toggle",
    desc = "Toggle the sticky headline context",
    global = true,
    toggle = true,
  },
  context_goto = { "org.ui.context", "goto_context", desc = "Go to a headline of the sticky context (count: levels)" },
  inspect = { "org.ui.inspect", "show", desc = "Show the highlighting under the cursor, like :Inspect" },
  entities_help = { "org.entities", "help", desc = "List all entities", global = true },
  inlinetask_insert = { "org.inlinetask", "insert", desc = "Insert inline task" },
  goto_parent = { "org.structure", "goto_parent", desc = "Go to parent heading" },
  next_heading = { "org.structure", "next_heading", desc = "Next heading", modes = { "n", "x", "o" } },
  prev_heading = { "org.structure", "prev_heading", desc = "Previous heading", modes = { "n", "x", "o" } },
  next_sibling = { "org.structure", "next_sibling", desc = "Next sibling heading", modes = { "n", "x", "o" } },
  prev_sibling = { "org.structure", "prev_sibling", desc = "Previous sibling heading", modes = { "n", "x", "o" } },
  buffer_goto = { "org.goto", "goto", desc = "Go to heading in buffer (org-goto)" },
  imenu = { "org.goto", "imenu", desc = "Headlines in the location list (imenu)" },
})

group("TODO, priority, tags & properties", {
  todo_next = { "org.todo", "cycle_next", desc = "Next TODO state" },
  todo_prev = { "org.todo", "cycle_prev", desc = "Previous TODO state" },
  shift_right = { "org.context", "shift_right", desc = "Next TODO / date +1 / bullet" },
  shift_left = { "org.context", "shift_left", desc = "Previous TODO / date -1 / bullet" },
  todo_select = { "org.todo", "select", desc = "Select TODO state" },
  todo_next_sequence = { "org.context", "shift_control_right", desc = "Next TODO keyword set" },
  todo_prev_sequence = { "org.context", "shift_control_left", desc = "Previous TODO keyword set" },
  add_note = { "org.todo", "add_note", desc = "Add note" },
  todo = {
    "org.todo",
    "select_or_cycle",
    desc = "Change TODO state (C-c C-t; count 4 note, 16 next set, 64 no blocking; Visual: all)",
    modes = { "n", "x" },
  },
  todo_without_note = { "org.todo", "todo_without_note", desc = "Change TODO state without a note (C-0 C-c C-t)" },
  todo_yesterday = {
    "org.todo",
    "todo_yesterday",
    desc = "Change TODO state as if at 23:59 yesterday (org-todo-yesterday)",
    modes = { "n", "x" },
  },
  todo_cancel_repeaters = {
    "org.todo",
    "todo_cancel_repeaters",
    desc = "Cancel repeaters and change TODO state (C-- 1 C-c C-t)",
    modes = { "n", "x" },
  },
  toggle_ordered = { "org.properties", "toggle_ordered", desc = "Toggle ORDERED property" },
  shift_up = { "org.context", "shift_up", desc = "Priority up / timestamp up" },
  shift_down = { "org.context", "shift_down", desc = "Priority down / timestamp down" },
  increment = { "org.context", "increment", desc = "Increment timestamp / priority" },
  decrement = { "org.context", "decrement", desc = "Decrement timestamp / priority" },
  priority = { "org.priority", "set", desc = "Set priority (count 4: show the priority)" },
  priority_show = { "org.priority", "show", desc = "Show the priority (C-u C-c ,)" },
  set_tags = { "org.tags", "set_tags_command", desc = "Set tags (Visual: change tag in region)", modes = { "n", "x" } },
  set_property = { "org.properties", "set_property", desc = "Set property" },
  set_property_and_value = { "org.properties", "set_property_and_value", desc = "Set property and value (C-c C-x P)" },
  toggle_tags_groups = { "org.tags", "toggle_groups", desc = "Toggle tag groups in matches (C-c C-x q)" },
  delete_property = { "org.properties", "delete_property", desc = "Delete property" },
  compute_property_at_point = {
    "org.properties",
    "compute_property_at_point",
    desc = "Compute property from column summary",
  },
  delete_property_globally = {
    "org.properties",
    "delete_property_globally",
    desc = "Delete a property from all entries",
  },
  toggle_custom_properties_visibility = {
    "org.properties",
    "toggle_custom_properties_visibility",
    desc = "Hide / show custom_properties",
  },
  id_get_create = { "org.id", "get_create", desc = "Get or create ID" },
})

group("Dates", {
  schedule = { "org.timestamps", "schedule", desc = "Schedule (Visual: all headlines)", modes = { "n", "x" } },
  deadline = { "org.timestamps", "deadline", desc = "Deadline (Visual: all headlines)", modes = { "n", "x" } },
  timestamp = { "org.timestamps", "insert_active", desc = "Insert active timestamp" },
  timestamp_inactive = { "org.timestamps", "insert_inactive", desc = "Insert inactive timestamp" },
  date_today = { "org.timestamps", "insert_today", desc = "Insert the calendar's date (today)" },
  goto_calendar = { "org.timestamps", "goto_calendar", desc = "Open calendar" },
  evaluate_time_range = { "org.timestamps", "evaluate_time_range", desc = "Evaluate time range" },
  toggle_timestamp_type = { "org.timestamps", "toggle_type", desc = "Toggle timestamp active/inactive" },
  toggle_time_stamp_overlays = {
    "org.timestamps",
    "toggle_custom_display",
    desc = "Toggle custom timestamp display (C-c C-x C-t)",
  },
})

group("Lists", {
  toggle_checkbox = { "org.lists", "toggle_checkbox", desc = "Toggle checkbox", modes = { "n", "x" } },
  update_statistics = { "org.lists", "update_statistics", desc = "Update statistics cookies" },
  cycle_bullet = { "org.lists", "cycle_bullet", desc = "Cycle list bullet" },
  reset_checkbox_state_subtree = {
    "org.lists",
    "reset_checkbox_state_subtree",
    desc = "Uncheck every checkbox of the subtree",
  },
  beginning_of_item = { "org.lists", "beginning_of_item", desc = "Go to the start of the item" },
  end_of_item = { "org.lists", "end_of_item", desc = "Go to the end of the item" },
  beginning_of_item_list = { "org.lists", "beginning_of_item_list", desc = "Go to the first item of the list" },
  end_of_item_list = { "org.lists", "end_of_item_list", desc = "Go to the end of the list" },
})

group("Clock & effort", {
  clock_in = { "org.clock", "clock_in", desc = "Clock in" },
  clock_in_last = { "org.clock", "clock_in_last", desc = "Clock in last task" },
  clock_resolve = { "org.clock", "resolve_clocks", desc = "Resolve open clocks (count: dangling only)" },
  shift_control_up = { "org.context", "shift_control_up", desc = "Shift CLOCK timestamps up" },
  shift_control_down = { "org.context", "shift_control_down", desc = "Shift CLOCK timestamps down" },
  clock_modify_effort = { "org.clock", "modify_effort", desc = "Change effort of clocked task" },
  inc_effort = { "org.clock", "inc_effort", desc = "Next allowed effort value" },
  set_effort = { "org.properties", "set_effort", desc = "Set effort" },
  clock_report = { "org.clock", "clock_report", desc = "Insert / update clock report (count: first in buffer)" },
  clock_mark_default_task = { "org.clock", "mark_default_task", desc = "Mark entry as default clocking task" },
  clock_toggle_auto_clockout = {
    "org.clock",
    "toggle_auto_clockout",
    desc = "Toggle auto clock-out after idle time",
    global = true,
    toggle = true,
  },
  clock_display = { "org.clock", "toggle_display", desc = "Display clock sums" },
})

group("Images & LaTeX", {
  link_preview = {
    "org.ui.images",
    "link_preview",
    desc = "Toggle image previews (count: 4 hide, 16 buffer, 64 hide buffer)",
    modes = { "n", "x" },
  },
  link_preview_refresh = { "org.ui.images", "link_preview_refresh", desc = "Refresh image previews in the buffer" },
  latex_preview = {
    "org.ui.images",
    "latex_preview",
    desc = "Toggle LaTeX previews (count: 4 hide, 16 buffer, 64 hide buffer)",
    modes = { "n", "x" },
  },
})

group("Columns & dynamic blocks", {
  dblock_update = { "org.dblock", "update_at_cursor", desc = "Update dynamic block" },
  dblock_update_all = { "org.dblock", "update_all", desc = "Update all dynamic blocks" },
  column_view = { "org.columns", "open", desc = "Column view" },
  insert_columnview = { "org.dblock", "insert_columnview", desc = "Insert columnview block" },
  insert_dblock = { "org.dblock", "insert_dblock", desc = "Insert dynamic block" },
})

group("Encryption", {
  crypt_encrypt_entry = { "org.crypt", "encrypt_entry", desc = "Encrypt entry" },
  crypt_decrypt_entry = { "org.crypt", "decrypt_entry", desc = "Decrypt entry" },
  crypt_encrypt_entries = {
    "org.crypt",
    "encrypt_entries",
    desc = "Encrypt all entries matching crypt.tag_matcher",
  },
  crypt_decrypt_entries = {
    "org.crypt",
    "decrypt_entries",
    desc = "Decrypt all entries matching crypt.tag_matcher",
  },
})

group("Timers", {
  timer_start = { "org.timer", "start", desc = "Start relative timer" },
  timer_stop = { "org.timer", "stop", desc = "Stop timer" },
  timer_pause = { "org.timer", "pause_or_continue", desc = "Pause / continue timer" },
  timer_insert = { "org.timer", "insert", desc = "Insert timer value" },
  timer_item = { "org.timer", "insert_item", desc = "Insert timer list item" },
  timer_countdown = { "org.timer", "countdown", desc = "Start countdown timer" },
  timer_remaining = { "org.timer", "show_remaining", desc = "Show remaining countdown time" },
})

group("Feeds", {
  feed_update_all = { "org.feed", "update_all", desc = "Update all RSS/Atom feeds" },
  feed_goto_inbox = { "org.feed", "goto_inbox", desc = "Go to the inbox of a feed" },
})

group("Links", {
  insert_link = { "org.links", "insert_link", desc = "Insert link", modes = { "n", "x" } },
  toggle_link_display = { "org.links", "toggle_link_display", desc = "Toggle link display" },
  next_link = { "org.links", "next_link", desc = "Next link" },
  prev_link = { "org.links", "prev_link", desc = "Previous link" },
  insert_last_stored_link = { "org.links", "insert_last_stored_link", desc = "Insert last stored link" },
  insert_all_links = { "org.links", "insert_all_links", desc = "Insert all stored links" },
  open_link_or_entry = { "org.links", "open_at_point_or_entry", desc = "Open link at point / entry links" },
  link_open_from_string = {
    "org.links",
    "open_from_string",
    desc = "Open a link typed at a prompt",
    global = true,
  },
  mark_ring_goto = { "org.links", "mark_ring_goto", desc = "Jump back from followed link" },
  open_at_point_global = {
    "org.links",
    "open_at_point_global",
    desc = "Follow an Org link, date or URL in any buffer",
    global = true,
  },
  occur_link_in_agenda_files = {
    "org.links",
    "occur_link_in_agenda_files",
    desc = "Find links to here in the agenda files",
    global = true,
  },
  open_at_mouse = { "org.mouse", "open_at_mouse", desc = "Open the link clicked" },
  find_file_at_mouse = { "org.mouse", "find_file_at_mouse", desc = "Open the link clicked in Neovim" },
  id_goto = { "org.id", "goto", desc = "Go to entry by ID", global = true },
  id_copy = { "org.id", "copy", desc = "Copy entry ID" },
  id_store_link = { "org.id", "store_link", desc = "Store id: link to entry" },
  yank_media = {
    "org.yank",
    "yank_media",
    desc = "Paste a clipboard image or copied files (link / attach)",
    modes = { "n", "i" },
  },
  ctags_find_tag_interactive = { "org.ctags", "find_tag_interactive", desc = "Jump to a tag (topic), or create it" },
  ctags_find_tag = { "org.ctags", "find_tag_prompt", desc = "Jump to a tag" },
  ctags_create_tags = { "org.ctags", "create_tags", desc = "Rebuild the tags file of this directory" },
  ctags_all_tags = { "org.ctags", "all_tags_command", desc = "List the tags of the tags files" },
  ctags_get_filename_for_tag = { "org.ctags", "get_filename_for_tag_prompt", desc = "Show where a tag is defined" },
  ctags_open_file = { "org.ctags", "open_file_prompt", desc = "Open a file and add a new topic" },
  ctags_visit_buffer_or_file = { "org.ctags", "visit_buffer_or_file_prompt", desc = "Visit NAME.org" },
  ctags_append_topic = { "org.ctags", "append_topic_prompt", desc = "Append a new topic to the buffer" },
})

group("BibTeX", {
  bibtex_export = { "org.bibtex", "export", desc = "Export the entries of the file to a .bib file" },
  bibtex_check = { "org.bibtex", "check", desc = "Ask for missing BibTeX fields (count: optional too)" },
  bibtex_check_all = { "org.bibtex", "check_all", desc = "Check the BibTeX fields of every headline" },
  bibtex_create = { "org.bibtex", "create", desc = "New BibTeX entry headline (count: optional fields)" },
  bibtex_create_in_current_entry = {
    "org.bibtex",
    "create_in_current_entry",
    desc = "Add BibTeX data to the headline",
  },
  bibtex_export_to_kill_ring = { "org.bibtex", "export_to_kill_ring", desc = "Copy the headline as a BibTeX entry" },
  bibtex_import_from_file = { "org.bibtex", "import_from_file", desc = "Insert the entries of a .bib file" },
  bibtex_read = { "org.bibtex", "read", desc = "Read the BibTeX entry at the cursor", global = true },
  bibtex_read_buffer = { "org.bibtex", "read_buffer", desc = "Read the BibTeX entries of a buffer", global = true },
  bibtex_read_file = { "org.bibtex", "read_file", desc = "Read the BibTeX entries of a file", global = true },
  bibtex_search = { "org.bibtex", "search", desc = "Search BibTeX entries in the agenda files", global = true },
  bibtex_write = { "org.bibtex", "write", desc = "Insert the first read BibTeX entry as a headline" },
  bibtex_yank = { "org.bibtex", "yank", desc = "Insert the yanked BibTeX entry (count: into this headline)" },
})

group("Refile, archive & attach", {
  refile = {
    "org.refile",
    "refile",
    desc = "Refile subtree / region (count: 4 goto, 16 last, 2 clock, 3 copy)",
    modes = { "n", "x" },
  },
  refile_copy = { "org.refile", "refile_copy", desc = "Copy subtree / region to a refile target", modes = { "n", "x" } },
  refile_reverse = {
    "org.refile",
    "refile_reverse",
    desc = "Refile with reverse_note_order inverted (first child)",
    modes = { "n", "x" },
  },
  datetree_cleanup = { "org.datetree", "cleanup", desc = "Move date tree entries under the day of their time stamp" },
  refile_goto = { "org.refile", "goto", desc = "Jump to a refile target", global = true },
  refile_cache_clear = { "org.refile", "cache_clear", desc = "Clear the refile target cache", global = true },
  refile_goto_last = { "org.refile", "goto_last_stored", desc = "Jump to last refile", global = true },
  archive_subtree = {
    "org.archive",
    "archive_subtree",
    desc = "Archive subtree (Visual: all headlines)",
    modes = { "n", "x" },
  },
  archive_to_sibling = {
    "org.archive",
    "archive_to_sibling",
    desc = "Archive to Archive sibling (Visual: all headlines)",
    modes = { "n", "x" },
  },
  archive_subtree_default = {
    "org.archive",
    "archive_subtree_default",
    desc = "Archive with archive_default_command",
    modes = { "n", "x" },
  },
  archive_all_done = { "org.archive", "archive_all_done", desc = "Archive children without open TODOs" },
  archive_all_old = { "org.archive", "archive_all_old", desc = "Archive children with old time stamps" },
  attach = { "org.attach", "menu", desc = "Attachments" },
  attach_from_file_manager = {
    "org.attach",
    "attach_from_file_manager",
    desc = "Attach the netrw / oil files to the entry in the Org window",
    global = true,
  },
  agenda_file_to_front = { "org.files", "agenda_file_to_front", desc = "Add file to agenda files" },
  cycle_agenda_files = { "org.agenda", "cycle_files", desc = "Visit next agenda file", global = true },
  agenda_set_restriction_lock = { "org.agenda", "set_restriction_lock", desc = "Lock agenda to subtree / file" },
  agenda_remove_restriction_lock = {
    "org.agenda",
    "remove_restriction_lock",
    desc = "Remove agenda restriction lock",
    global = true,
  },
  agenda_file_remove = { "org.files", "remove_file", desc = "Remove file from agenda files" },
  agenda_kill_all_buffers = {
    "org.agenda.view",
    "kill_all_agenda_buffers",
    desc = "Delete all agenda buffers (org-agenda-kill-all-agenda-buffers)",
    global = true,
  },
  edit_agenda_file_list = {
    "org.files",
    "edit_agenda_file_list",
    desc = "Edit the list of agenda files",
    global = true,
  },
  agenda_index_rebuild = {
    "org.agenda.index",
    "rebuild",
    desc = "Rebuild the agenda index",
    global = true,
  },
})

group("Search & export", {
  sparse_tree = { "org.agenda.sparse", "prompt", desc = "Sparse tree" },
  tags_sparse_tree = { "org.agenda.sparse", "tags_tree", desc = "Tags / property match sparse tree" },
  export = { "org.export", "prompt", desc = "Export dispatcher" },
  export_stack = { "org.export", "stack_show", desc = "Export stack: results of background exports", global = true },
  beamer_mode = { "org.export.beamer_mode", "toggle", desc = "Toggle the Beamer editing mode (org-beamer-mode)" },
  reveal_manual_toc = {
    "org.export.reveal",
    "manual_toc",
    desc = "Insert a list of links to every headline (org-reveal-manual-toc)",
  },
  beamer_select_environment = {
    "org.export.beamer_mode",
    "select_environment",
    desc = "Select the Beamer environment of the entry (BEAMER_env)",
  },
  odt_convert = {
    "org.export.odt",
    "convert_command",
    desc = "Convert a file with the ODT converter (count: open it)",
    global = true,
  },
  odt_export_as_odf = {
    "org.export.odt",
    "export_as_odf",
    desc = "Export a LaTeX fragment as an OpenDocument formula (.odf)",
    modes = { "n", "x" },
  },
  odt_export_as_odf_and_open = {
    "org.export.odt",
    "export_as_odf_and_open",
    desc = "Export a LaTeX fragment as an .odf file and open it",
    modes = { "n", "x" },
  },
  html_htmlize_generate_css = {
    "org.export.html",
    "htmlize_generate_css",
    desc = "Stylesheet of the source code highlighting classes (htmlize)",
    global = true,
  },
  export_stack_clear = {
    "org.export",
    "stack_clear",
    desc = "Remove every entry from the export stack",
    global = true,
  },
  preview = { "org.preview", "preview", desc = "Live HTML preview of the buffer in the browser" },
  preview_toggle = {
    "org.preview",
    "toggle",
    desc = "Start or stop the live HTML preview of the buffer",
    toggle = true,
  },
  preview_stop = { "org.preview", "stop_command", desc = "Stop the live HTML preview", global = true },
  export_stack_cancel = {
    "org.export",
    "stack_cancel",
    desc = "Cancel a background export (the stack entry at the cursor, else the newest)",
    global = true,
  },
  convert_region_to_html = {
    "org.export",
    "convert_region_to_html",
    desc = "Replace the region by its HTML export",
    modes = { "x" },
  },
  convert_region_to_latex = {
    "org.export",
    "convert_region_to_latex",
    desc = "Replace the region by its LaTeX export",
    modes = { "x" },
  },
  convert_region_to_md = {
    "org.export",
    "convert_region_to_md",
    desc = "Replace the region by its Markdown export",
    modes = { "x" },
  },
  convert_region_to_ascii = {
    "org.export",
    "convert_region_to_ascii",
    desc = "Replace the region by its ASCII export",
    modes = { "x" },
  },
  convert_region_to_utf8 = {
    "org.export",
    "convert_region_to_utf8",
    desc = "Replace the region by its UTF-8 text export",
    modes = { "x" },
  },
  convert_region_to_texinfo = {
    "org.export",
    "convert_region_to_texinfo",
    desc = "Replace the region by its Texinfo export",
    modes = { "x" },
  },
  lint = { "org.lint", "show", desc = "Check the buffer for syntax problems (org-lint)" },
})

group("Mouse (org-mouse)", {
  mouse_context_menu = {
    "org.org_mouse",
    "context_menu_at_cursor",
    desc = "Context menu for the cursor position (org-mouse-show-context-menu)",
  },
  mouse_insert_heading = { "org.org_mouse", "insert_heading", desc = "New heading (org-mouse-insert-heading)" },
  mouse_insert_checkbox = {
    "org.org_mouse",
    "insert_checkbox",
    desc = "Checkbox on the item (org-mouse-insert-checkbox)",
  },
  mouse_end_headline = {
    "org.org_mouse",
    "end_headline",
    desc = "End of the headline, before the tags (org-mouse-end-headline)",
  },
  mouse_show_headlines = { "org.org_mouse", "show_headlines", desc = "Show all headlines (org-mouse-show-headlines)" },
  mouse_show_overview = { "org.org_mouse", "show_overview", desc = "Show the overview (org-mouse-show-overview)" },
  mouse_timestamp_today = {
    "org.org_mouse",
    "timestamp_today",
    desc = "Change the timestamp with the date prompt (org-mouse-timestamp-today)",
  },
  mouse_transform_to_outline = {
    "org.org_mouse",
    "transform_to_outline",
    desc = "Plain list to outline (org-mouse-transform-to-outline)",
  },
  mouse_move_tree_start = {
    "org.org_mouse",
    "move_tree_start",
    desc = "How dragging a subtree works (org-mouse-move-tree-start)",
  },
})

group("Tables", {
  table_create = { "org.table", "create_or_convert", desc = "Create table / convert region", modes = { "n", "x" } },
  table_insert_hline = { "org.table", "insert_hline", desc = "Insert table hline" },
  table_recalc = { "org.table", "recalc", desc = "Recalculate table formulas" },
  table_sort = { "org.table", "sort_column", desc = "Sort table by column" },
  table_insert_row = { "org.table", "insert_row", desc = "Insert table row" },
  table_delete_row = { "org.table", "delete_row", desc = "Delete table row" },
  table_insert_column = { "org.table", "insert_column", desc = "Insert table column" },
  table_delete_column = { "org.table", "delete_column", desc = "Delete table column" },
  table_formula = { "org.table", "eval_formula", desc = "Set column / field formula" },
  table_edit_field = { "org.table", "edit_field", desc = "Edit table field" },
  table_sum = { "org.table", "sum", desc = "Sum column / rectangle", modes = { "n", "x" } },
  table_blank_field = { "org.table", "blank_field", desc = "Blank table field(s)", modes = { "n", "x" } },
  table_coordinates = { "org.table", "toggle_coordinate_overlays", desc = "Toggle table coordinates" },
  table_field_info = { "org.table", "field_info", desc = "Table field info" },
  table_recalc_buffer = { "org.table", "recalc_buffer", desc = "Recalculate all tables" },
  table_next_field = { "org.table", "next_field", desc = "Next table field", modes = { "i" } },
  table_prev_field = { "org.table", "prev_field", desc = "Previous table field", modes = { "i" } },
  table_next_row = { "org.table", "return_key", desc = "Next table row", modes = { "i" } },
  table_copy_down = { "org.table", "copy_down", desc = "Copy table field down", modes = { "n", "i" } },
  table_transpose = { "org.table", "transpose", desc = "Transpose table" },
  table_rotate_marks = {
    "org.table",
    "rotate_recalc_marks",
    desc = "Rotate table recalculation mark",
    modes = { "n", "x" },
  },
  table_import = { "org.table", "import", desc = "Import file as table" },
  table_export = { "org.table", "export", desc = "Export table with a translator" },
  table_recalculate = { "org.table", "recalculate", desc = "Recalculate table row (count: table / iterate)" },
  table_iterate = { "org.table", "iterate", desc = "Recalculate table until stable" },
  table_toggle_column_width = { "org.table", "toggle_column_width", desc = "Shrink / expand table column" },
  table_shrink = { "org.table", "shrink", desc = "Shrink table columns with width cookies" },
  table_expand = { "org.table", "expand", desc = "Expand all table columns" },
  table_formula_debugger = {
    "org.table",
    "toggle_formula_debugger",
    desc = "Toggle table formula debugger",
    toggle = true,
  },
  table_edit_formulas = { "org.table", "edit_formulas", desc = "Edit table formulas" },
  table_follow_field_mode = {
    "org.table",
    "toggle_follow_field_mode",
    desc = "Toggle table follow-field mode",
    toggle = true,
  },
  table_header_line_mode = {
    "org.table",
    "header_line_mode",
    desc = "Toggle table header-line mode",
    toggle = true,
  },
  table_ascii_plot = { "org.table.plot", "ascii_plot", desc = "ASCII bar plot of table column" },
  table_plot = { "org.table.plot", "gnuplot", desc = "Plot table with gnuplot" },
  table_el = { "org.table", "table_el", desc = "Convert table to/from table.el, or insert one" },
  table_goto_column = { "org.table", "goto_column", desc = "Go to column N (count) of the table row" },
  table_wrap_region = {
    "org.table",
    "wrap_region",
    desc = "Wrap the selected column like a paragraph / split the field",
    modes = { "n", "x" },
  },
  orgtbl_mode = { "org.table.orgtbl", "toggle", desc = "Toggle orgtbl-mode", global = true },
  orgtbl_insert_radio_table = {
    "org.table.orgtbl",
    "insert_radio_table",
    desc = "Insert radio table template",
    global = true,
  },
  orgtbl_send_table = { "org.table.orgtbl", "send_table", desc = "Send radio table", global = true },
  orgtbl_toggle_comment = { "org.table.orgtbl", "toggle_comment", desc = "Comment / uncomment table", global = true },
})

group("Babel", {
  edit_special = { "org.context", "edit_special", desc = "Edit src block / table formulas" },
  babel_execute = { "org.babel", "execute_block", desc = "Execute src block" },
  babel_execute_buffer = { "org.babel", "execute_buffer", desc = "Execute all src blocks" },
  babel_execute_subtree = { "org.babel", "execute_subtree", desc = "Execute src blocks in subtree" },
  babel_tangle = { "org.babel", "tangle_action", desc = "Tangle file (count: block / its target)" },
  babel_tangle_file = { "org.babel", "tangle_file", desc = "Tangle another file" },
  babel_remove_result = { "org.babel", "remove_result", desc = "Remove src block result (count: all)" },
  babel_next_block = { "org.babel", "next_block", desc = "Next src block" },
  babel_prev_block = { "org.babel", "prev_block", desc = "Previous src block" },
  babel_expand = { "org.babel", "expand_block", desc = "Show expanded src block" },
  babel_view_info = { "org.babel", "view_info", desc = "Show src block info" },
  babel_check = { "org.babel", "check_block", desc = "Check src block header args" },
  babel_insert_header_arg = { "org.babel", "insert_header_arg", desc = "Insert header argument" },
  babel_goto_named = { "org.babel", "goto_named_block", desc = "Go to named src block" },
  babel_goto_named_result = { "org.babel", "goto_named_result", desc = "Go to named result" },
  babel_goto_head = { "org.babel", "goto_block_head", desc = "Go to src block head" },
  babel_open_result = { "org.babel", "open_result", desc = "Open src block result" },
  babel_demarcate = { "org.babel", "demarcate_block", desc = "Split / wrap src block", modes = { "n", "x" } },
  babel_lob_ingest = { "org.babel", "lob_ingest", desc = "Add file's blocks to Library of Babel" },
  babel_load_in_session = { "org.babel", "load_in_session", desc = "Load src block into its session" },
  babel_switch_to_session = { "org.babel", "switch_to_session", desc = "Show src block session (count: assign vars)" },
  babel_switch_to_session_with_code = {
    "org.babel",
    "switch_to_session_with_code",
    desc = "Show src block session and edit the block",
  },
  babel_kill_session = { "org.babel", "kill_session", desc = "Kill src block session" },
  babel_cancel = { "org.babel", "cancel_block", desc = "Cancel running src block (count: all)" },
  babel_sha1_hash = { "org.babel", "sha1_hash", desc = "Show src block hash" },
  babel_describe_bindings = { "org.babel", "describe_bindings", desc = "List Babel key bindings" },
  babel_mark_block = { "org.babel", "mark_block", desc = "Select src block body" },
  babel_do_key_sequence = { "org.babel", "do_key_sequence_in_edit_buffer", desc = "Run keys in src edit buffer" },
  babel_hide_all_results = { "org.babel", "hide_all_results", desc = "Fold every src block result" },
  babel_remove_inline_result = {
    "org.babel",
    "remove_inline_result",
    desc = "Remove the result of the inline src block / call",
  },
  babel_hash_at_point = { "org.babel", "hash_at_point", desc = "Copy the result hash at the cursor" },
  escape_code_in_region = {
    "org.special",
    "escape_code_in_region",
    desc = "Comma-escape * and #+ lines of the selection",
    modes = { "n", "x" },
  },
  unescape_code_in_region = {
    "org.special",
    "unescape_code_in_region",
    desc = "Remove comma escapes of the selection",
    modes = { "n", "x" },
  },
  edit_src_continue = {
    "org.special",
    "continue_at_point",
    desc = "Go back to the edit buffer of the region at the cursor",
  },
  -- commands of ob-LANG ports (org.babel.lang.*)
  babel_haskell_export_to_lhs = {
    "org.babel.lang.haskell",
    "export_to_lhs",
    desc = "Export Haskell blocks to .lhs (count: lhs2tex to .tex)",
  },
  babel_lilypond_tangle = { "org.babel.lang.lilypond", "tangle", desc = "Tangle LilyPond blocks and engrave" },
  babel_lilypond_toggle_arrange_mode = {
    "org.babel.lang.lilypond",
    "toggle_arrange_mode",
    desc = "Toggle LilyPond arrange mode",
    toggle = true,
  },
  babel_lilypond_toggle_html_generation = {
    "org.babel.lang.lilypond",
    "toggle_html_generation",
    desc = "Toggle LilyPond HTML generation",
    toggle = true,
  },
  babel_lilypond_toggle_midi_play = {
    "org.babel.lang.lilypond",
    "toggle_midi_play",
    desc = "Toggle playing LilyPond MIDI",
    toggle = true,
  },
  babel_lilypond_toggle_pdf_display = {
    "org.babel.lang.lilypond",
    "toggle_pdf_display",
    desc = "Toggle showing the LilyPond PDF",
    toggle = true,
  },
  babel_lilypond_toggle_pdf_generation = {
    "org.babel.lang.lilypond",
    "toggle_pdf_generation",
    desc = "Toggle LilyPond PDF generation",
    toggle = true,
  },
  babel_lilypond_toggle_png_generation = {
    "org.babel.lang.lilypond",
    "toggle_png_generation",
    desc = "Toggle LilyPond PNG generation",
    toggle = true,
  },
  babel_processing_view_sketch = {
    "org.babel.lang.processing",
    "view_sketch",
    desc = "Run the Processing block's sketch",
  },
  babel_screen_test = { "org.babel.lang.screen", "test", desc = "Test the screen block setup" },
})

--- Resolve an action to its function.
---@param name org.ActionName
---@return function|nil fn nil when unknown or failing to load
---@return org.Action|nil action the registry entry
function M.get(name)
  local a = M.list[name]
  if not a then
    return nil
  end
  local ok, mod = pcall(require, a[1])
  if not ok then
    require("org.utils").error("Failed to load " .. a[1] .. ": " .. tostring(mod))
    return nil, a
  end
  local fn = mod[a[2]]
  if type(fn) ~= "function" then
    require("org.utils").error(string.format("Action %s: %s.%s is not implemented", name, a[1], a[2]))
    return nil, a
  end
  return fn, a
end

--- Edits that "." repeats (|org-dot-repeat|): they change the buffer at the
--- cursor without asking anything, so running them again elsewhere makes
--- sense. Actions that prompt, open windows, insert text or move between
--- files are left out.
local repeatable = {
  "promote_heading",
  "demote_heading",
  "promote_subtree",
  "demote_subtree",
  "meta_left",
  "meta_right",
  "meta_up",
  "meta_down",
  "shift_meta_left",
  "shift_meta_right",
  "shift_meta_up",
  "shift_meta_down",
  "move_subtree_up",
  "move_subtree_down",
  "toggle_comment",
  "toggle_archive_tag",
  "toggle_heading",
  "toggle_item",
  "ctrl_c_star",
  "ctrl_c_minus",
  "transpose_element",
  "drag_element_up",
  "drag_element_down",
  "toggle_fixed_width",
  "toggle_radio_button",
  "todo_next",
  "todo_prev",
  "shift_right",
  "shift_left",
  "shift_up",
  "shift_down",
  "todo_next_sequence",
  "todo_prev_sequence",
  "toggle_ordered",
  "increment",
  "decrement",
  "toggle_timestamp_type",
  "toggle_checkbox",
  "cycle_bullet",
  "reset_checkbox_state_subtree",
  "shift_control_up",
  "shift_control_down",
  "inc_effort",
  "table_insert_hline",
  "table_insert_row",
  "table_delete_row",
  "table_insert_column",
  "table_delete_column",
  "table_blank_field",
  "babel_remove_result",
}
for _, name in ipairs(repeatable) do
  M.list[name].repeatable = true
end

--- Run an action inside a coroutine. Returns true when handled; false when
--- the action reported it does not apply at the cursor (mappings then fall
--- back to the key's default behaviour). Unknown actions report an error
--- and count as handled, as do `toggle` actions whatever they return.
---
--- ```lua
--- require("org.actions").run("todo_next")
--- ```
---@param name org.ActionName key of `org.actions.list`
---@param ... any passed to the action function
---@return boolean handled
---@return boolean completed the action ran to its end without waiting for input or failing
function M.run(name, ...)
  local fn, a = M.get(name)
  if not fn or not a then
    return true, false
  end
  -- the highlight groups are defined on first use, not at setup()
  require("org.highlights").ensure()
  -- org-fold-catch-invisible-edits-commands
  if not require("org.fold").check_invisible_edit_command(name) then
    return true, false
  end
  local completed = false
  local finished, result = require("org.utils").run(function(...)
    local res = { fn(...) }
    completed = true
    return unpack(res, 1, table.maxn(res))
  end, ...)
  local handled = a.toggle or not (finished and result == false)
  if handled then
    require("org.utils").finish_completion()
  end
  return handled, finished and completed
end

return M

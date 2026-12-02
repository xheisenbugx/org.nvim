local M = {}

M.stability = "experimental"

M.property = "RESET_CHECK_BOXES"

local listener

function M.reset_maybe(data)
  if not (data and data.done and data.bufnr and data.lnum) then
    return false
  end
  local h = require("org.api").headline_at({ bufnr = data.bufnr, lnum = data.lnum })
  if not h then
    return false
  end
  local value = h.properties[M.property]
  if value == nil or value:lower() == "nil" then
    return false
  end
  local _, err = h:reset_checkboxes({ save = false })
  if err then
    vim.notify("org checklist: " .. err, vim.log.levels.ERROR)
    return false
  end
  return true
end

function M.setup()
  M.teardown()
  listener = require("org.api").on("OrgTodoStateChange", function(data)
    M.reset_maybe(data)
  end)
end

function M.teardown()
  if listener then
    require("org.api").off(listener)
    listener = nil
  end
end

function M.health(h)
  h.ok("unchecks the boxes of entries with a " .. M.property .. " property when they are marked done")
end

return M

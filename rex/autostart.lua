-- Creates the sessions marked "open" in projects.json whenever the Rex app connects,
-- and when the last session is closed so they are there when it is reopened.
-- Kept running by com.michaelmass.rex-autostart.plist
local projects = dofile(os.getenv("HOME") .. "/.config/rex/projects.lua")

local function open_projects()
  local list, err = rex.call("session.list")
  if err ~= nil then error(err, 0) end

  local existing = {}
  for _, session in ipairs(list.sessions or {}) do existing[session.label] = true end

  for name, project in pairs(projects.load()) do
    if project.open and not existing[name] then
      local _, create_err = rex.call("session.create", {
        label = name,
        initial_windows = { {
          layout = projects.terminal(project),
        } },
      })
      if create_err ~= nil then error(create_err, 0) end
    end
  end
end

local function is_app(client)
  return client.info ~= nil and client.info.kind == "app"
end

rex.on("client_joined", function(ctx, ev)
  if is_app(ev.client) then open_projects() end
end)

-- Closing the last session closes the window but leaves the app connected, so
-- reopening it doesn't send client_joined. Recreate the projects right away instead
local window_closed = false
local created_while_closed = {}

rex.on("session_destroyed", function()
  local list, err = rex.call("session.list")
  if err ~= nil then error(err, 0) end
  if #(list.sessions or {}) > 0 then return end

  open_projects()
  window_closed = true
  created_while_closed = {}
end)

rex.on("session_created", function(ctx, ev)
  if window_closed then created_while_closed[ev.session.session_id] = ev.session.label end
end)

-- When reopened, the app still creates a blank session and shows that one. Show the
-- project and drop the blank. The app claims the terminals it shows, so the first claim
-- tells which session it opened: sessions created from the CLI meanwhile are unclaimed
rex.on("block_owner_changed", function(ctx, ev)
  if not window_closed or not ev.owner then return end
  window_closed = false

  local loaded = projects.load()
  local label = created_while_closed[ctx.session_id]
  if not label or loaded[label] or not label:match("^%l+%-%l+$") then return end

  local blocks = rex.call("session.list_blocks", { session_id = ctx.session_id })
  if not blocks or #blocks.blocks ~= 1 then return end

  local list, err = rex.call("session.list")
  if err ~= nil then error(err, 0) end
  for _, session in ipairs(list.sessions or {}) do
    local project = loaded[session.label]
    if project and project.open then
      local _, select_err = rex.call("client.perform", {
        client_id = ev.owner,
        action    = "session.select",
        args      = { session_id = session.session_id },
      })
      if select_err ~= nil then error(select_err, 0) end
      local _, destroy_err = rex.call("session.destroy", { session_id = ctx.session_id })
      if destroy_err ~= nil then error(destroy_err, 0) end
      return
    end
  end
end)

-- The app may have connected before this script started
local clients, err = rex.call("client.list")
if err ~= nil then error(err, 0) end
for _, client in ipairs(clients.clients or {}) do
  if is_app(client) then
    open_projects()
    break
  end
end

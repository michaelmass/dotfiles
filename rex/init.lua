local projects = dofile(os.getenv("HOME") .. "/.config/rex/projects.lua")

-- Open new tabs in the project's root when the session is named after a project
rex.action{
  name  = "smart_new_tab",
  title = "New Tab in Project Root",
  run   = function(ctx)
    local session, err = rex.session.view{}
    if err ~= nil then error(err, 0) end

    local project = projects.load()[session.label]
    if not project then
      rex.client.queue("client.tab.new")
      return
    end

    local _, window_err = rex.session.new_window{
      layout = projects.terminal(project),
    }
    if window_err ~= nil then error(window_err, 0) end
  end,
}

rex.bind("cmd+t", "smart_new_tab")

-- Pick a project, then go to its session or create it in the project's root
rex.action{
  name     = "open_project",
  title    = "Open Project…",
  keywords = "project session",
  args     = { project = "string?" },
  run      = function(ctx, args)
    local loaded = projects.load()
    local list, err = rex.call("session.list")
    if err ~= nil then error(err, 0) end

    local sessions = {}
    for _, session in ipairs(list.sessions or {}) do sessions[session.label] = session.session_id end

    local name = args.project
    if not name then
      local names = {}
      for project_name in pairs(loaded) do names[#names + 1] = project_name end
      -- Projects that already have a session come first
      table.sort(names, function(a, b)
        if (sessions[a] ~= nil) ~= (sessions[b] ~= nil) then return sessions[a] ~= nil end
        return a:lower() < b:lower()
      end)

      local items = {}
      for _, project_name in ipairs(names) do
        items[#items + 1] = {
          id       = project_name,
          subtitle = projects.short_path(loaded[project_name].root),
          icon     = "folder",
          detail   = sessions[project_name] and "open" or nil,
        }
      end

      local why, detail
      name, why, detail = rex.ui.pick{
        title       = "Open project",
        placeholder = "Filter projects",
        items       = items,
      }
      if name == nil then
        if why == "cancelled" or why == "timeout" then return end
        error(detail or why, 0)
      end
    end

    local project = loaded[name]
    if not project then error("unknown project " .. name, 0) end

    local session_id = sessions[name]
    if not session_id then
      local created, create_err = rex.call("session.create", {
        label = name,
        initial_windows = { { layout = projects.terminal(project) } },
      })
      if create_err ~= nil then error(create_err, 0) end
      session_id = created.session_id or created.session.session_id
    end
    rex.client.queue("session.select", { session_id = session_id })
  end,
}

rex.bind("cmd+o", "open_project")

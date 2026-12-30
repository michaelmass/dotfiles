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

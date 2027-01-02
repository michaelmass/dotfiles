-- Shared by init.lua and autostart.lua
local M = {}

local home = os.getenv("HOME")
local path = home .. "/.config/rex/projects.json"

-- Loads projects.json, which maps session names to { root, open }. It is kept out of
-- the repo so project names stay private, see projects.example.json for the format
function M.load()
  local file, err = io.open(path, "r")
  if not file then
    -- No projects on this machine. Rex's io.open doesn't return an error code
    if tostring(err):find("no such file", 1, true) then return {} end
    error(err, 0)
  end
  local content = file:read("*a")
  file:close()

  local ok, projects = pcall(rex.json.decode, content)
  if not ok or type(projects) ~= "table" then
    error("invalid JSON in " .. path, 0)
  end
  for _, project in pairs(projects) do
    project.root = project.root:gsub("^~", home)
  end
  return projects
end

-- A terminal in the project's root. The app's "Startup command" setting doesn't
-- apply to terminals created from Lua, so the shell is set here too
function M.terminal(project)
  return rex.layout.block{
    flavor  = "com.superlogical.terminal.shell",
    options = { command = { "/opt/homebrew/bin/nu" }, cwd = project.root },
  }
end

return M

-- Shared by init.lua and autostart.lua
local M = {}

local home = os.getenv("HOME")
-- Every project on this machine, as a list of { name, org, rootPath }. Not managed by
-- this repo
local list_path = home .. "/.local/share/projects.json"
-- Optional settings and extra projects, see projects.example.json for the format. Kept
-- out of the repo so project names stay private
local path = home .. "/.config/rex/projects.json"

local function read_json(file_path)
  local file, err = io.open(file_path, "r")
  if not file then
    -- Both files are optional. Rex's io.open doesn't return an error code
    if tostring(err):find("no such file", 1, true) then return {} end
    error(err, 0)
  end
  local content = file:read("*a")
  file:close()

  local ok, value = pcall(rex.json.decode, content)
  if not ok or type(value) ~= "table" then
    error("invalid JSON in " .. file_path, 0)
  end
  return value
end

-- Maps session names to { root, open }. Projects are named after their folder, or
-- org/folder when several orgs have a folder with that name
function M.load()
  local list = read_json(list_path)
  local function folder(project) return project.rootPath:match("([^/]+)/*$") end

  local count = {}
  for _, project in ipairs(list) do
    count[folder(project)] = (count[folder(project)] or 0) + 1
  end

  local projects = {}
  for _, project in ipairs(list) do
    local name = folder(project)
    if count[name] > 1 then name = project.org .. "/" .. name end
    projects[name] = { root = project.rootPath }
  end

  for name, settings in pairs(read_json(path)) do
    local known = projects[name]
    local root = settings.root and settings.root:gsub("^~", home) or known and known.root
    -- Without a root, the project isn't on this machine
    if root then projects[name] = { root = root, open = settings.open } end
  end
  return projects
end

-- Shortens the home folder to ~ for display
function M.short_path(path)
  if path:sub(1, #home + 1) == home .. "/" then return "~" .. path:sub(#home + 1) end
  return path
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

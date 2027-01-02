# Repos are in this folder, as org/repo
$env.REPOS_DIR = ($nu.home-dir | path join "Documents/dev")

$env.PNPM_HOME = $"($env.LOCALAPPDATA)/pnpm"

$env.GOPATH = $"($env.HOME)/go"

$env.Path = ($env.Path | append $env.PNPM_HOME)
$env.Path = ($env.Path | append $"($env.PNPM_HOME)/bin")
$env.Path = ($env.Path | append "~/.deno/bin")
$env.Path = ($env.Path | append $"($env.GOPATH)/bin")

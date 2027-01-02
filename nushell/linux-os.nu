# Repos are in this folder, as org/repo
$env.REPOS_DIR = $nu.home-dir

$env.PNPM_HOME = $"($env.HOME)/.local/share/pnpm"
$env.GOPATH = $"($env.HOME)/go"
$env.EDITOR = "nano"
$env.GIT_EDITOR = "nano"

$env.PATH = ($env.PATH | prepend [
  $"($env.HOME)/.local/bin",
  $env.PNPM_HOME,
  $"($env.PNPM_HOME)/bin",
  $"($env.GOPATH)/bin",
  $"($env.HOME)/.cargo/bin",
  $"($env.HOME)/.deno/bin",
  $"($env.HOME)/.bun/bin",
  "/home/linuxbrew/.linuxbrew/bin",
  "/home/linuxbrew/.linuxbrew/sbin",
] | uniq)

# Docker without root, when this user has one
let docker_socket = $"/run/user/(id -u | str trim)/docker.sock"
if ($docker_socket | path exists) { $env.DOCKER_HOST = $"unix://($docker_socket)" }

# Copies to the clipboard of the computer whose terminal shows this, also over SSH
def copy [] {
  let text = ($in | into string | encode base64)
  print --no-newline $"(char --unicode 1b)]52;c;($text)(char --unicode 7)"
}

# In VS Code's own terminal this is VS Code. Elsewhere there is no window to open here
def code [path: path = "."] {
  let found = (which --all code | where type == "external")
  if ($found | is-empty) { print $"Open it from the Mac with rcode: ($path | path expand)" } else { ^($found | first | get path) $path }
}

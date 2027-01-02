# Repos are in this folder, as org/repo
$env.REPOS_DIR = ($nu.home-dir | path join "Documents/dev")

$env.PNPM_HOME = $"($env.HOME)/Library/pnpm"
$env.ANDROID_HOME = $"($env.HOME)/Library/Android/sdk"

$env.GOPATH = $"($env.HOME)/go"

let $paths = [
  $env.PNPM_HOME,
  $"($env.PNPM_HOME)/bin",
  $"($env.GOPATH)/bin",
  "/opt/homebrew/bin",
  "/opt/homebrew/sbin",
  "/opt/homebrew/opt/openjdk/bin",
  "~/.cargo/bin",
  "~/.kit/bin",
  "~/.deno/bin",
  "~/.bun/bin",
  "/usr/local/bin",
  "/usr/local/sbin",
  "/usr/local/opt/openjdk/bin",
  "~/.local/bin",
  "~/.local/sbin",
  "~/.kimi-code/bin",
]

$env.PATH = ($env.PATH | prepend $paths)

alias code = ^open -b com.microsoft.VSCode

alias copy = pbcopy
alias paste = pbpaste

alias yaak = ^open -a "/Applications/Yaak.app"
alias yak = yaak

# Opens a repo of the server in VS Code on this Mac. The host's address is in ~/.ssh/config. Needs the extension ms-vscode-remote.remote-ssh
# Example: rcode volt; rcode volt --new fix-login
def rcode [
  repo: string # repo or org/repo
  --new (-n): string = "" # a worktree made with `agent --new`
  --org (-o): string = "michaelmass"
  --host: string = "dev" # a Host alias in ~/.ssh/config
] {
  let name = if ($repo | str contains "/") { $repo } else { $"($org)/($repo)" }
  let folder = if ($new == "") { $name } else { $"worktrees/($name)/($new)" }
  let home = (ssh $host 'echo $HOME' | str trim)
  ^/opt/homebrew/bin/code --remote $"ssh-remote+($host)" $"($home)/($folder)"
}

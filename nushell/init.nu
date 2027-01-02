source ~/.zoxide.nu
source ~/os.nu

$env.K8S_NAMESPACE = "default"
$env.DAGGER_NO_NAG = "1"
$env.IS_DEMO = "1"
$env.CLAUDE_CODE_HIDE_CWD = "1"
$env.HOMEBREW_NO_ENV_HINTS = "1"

def ghgrep [] {
  gh pr comment --body "@greptile"
}

def mkerr [
  msg
  --cond (-c) = true
] {
  if ($cond) {
    error make --unspanned { msg: $msg }
  }
}

def ternary [
  cond
  true
  false
] {
  if $cond {
    return $true
  } else {
    return $false
  }
}

def dotenv [
  file = ".env"
] {
  let $file = ([$file ".env"] | where ($it | path exists) | first)
  let $lines = (open --raw $file | lines | str trim | compact --empty | where {|it| ($it | str starts-with "#" | not $in)})
  let $record = ($lines | split column "=" | reduce -f {} {|it, acc| $acc | upsert ($it.column0 | str trim) ($it.column1 | str trim) })
  return $record
}

def confirm [
  question: string = "Are you sure?"
] {
  let answer = (input $"($question) \(y/n\): ")
  return ($answer | str lowercase | str starts-with "y")
}

def edit-string [
    initial: string = ""
] {
  let temp_file = (mktemp -t "nushell-edit.XXXXXX")
  $initial | save -f $temp_file

  ^code --wait $temp_file

  let result = (open $temp_file)
  rm $temp_file
  return $result
}

def ghaipr [
  --edit (-e) = false
  --web (-w) = true
  --skip-body (-s) = false
] {
  let $pr = (kit ai-pr-message | from json)

  mut $title = $pr.title
  mut $body = $pr.body

  if ($edit) {
    $title = (edit-string $pr.title)

    print $"PR Title: ($title)"

    if (not $skip_body) {
      $body = (edit-string $pr.body)
      print $"PR Body: ($body)"
    }
  }

  gh pr create $"--title=($title)" $"--body=($body)" $"--web=($web)"
}

alias ghaiprq = ghaipr --edit=true --web=false

def aicommit [] {
  let $pr = (kit ai-pr-message | from json)
  return $pr.title
}

def gfu [
  msg = "update"
  --pr (-p) = false
  --web (-w) = false
  --draft (-d) = false
  --skipci (-s)
] {
  git add --all

  let $msg = ([$msg (ternary $skipci " [skip ci]" "")] | str join)
  let $commit = (git commit -m $msg | complete)

  print $commit.stdout
  print $commit.stderr

  if $commit.exit_code == 1 and not ($commit.stdout | str contains "nothing to commit")  {
    mkerr "commit failed"
  }

  let $push = (git push | complete)
  mkerr $"push failed\n($push.stderr)" -c ($push.exit_code == 1)

  if ($pr) {
    gh pr create --fill-first $"--draft=($draft)"

    if ($web) {
      gh pr view --web
    }
  } else {
    if ($web) {
      gh pr create --fill-first $"--draft=($draft)" --web
    }
  }
}

def gb [] {
  return (git branch --show-current | str trim)
}

def gbl [] {
  let $username = (git config user.name | str trim)
  return (git for-each-ref --sort=authorname --format "%(authorname) %(refname)" | grep $username | str replace -a $"($username) " "")
}

def grmb [] {
  # skip branches checked out in a worktree: git refuses to delete them
  git for-each-ref refs/heads --format "%(refname:short)|%(worktreepath)"
  | lines
  | split column "|" name worktree
  | where name not-in ["master" "main"] and worktree == ""
  | each {|br| git branch -D $br.name }
  | str trim
  git remote prune origin
}

def grhard [] {
  git add --all
  let $branch = gb
  print $"Resetting git to origin/($branch)"
  git reset --hard $"origin/($branch)"
}

def grhead [] {
  let $branch = gb
  print $"Resetting git to origin/($branch)"
  git reset $"origin/($branch)"
}

def gs [] {
  git add --all
  git stash
}

def ghrepoparse [repo: string, org: string, folder: string] {
  let normalized = ($repo
    | str replace -r '^(https?://)?(github\.com[:/])?' ''
    | str replace -r '^git@github\.com:' ''
    | str replace -r '\.git$' ''
    | str trim -c '/')

  let parsed = if ($normalized | str contains "/") {
    let parts = ($normalized | split row "/")
    { org: ($parts | first), repo: ($parts | get 1) }
  } else {
    { org: $org, repo: $normalized }
  }

  let repoWithOwner = ([$parsed.org, $parsed.repo] | path join)
  let target = ([$folder, $repoWithOwner] | where ($it != "") | first)
  let directory = ([$env.REPOS_DIR $target] | path join)

  { org: $parsed.org, repo: $parsed.repo, directory: $directory }
}

def ghreponew [
  repo
  --org (-o) = "michaelmass"
  --private (-p) = true
  --folder (-f) = ""
] {
  let parsed = (ghrepoparse $repo $org $folder)
  gh repo create --add-readme $"--private=($private)" $"($parsed.org)/($parsed.repo)"
  gh repo clone $"($parsed.org)/($parsed.repo)" $parsed.directory
  code $parsed.directory
}

def ghrepolist [
  --org (-o) = ""
  --limit (-l) = 100
] {
  if ($org == "") {
    gh repo list $"--limit=($limit)"
  } else {
    gh repo list $org $"--limit=($limit)"
  }
}

const ghrepo_orgs = ["michaelmass", "botpress"]

def ghrepoexists [org: string, repo: string] {
  (gh repo view $"($org)/($repo)" | complete | get exit_code) == 0
}

def ghrepofind [repo: string] {
  for org in $ghrepo_orgs {
    if (ghrepoexists $org $repo) {
      return $org
    }
  }

  null
}

def ghrepoclone [
  repo
  --org (-o) = ""
  --folder (-f) = ""
  --open = true
] {
  let defaultOrg = ($ghrepo_orgs | first)
  let initial = (ghrepoparse $repo (if ($org == "") { $defaultOrg } else { $org }) $folder)

  # With no explicit org (via --org or owner/repo), search ghrepo_orgs in order
  # and use the first that actually has the repo.
  let parsed = if ($org == "") and (not ($repo | str contains "/")) {
    let found = (ghrepofind $initial.repo)
    if ($found == null) {
      $initial
    } else {
      if ($found != $initial.org) {
        print $"Repository found under ($found)/($initial.repo)"
      }
      (ghrepoparse $"($found)/($initial.repo)" $defaultOrg $folder)
    }
  } else {
    $initial
  }

  if ($parsed.directory | path exists) {
    if ([$parsed.directory ".git"] | path join | path exists) {
      print $"Directory ($parsed.directory) already exists and is a git repository"
    } else {
      print $"Directory ($parsed.directory) already exists but is not a git repository"
      gh repo clone $"($parsed.org)/($parsed.repo)" $parsed.directory
    }
  } else {
    gh repo clone $"($parsed.org)/($parsed.repo)" $parsed.directory
  }

  if ($open) {
    code $parsed.directory
  }
}

alias y = yarn
alias yd = yarn dev
alias ys = yarn start
alias yt = yarn test
alias yw = yarn watch

alias gaa = git add --all
alias gcl = git clone
alias gcm = git checkout master
alias gco = git commit -am
alias gf = git fetch
alias gp = git pull
alias gpm = git pull origin master
alias gpom = git pull origin master
alias grmrf = git clean -fxd
alias gsc = git stash clear
alias gsd = git stash drop
alias gsp = git stash pop
alias glogjson = git log --pretty=format:'{"commit": "%H", "author": "%an <%ae>", "date": "%ad", "message": "%f"},' --date=iso

alias ghprv = gh pr view --web
alias ghv = gh repo view --web

def ghbv [] {
  gh repo view $"--branch=(gb)" --web
}

def ghprcreate [
  --draft (-d) = false
  --web (-w) = true
] {
  gh pr create --fill-first $"--draft=($draft)"

  if ($web) {
    gh pr view --web
  }
}

def ghprapprove [
  pr
  --repo (-r) = ""
  --msg (-m) = "LGTM"
] {
  gh pr review $pr $"--repo=($repo)" --approve --body $""($msg)""
}

def ghprls [
  --repo (-r) = ""
  --author (-a) = "@me"
] {
  gh pr list $"--repo=($repo)" $"--author=($author)"
}

def ghprmerge [
  pr = ""
  --repo (-r) = ""
] {
  gh pr merge $pr --squash $"--repo=($repo)"
}

def parse_pr [
  pr
  --org (-o) = ""
  --repo (-r) = ""
] {
  mut repo_name = $repo
  mut org_name = $org
  mut pr_number = $pr

  if ($pr | into string | str starts-with 'https://') {
    let parts = ($pr | str replace -r '^https://' '' | str replace -r '^github.com' '' | str trim -c '/' | split row '/')

    $org_name = ($parts | first)
    $repo_name = ($parts | get 1)
    $pr_number = ($parts | get 3)
  }

  if ($repo_name == "") {
    let parts = ($env.PWD | split row "/")

    $repo_name = ($parts | last)
    $org_name = ($parts | reverse | get 1)

    if ($repo_name == ".dotfiles") {
      $org_name = "michaelmass"
    }

    if ($repo_name == ".kenv") {
      $org_name = "michaelmass"
    }
  }

  # Ensure PR is a number
  $pr_number | into int

  return {
    org: $org_name,
    repo: $repo_name,
    pr: ($pr_number | into string)
  }
}

def getprojectdir [
  --org (-o) = ""
  --repo (-r) = ""
] {
  if ($repo == ".dotfiles") {
    return "~/.dotfiles"
  }

  if ($repo == ".kenv") {
    return "~/.kenv"
  }

  if ($repo == "test") {
    return ([$env.REPOS_DIR "test"] | path join)
  }

  return ([$env.REPOS_DIR $org $repo] | path join)
}

def ghprinfo [] {
  let $pr = gh pr view --json number,title,url,state,headRefName,baseRefName,isDraft,reviewDecision,statusCheckRollup | from json
  return $pr
}

def ghprexists [] {
  let $result = (gh pr view --json state --jq .state | complete)
  return ($result.exit_code == 0 and ($result.stdout | str trim) == "OPEN")
}

def ghprcheck [
  pr
  --repo (-r) = ""
  --org (-o) = ""
] {
  let info = (parse_pr --org=($org) --repo=($repo) $pr)
  print $"Checkout PR ($info.pr) in ($info.org)/($info.repo)"

  let branch = (gh pr view $info.pr --json headRefName --jq .headRefName $"--repo=($info.org)/($info.repo)")
  print $"Branch is ($branch)"
  mkerr "Branch was not found" -c ($branch == "")

  let directory = (getprojectdir --org=($info.org) --repo=($info.repo))

  print $"Directory is ($directory)"

  if (not ($directory | path exists)) {
    ghrepoclone --org=($info.org) --open=false $info.repo
  }

  mkerr "Directory does not exist" -c (not ($directory | path exists))

  cd $directory
  git fetch
  git checkout $branch
  git pull
  code $directory
}

alias docb = docker build .
alias docr = docker run

alias c = clear

alias gor = go run .
alias gob = go build .

alias td = tilt down
alias tu = tilt up --context=none
alias tc = tilt ci --context=none

alias npmp = pnpm
alias npn = pnpm
alias p = pnpm
alias pn = pnpm
alias pd = pnpm dlx
alias dlx = pnpm dlx
alias pnp = pnpm
alias ppnm = pnpm
alias pnpmlg = pnpm list -g
alias pu = pnpm update --latest

alias cmogi = codemogger index .

def cmogs [
  search = ""
] {
  codemogger search $"($search)"
}

alias ez = eza --color=always --long --icons=always --no-filesize --no-time --no-permissions --no-user
alias cat = bat

alias dr = dagger run deno run --no-config --no-lock --node-modules-dir=false -A
alias dprune = dagger core engine local-cache prune

alias npmlg = npm list -g --depth 0 # list global packages

alias bottom = btm

alias k = kubectl --namespace $env.K8S_NAMESPACE

alias h = helm --namespace $env.K8S_NAMESPACE
alias hls = helm ls --namespace $env.K8S_NAMESPACE
alias hup = helm upgrade --namespace $env.K8S_NAMESPACE --install --atomic --create-namespace --cleanup-on-fail
alias hdep = helm dependency build

alias lg = lazygit

def --env kns [
  namespace
] {
  $env.K8S_NAMESPACE = $namespace
}

def gclean [] {
  if ((gb) != "master") {
    git fetch origin master:master
  }

  gcm
  gp
  grmb
}

def gc [
  branch = "mm-update"
] {
  let current_branch = (gb)

  if ($current_branch == $branch) {
    return
  }

  git checkout $branch
  gp
}

def gcb [
  branch = "mm-update"
] {
  let current_branch = (gb)

  if ($current_branch == $branch) {
    return
  }

  git checkout -b $branch
}

def gcfu [
  msg = "update"
  --branch (-b) = "mm-update"
  --web (-w) = true
  --draft (-d)
  --skipci (-s)
  ] {
  gcb $branch
  gfu -p true -w $web --skipci=$skipci --draft=$draft $msg
}

def gcfumerge [
  msg = "update"
  --branch (-b) = "mm-update"
  --draft (-d)
  --skipci (-s)
  ] {
  gcfu -w false -b $branch --skipci=$skipci --draft=$draft $msg
  ghprmerge
  gclean
}

def gfumerge [
  msg = "update"
  --draft (-d)
  --skipci (-s)
  ] {
  gfu -p true -w false --skipci=$skipci --draft=$draft $msg
  ghprmerge
  gclean
}

def lhf [] {
  gaa
  lefthook run format
}

def symlink [
  from
  to
] {
  ln -sf $from $to
}

def lhc [] {
  gaa
  lefthook run pre-commit
}

def new [
  filename
] {
  mkdir ($filename | path dirname)
  touch $filename
  code $filename
}

# Copy files to a new directory
# Example:
# fd biome.json | lines | copyFiles $in --to=test
def copyFiles [
  files
  --to (-t) = "."
  ] {
  $files | each { | f |
    let dir = ($to | path join (dirname $f))
    mkdir $dir
    cp $f ($to | path join $f)
  }
}

def nuResetConfig [] {
  config env --default | save $nu.env-path -f
  config nu --default | save $nu.config-path -f
}

def gq [
  --skip-body (-s) = true
] {
  let $branch = (gb)

  if ($branch == "master") {
    gcb
  }

  gfu

  let $prExists = (ghprexists)

  if (not $prExists) {
    ghaipr --edit=true --web=false --skip-body=($skip_body)
  }

  let $continue = (confirm)

  if (not $continue) {
    return
  }

  ghprmerge
  gclean
}

alias denorun = deno run --no-config --no-lock --node-modules-dir=false -A

alias stodo = deno run --allow-run=rg,git,jq jsr:@michaelmass/stodo/cli search
alias stodom = deno run --allow-run=rg,git,jq jsr:@michaelmass/stodo/cli search -e --format pretty --jq "[.[] | select(.priority.value >= 5 and .priority.value < 8)]"
alias stodoh = deno run --allow-run=rg,git,jq jsr:@michaelmass/stodo/cli search -e --format pretty --jq "[.[] | select(.priority.value >= 8)]"

alias ghf = deno run -A jsr:@michaelmass/ghf/cli
alias ghfa = deno run -A jsr:@michaelmass/ghf/cli apply

alias qr = qrrs

# Opens a coding agent in a repo. Several agents can share the repo's folder; --new gives one its own worktree and branch.
# Example: agent volt claude; agent volt codex --new fix-login
def --env agent [
  repo: string # repo or org/repo
  tool: string = "claude" # claude, codex, opencode...
  --new (-n): string = "" # name of a worktree: made if needed, from the commit the repo's folder is on
  --org (-o): string = "michaelmass"
] {
  let parsed = (ghrepoparse $repo $org "")
  mkerr $"($parsed.directory) does not exist. Clone it first: ghrepoclone ($parsed.org)/($parsed.repo)" -c (not ($parsed.directory | path exists))
  mkerr $"($tool) is not installed" -c (which $tool | is-empty)

  let directory = if ($new == "") {
    $parsed.directory
  } else {
    let worktree = ([$env.REPOS_DIR "worktrees" $parsed.org $parsed.repo $new] | path join)
    if (not ($worktree | path exists)) {
      let known = (git -C $parsed.directory rev-parse --verify --quiet $"refs/heads/($new)" | complete | get exit_code) == 0
      if $known { git -C $parsed.directory worktree add $worktree $new } else { git -C $parsed.directory worktree add -b $new $worktree }
    }
    $worktree
  }

  cd $directory
  ^$tool
}

# The agents' worktrees of a repo. Remove one with: git worktree remove FOLDER
def agents [
  repo: string
  --org (-o): string = "michaelmass"
] {
  git -C (ghrepoparse $repo $org "" | get directory) worktree list
}

alias cc = claude --dangerously-skip-permissions
alias oc = opencode

clear

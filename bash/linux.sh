# Bash and Zsh on Linux. Also read by commands sent over SSH and by programs that start a shell, such as coding agents.
eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
export PNPM_HOME="$HOME/.local/share/pnpm"
export PATH="$HOME/.local/bin:$HOME/.local/share/mise/shims:$PNPM_HOME:$PNPM_HOME/bin:$HOME/go/bin:$HOME/.cargo/bin:$HOME/.deno/bin:$HOME/.bun/bin:$PATH"
export DAGGER_NO_NAG="1" HOMEBREW_NO_ENV_HINTS="1"
export EDITOR="nano" GIT_EDITOR="nano"
# Docker without root, when this user has one
[ -S "/run/user/$(id -u)/docker.sock" ] && export DOCKER_HOST="unix:///run/user/$(id -u)/docker.sock"
true

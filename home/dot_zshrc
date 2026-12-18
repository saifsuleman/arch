
# -------------------------
# History
# -------------------------

HISTFILE="$HOME/.zsh_history"
HISTSIZE=100000
SAVEHIST=100000

setopt APPEND_HISTORY
setopt SHARE_HISTORY
setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_SPACE
setopt HIST_REDUCE_BLANKS
setopt INC_APPEND_HISTORY

# -------------------------
# Completion
# -------------------------

autoload -Uz compinit
compinit

# Completion behaviour
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' group-name ''
zstyle ':completion:*' verbose yes

# -------------------------
# Navigation
# -------------------------

setopt AUTO_CD
setopt AUTO_PUSHD
setopt PUSHD_IGNORE_DUPS
setopt PUSHD_SILENT

# -------------------------
# Editing
# -------------------------

export EDITOR='nvim'

bindkey -e

# -------------------------
# Useful aliases
# -------------------------

alias ls='ls --color=auto'
alias ll='ls -lah'
alias la='ls -A'
alias grep='grep --color=auto'
alias vi='nvim'
alias vim='nvim'

# -------------------------
# Tools
# -------------------------

eval "$(zoxide init zsh)"
eval "$(starship init zsh)"

# Ctrl + Left: move backward one word
bindkey '^[[1;5D' backward-word

# Ctrl + Right: move forward one word
bindkey '^[[1;5C' forward-word


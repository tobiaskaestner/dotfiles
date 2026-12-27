# Replacements for standard commands.
# Skipped under Claude Code (CLAUDECODE=1): the tools take different flags
# than the originals, and eza without a path reads names from stdin, so a
# plain `ls` in the agent's shell hangs or prints nothing.
if [[ -z $CLAUDECODE ]]; then
  alias ls='eza --icons'
  alias cat='bat'
  alias grep='rg --color=auto'
  alias diff='diff --color=auto'
  alias df='df -h'
  alias du='dust'
  alias top='btop'
  alias vim='nvim'
fi

# eza
alias l='eza -lh --git --icons'
alias ll='eza -lh --git --icons'
alias la='eza -lah --git --icons'
alias lt='eza --tree --icons'
compdef eza=ls

# navigation
alias -- -='cd -'

# git
alias lg='lazygit'
alias glog='PAGER="less -F -X" git log'
alias gadog='PAGER="less -F -X" git log --all --decorate --oneline --graph'

# config shortcuts
alias zshconfig='nvim ~/.config/zsh'
alias reload='source ~/.zshrc && echo "ZSH config reloaded"'

# neovim profiles
# alias lzv='NVIM_APPNAME=nvim-lazyvim nvim'
alias asv='NVIM_APPNAME=nvim-astro nvim'
alias ksv='NVIM_APPNAME=nvim-kickstart nvim'

# zephyr development
alias cdw='cd $(west topdir)'
alias cdz='cd $(west topdir)/zephyr'
alias cdm='cd $(west topdir) && cd $(west config manifest.path)'

# neovim profiles
#
# A profile is a config folder ~/.config/nvim-<name>; nvim selects it with
# NVIM_APPNAME. Each profile has its own plugins, state and cache under
# ~/.local/share|state and ~/.cache. A jj workspace of nvim-lazyvim (for
# example ~/.config/nvim-lazyvim-jiejie) is a profile too, so plugin trials
# run side by side with the daily config.
#
#   lzv                  pick a profile with fzf, then start nvim
#   lzv <profile> [args] start nvim with ~/.config/nvim-<profile>
#   lzv <file>...        pick a profile, then open the files
#
# The picker lists the most recently used profile first (shada mtime).

_nvim_profiles() {
  emulate -L zsh
  zmodload -F zsh/stat b:zstat
  local base=${XDG_CONFIG_HOME:-$HOME/.config}
  local state=${XDG_STATE_HOME:-$HOME/.local/state}
  local dir name
  local -a mtime rows
  for dir in $base/nvim-*(N/); do
    name=${dir:t}
    mtime=(0)
    [[ -f $state/$name/shada/main.shada ]] \
      && zstat -A mtime +mtime -- $state/$name/shada/main.shada
    rows+=("$mtime[1] ${name#nvim-}")
  done
  print -rl -- ${${(On)rows}#* }
}

lzv() {
  emulate -L zsh
  local base=${XDG_CONFIG_HOME:-$HOME/.config}
  local profile
  if [[ -n $1 && $1 != -* && -d $base/nvim-$1 ]]; then
    profile=$1
    shift
  else
    # The preview shows where the folder points and its VCS state.
    profile=$(_nvim_profiles | fzf --height 40% --reverse --select-1 --exit-0 \
      --prompt="nvim profile > " \
      --preview-window=right,60% \
      --preview "d=$base/nvim-{}; echo \$d; \
        if [ -e \$d/.jj ]; then \
          jj --no-pager --ignore-working-copy -R \$d log --color=always -r 'ancestors(@, 6)'; \
        elif [ -e \$d/.git ]; then \
          git -C \$d log --color=always --oneline --decorate -6; git -C \$d status --short; \
        fi") || return 1
    [[ -n $profile ]] || return 1
  fi
  NVIM_APPNAME=nvim-$profile command nvim "$@"
}

if (( $+functions[compdef] )); then
  _lzv() {
    local -a profiles
    profiles=(${(f)"$(_nvim_profiles)"})
    _alternative "profiles:nvim profile:(${profiles})" 'files:file:_files'
  }
  compdef _lzv lzv
fi

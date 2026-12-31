# workspace profiles
#
# A profile belongs to one stream of a workspace: it selects the checkout, the
# Python environment and the folders for builds and temporary files. Enter the
# workspace first, direnv loads the base; wsp then loads a profile on top.
#
#   wsp                      pick a profile with fzf
#   wsp <profile>            switch to it
#   wsp --no-stick <profile> the same, but build on the SSD, not on the stick
#   wsp -                    back to the plain workspace
#   wsp help                 other commands (new, run, show, update, workon, remove, venv, keep, serve-docs, eject)
#
# The switch is only for this terminal. The program ~/.local/bin/wsp does the rest.

wsp() {
  emulate -L zsh
  local nostick= profile name
  if [[ $1 == --no-stick ]]; then nostick=1; shift; fi
  case ${1:-} in
    help|--help|-h|list|show|run|new|update|workon|remove|venv|keep|serve-docs|eject)
      [[ -z $nostick ]] || set -- $1 --no-stick "${@:2}"
      command wsp "$@" || return
      [[ $1 == new && -z $CLAUDECODE ]] || return 0
      profile=$2 ;;
    -)
      unset WS_PROFILE WSP_NO_STICK DIRENV_WATCHES
      eval "$(direnv export zsh)"
      return ;;
    '')
      profile=$(command wsp list | fzf --height 50% --reverse --exit-0 \
        --prompt="workspace profile > " --preview-window=right,60% \
        --preview "command wsp preview {}") || return 1 ;;
    *) profile=$1 ;;
  esac
  if [[ -n $CLAUDECODE ]]; then
    print -u2 "wsp: a switch does not last between tool calls. Use: wsp run ${nostick:+--no-stick }$profile <command>"
    return 1
  fi
  name=$(command wsp check $profile) || return 1
  export WS_PROFILE=$name
  if [[ -n $nostick ]]; then export WSP_NO_STICK=1; else unset WSP_NO_STICK; fi
  # Without this, direnv sees no changed file and keeps the old environment
  unset DIRENV_WATCHES
  eval "$(direnv export zsh)"
}

if (( $+functions[compdef] )); then
  _wsp() {
    local -a profiles
    profiles=(${(f)"$(command wsp list 2>/dev/null)"})
    _alternative "profiles:profile:(${profiles})" \
      'commands:command:(new run show update workon remove venv keep serve-docs eject list help)'
  }
  compdef _wsp wsp
fi

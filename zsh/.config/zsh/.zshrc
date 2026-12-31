# Options
setopt AUTO_PARAM_SLASH AUTO_PUSHD PUSHD_IGNORE_DUPS PUSHD_SILENT
unsetopt CASE_GLOB

# History
export HISTFILE="$XDG_STATE_HOME/zsh/.zhistory"
export HISTSIZE=10000
export SAVEHIST=10000

export GPG_TTY=$(tty)
zle -N precmd update_gpg_tty
update_gpg_tty() { export GPG_TTY=$(tty) }

# use gpg for ssh
export SSH_AUTH_SOCK=$(gpgconf --list-dirs agent-ssh-socket)
gpgconf --launch gpg-agent

# Completions
[[ -d /opt/homebrew/share/zsh-completions ]] && \
  fpath=(/opt/homebrew/share/zsh-completions $fpath)

_zcomp="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/completions"
mkdir -p "$_zcomp"

# erzeugen, wenn fehlend oder älter als das todo-Binary
if (( $+commands[todo] )) && [[ ! -s $_zcomp/_todo || $commands[todo] -nt $_zcomp/_todo ]]; then
  _TODO_COMPLETE=zsh_source todo >| "$_zcomp/_todo"
fi

fpath=("$_zcomp" $fpath)

autoload -Uz compinit && compinit
zmodload zsh/complist
autoload -Uz compinit
mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
compinit -d "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump"
_comp_options+=(globdots) # Autocomplete hidden files
source "$XDG_CONFIG_HOME/zsh/external/completion.zsh"

# Prompt
fpath=($ZDOTDIR/external $fpath)
autoload -Uz prompt_purification_setup; prompt_purification_setup

# Keybindings
bindkey -e
autoload -Uz edit-command-line
zle -N edit-command-line
bindkey '^X^E' edit-command-line

# Plugins
source "$XDG_CONFIG_HOME/zsh/external/bd.zsh"
source "$XDG_CONFIG_HOME/zsh/scripts.sh"
[[ -f "$ZDOTDIR/aliases" ]] && source "$ZDOTDIR/aliases"

# FZF
export FZF_DEFAULT_COMMAND="rg --files --hidden --glob '!.git'"
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
if command -v fzf &>/dev/null; then
  source <(fzf --zsh)
fi

# NVM
export NVM_DIR="$HOME/.config/nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"

# i3/startx (Linux)
if [ "$(tty)" = "/dev/tty1" ]; then
  pgrep i3 || exec startx "$XDG_CONFIG_HOME/X11/.xinitrc"
fi

# Atuin
. "$HOME/.atuin/bin/env"
eval "$(atuin init zsh --disable-up-arrow)"
source <(atuin gen-completions --shell zsh)

export PATH="$HOME/.local/bin:$PATH"

echo "loaded $(date): .zshrc"

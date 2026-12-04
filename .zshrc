export ZSH="$HOME/.oh-my-zsh"

ZSH_THEME="gozilla"

plugins=(
  zsh-autosuggestions
  git
  zoxide
  # zsh-syntax-highlighting 必须最后加载，否则 zle hook 会被后续插件覆盖
  zsh-syntax-highlighting
)

source $ZSH/oh-my-zsh.sh

. "$HOME/.local/bin/env"

if [ -x /usr/bin/dircolors ]; then
  test -r ~/.dircolors && eval "$(dircolors -b ~/.dircolors)" || eval "$(dircolors -b)"

  alias ls='ls --color=auto'
  alias ll='ls -alF'
  alias la='ls -A'
  alias l='ls -CF'
fi

FNM_PATH="/home/jz/.local/share/fnm"
if [ -d "$FNM_PATH" ]; then
  export PATH="$FNM_PATH:$PATH"
  eval "$(fnm env --shell zsh)"
fi

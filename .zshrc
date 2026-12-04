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

# fzf 全局布局：与 zi 一致（输入框在上、方块边框、底部 45% 弹窗）
export FZF_DEFAULT_OPTS='--layout=reverse --border=sharp --height=45% --info=inline --bind=ctrl-z:ignore,btab:up,tab:down --cycle --keep-right --preview-window=down,30%,sharp'

# 交互式 kill -9：fzf 选进程，Tab 多选，Enter 发送
k9() {
  local pids
  pids=$(ps -eo pid,args --no-headers | fzf -m --exact \
    --header='Tab 多选 / Enter kill -9' \
    --preview='ps -o pid,ppid,user,pcpu,pmem,etime,args -p {1}' | awk '{print $1}')
  [[ -n $pids ]] && kill -9 ${(f)pids}
}

# 交互式运行：fd 列出当前目录及子目录的可执行文件，fzf 选择后追加参数执行
run() {
  local exe args
  exe=$(fd -t x -t f | fzf --header='Enter 选择，随后可输入命令行参数') || return
  [[ -n $exe ]] || return
  read -r "args?参数（留空直接执行）: "
  eval "./${(q)exe} ${args}"
}

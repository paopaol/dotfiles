path_dirs=(
  /opt/cmake-3.28.3-linux-x86_64/bin
  /opt/nvim-linux-x86_64/bin
  $PATH
  $HOME/go/bin
  /home/jz/workspace/jz/clice/bin
)

typeset -U -x PATH path_dirs
PATH="${(j.:.)path_dirs}"
. "$HOME/.cargo/env"

export CLAUDE_CODE_EFFORT_LEVEL=max
# tmux 内 TERM 由 tmux 设置为 tmux-256color，不要覆盖
export TERM=${TERM:-xterm-256color}
export COLORTERM=${COLORTERM:-truecolor}
export ALACRITTY_WSL2_FIX=true
export MESA_D3D12_DEFAULT_ADAPTER_NAME=NVIDIA
export GALLIUM_DRIVER=d3d12
export LIBGL_ALWAYS_SOFTWARE=false

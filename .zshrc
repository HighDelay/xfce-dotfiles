# Powerlevel10k instant prompt. Keep this at the top; anything that asks for input goes above it.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="powerlevel10k/powerlevel10k"

# Only remind about updates; run "omz update" to install them.
zstyle ':omz:update' mode reminder

# zsh-completions must be on fpath before oh-my-zsh loads, not in the plugin list.
fpath+=("$ZSH/custom/plugins/zsh-completions/src")

# zsh-syntax-highlighting must stay last.
plugins=(
  git
  zsh-autosuggestions
  zsh-syntax-highlighting
)

# install.sh downloads oh-my-zsh; without it you get a plain zsh prompt.
[[ -r $ZSH/oh-my-zsh.sh ]] && source "$ZSH/oh-my-zsh.sh"

# Prompt style. Run "p10k configure" to change it.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

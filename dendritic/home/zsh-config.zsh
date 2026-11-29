# yes this is all AI slop

# Function to display kitty shortcuts
kitty-help() {
  local cyan="\033[1;36m"
  local yellow="\033[1;33m"
  local gray="\033[2m"
  local reset="\033[0m"

  echo "\n${cyan}═══ Kitty Keyboard Shortcuts ═══${reset}\n"

  echo "${yellow}Tabs:${reset}"
  echo "  Ctrl+Shift+T         New tab"
  echo "  Ctrl+Shift+Q         Close tab"
  echo "  Ctrl+Shift+Right     Next tab"
  echo "  Ctrl+Shift+Left      Previous tab"
  echo "  Ctrl+Shift+.         Move tab forward"
  echo "  Ctrl+Shift+,         Move tab backward"
  echo "  Ctrl+Shift+Alt+T     Rename tab"
  echo ""

  echo "${yellow}Windows:${reset}"
  echo "  Ctrl+Shift+Enter     New window"
  echo "  Ctrl+Shift+N         New OS window"
  echo "  Ctrl+Shift+W         Close window"
  echo "  Ctrl+Shift+]         Next window"
  echo "  Ctrl+Shift+[         Previous window"
  echo "  Ctrl+Shift+F         Move window forward"
  echo "  Ctrl+Shift+B         Move window backward"
  echo "  Ctrl+Shift+\`         Move window to top"
  echo "  Ctrl+Shift+R         Resize window (interactive)"
  echo ""

  echo "${yellow}Layouts:${reset}"
  echo "  Ctrl+Shift+L         Cycle layouts (stack/tall/fat/grid/etc)"
  echo ""

  echo "${yellow}Scrolling:${reset}"
  echo "  Ctrl+Shift+Up        Scroll line up"
  echo "  Ctrl+Shift+Down      Scroll line down"
  echo "  Ctrl+Shift+Page Up   Scroll page up"
  echo "  Ctrl+Shift+Page Dn   Scroll page down"
  echo "  Ctrl+Shift+Home      Scroll to top"
  echo "  Ctrl+Shift+End       Scroll to bottom"
  echo "  Ctrl+Shift+H         Browse scrollback in pager"
  echo "  Ctrl+Shift+G         Browse last command output"
  echo ""

  echo "${yellow}Clipboard & Font:${reset}"
  echo "  Ctrl+Shift+C         Copy to clipboard"
  echo "  Ctrl+Shift+V         Paste from clipboard"
  echo "  Ctrl+Shift+S         Paste from selection"
  echo "  Ctrl+Shift+Equal     Increase font size"
  echo "  Ctrl+Shift+Minus     Decrease font size"
  echo "  Ctrl+Shift+Backspace Reset font size"
  echo ""

  echo "${yellow}Other:${reset}"
  echo "  Ctrl+Shift+F11       Toggle fullscreen"
  echo "  Ctrl+Shift+F2        Edit kitty.conf"
  echo "  Ctrl+Shift+F5        Reload kitty.conf"
  echo "  Ctrl+Shift+F6        Show current config"
  echo "  Ctrl+Shift+Delete    Clear terminal"
  echo "  Ctrl+Shift+E         Open URL with hints"
  echo "  Ctrl+Shift+Escape    Kitty shell (remote control)"
  echo "  Ctrl+Shift+U         Input unicode character"

  echo "\n${gray}Type 'kitty-help' to see this again${reset}\n"
}

# special ssh commands
if [[ "$TERM" == "xterm-kitty" ]]; then
    ssh() {
      TERM=xterm-256color command ssh "$@"
    }

    ks() {
      command kitty +kitten ssh "$@"
    }

    ksh() {
        command kitty +kitten ssh "$@" -t 'TERM=xterm-256color ZDOTDIR=$HOME/.pierrev23-stuff exec $HOME/.pierrev23-stuff/zsh/bin/zsh'
    }

    compdef ks=ssh
    compdef ksh=ssh
fi

# Setup portable zsh environment on a remote host
ksh-prepare() {
    local host="$1"
    local cache="$HOME/.cache/ksh-static"
    local remote_dir=".pierrev23-stuff"
    [[ -z "$host" ]] && echo "Usage: ksh-prepare <host>" && return 1

    # single static binaries: name -> tarball containing an executable called <name>
    local -A bins=(
      atuin  https://github.com/atuinsh/atuin/releases/latest/download/atuin-x86_64-unknown-linux-musl.tar.gz
      zoxide https://github.com/ajeetdsouza/zoxide/releases/download/v0.10.0/zoxide-0.10.0-x86_64-unknown-linux-musl.tar.gz
      fzf    https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-linux_amd64.tar.gz
    )

    mkdir -p "$cache/bin"
    local name tmp

    # zsh: keep the whole tree, the binary needs share/zsh (add-zsh-hook, compinit, ...)
    if [[ ! -x "$cache/zsh/bin/zsh" ]]; then
      echo "Downloading static zsh..."
      tmp=$(mktemp -d)
      wget -qO- https://github.com/romkatv/zsh-bin/releases/download/v3.0.1/zsh-5.8-linux-x86_64.tar.gz \
        | tar xz -C "$tmp" || { rm -rf "$tmp"; return 1; }
      rm -rf "$cache/zsh"
      mv "$tmp/zsh-5.8-linux-x86_64" "$cache/zsh"
      rm -rf "$tmp"
    fi

    for name in ${(k)bins}; do
      [[ -x "$cache/bin/$name" ]] && continue
      echo "Downloading static $name..."
      tmp=$(mktemp -d)
      wget -qO- "$bins[$name]" | tar xz -C "$tmp" || { rm -rf "$tmp"; return 1; }
      cp "$(find "$tmp" -type f -name "$name" -perm -u+x | head -n1)" "$cache/bin/$name"
      rm -rf "$tmp"
    done

    # copy nix-store files as plain writable files, so tar doesn't need -h
    rm -rf "$cache/plugins" "$cache/.zshrc"
    cp -rL --no-preserve=mode "$HOME/.local/share/ksh/plugins" "$cache/plugins"
    cp -L --no-preserve=mode "$HOME/.zshrc.portable" "$cache/.zshrc"

    echo "Uploading..."
    # Only zsh/ bin/ plugins/ .zshrc are replaced; history and the zoxide db are left alone.
    tar -czf - -C "$cache" zsh bin plugins .zshrc \
      | command ssh "$host" "set -e
          mkdir -p $remote_dir && cd $remote_dir
          rm -rf .incoming && mkdir .incoming
          tar -xzf - -C .incoming
          rm -rf zsh bin plugins .zsh-bin
          mv .incoming/zsh .incoming/bin .incoming/plugins .
          mv -f .incoming/.zshrc .zshrc
          rmdir .incoming
          cd zsh && ./share/zsh/5.8/scripts/relocate" || return 1
    
    echo "Done. Connect with: ksh $host"
}
compdef ksh-prepare=ssh

clear-sockets() {
  rm /run/user/1000/kssh-*
  rm ~/.ssh/sockets/*
}

# Reload zsh by replacing current shell with a fresh login shell.
# On NixOS, 'source ~/.zshrc' breaks PATH because /etc/zshenv and
# /etc/zprofile (which set up Nix paths) don't get re-sourced.
# 'exec zsh' reruns the full init chain in the correct order.
reload() {
  exec zsh
}

# # Display shortcuts on first kitty launch
# if [[ $TERM == "xterm-kitty" && -z "$KITTY_HELP_SHOWN" ]]; then
#   export KITTY_HELP_SHOWN=1
#   kitty-help
# fi

setopt HIST_IGNORE_ALL_DUPS
setopt HIST_FIND_NO_DUPS
setopt HIST_SAVE_NO_DUPS

# Case-insensitive completion (e.g. "foo" matches "Foo")
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
# Show interactive menu when multiple completions match (arrow keys to navigate)
zstyle ':completion:*' menu select

# Pull SSH hosts from ~/.ssh/config (zsh's default _ssh completion often
# skips config hosts if known_hosts or /etc/hosts matches first)
zstyle -e ':completion:*:hosts' hosts 'reply=(
  ${${${(@M)${(f)"$(<~/.ssh/config)"}:#Host *}#Host }:#*[*?]*}
)'

# Fix keybindings
bindkey "^[[3~" delete-char              # Delete
bindkey "^[[H" beginning-of-line         # Home
bindkey "^[[F" end-of-line               # End
bindkey "^[[1;5C" forward-word           # Ctrl+Right
bindkey "^[[1;5D" backward-word          # Ctrl+Left
bindkey "^[[3;5~" kill-word              # Ctrl+Delete

# Enable git info
autoload -Uz vcs_info
setopt PROMPT_SUBST

zstyle ':vcs_info:*' enable git
zstyle ':vcs_info:*' check-for-changes true
zstyle ':vcs_info:*' unstagedstr '!'
zstyle ':vcs_info:*' stagedstr '+'
zstyle ':vcs_info:git:*' formats ' %F{green}:%b%f%u%c%m'
zstyle ':vcs_info:git:*' actionformats ' %F{green}:%b|%a%f%u%c%m'

# Add untracked files indicator
zstyle ':vcs_info:git*+set-message:*' hooks git-untracked
+vi-git-untracked() {
  if [[ $(git rev-parse --is-inside-work-tree 2> /dev/null) == 'true' ]] && \
     git status --porcelain | grep -q '^?? ' 2> /dev/null ; then
    hook_com[misc]='?'
  fi
}

# Track command execution time
preexec() {
  cmd_start_time=$SECONDS
}

precmd() {
  vcs_info

  # Set window title
  print -Pn "\e]0;zsh shell\a"

  # Build path string (avoids subshell fork in PROMPT)
  local git_root=$(git rev-parse --show-toplevel 2>/dev/null)
  if [[ -n $git_root ]]; then
    local repo_name=${git_root:t}
    local before_repo=${git_root:h}
    local rel_path=${PWD#$git_root}

    if [[ $before_repo == / ]]; then
      if [[ -n $rel_path ]]; then
        prompt_path_str=" %F{magenta}$repo_name%f %F{cyan}$rel_path%f"
      else
        prompt_path_str=" %F{magenta}$repo_name%f "
      fi
    else
      if [[ -n $rel_path ]]; then
        prompt_path_str=" %F{cyan}$before_repo/%f %F{magenta}$repo_name%f %F{cyan}$rel_path%f"
      else
        prompt_path_str=" %F{cyan}$before_repo/%f %F{magenta}$repo_name%f "
      fi
    fi
  else
    prompt_path_str=" %~"
  fi

  # Calculate execution time
  if [[ -n $cmd_start_time ]]; then
    local elapsed=$((SECONDS - cmd_start_time))
    local hours=$((elapsed / 3600))
    local mins=$(((elapsed % 3600) / 60))
    local secs=$((elapsed % 60))

    if (( elapsed >= 3600 )); then
      cmd_exec_time=" took %F{yellow}${hours}h${mins}m${secs}s%f"
    elif (( elapsed >= 60 )); then
      cmd_exec_time=" took %F{yellow}${mins}m${secs}s%f"
    elif (( elapsed >= 1 )); then
      cmd_exec_time=" took %F{yellow}${secs}s%f"
    else
      cmd_exec_time=""
    fi
    unset cmd_start_time
  else
    cmd_exec_time=""
  fi
}

# Build the prompt
PROMPT='
%F{cyan}↑%f %(?.%F{green}SUCCESS%f.%F{red}ERROR%f)${cmd_exec_time}
%F{yellow}[%D{%H:%M:%S}]%f %F{blue}%n%f@%F{white}%m%f${prompt_path_str}${vcs_info_msg_0_}
'


try() {
  nix shell "nixpkgs#"${^@}
}

[[ $TERM == xterm-kitty ]] && kall()  { kitty @ get-text --extent=all | kitten clipboard; }
[[ $TERM == xterm-kitty ]] && klast() { kitty @ get-text --extent=last_non_empty_output | kitten clipboard; }


__zi_widget() {
  zi </dev/tty
  local f; for f in $precmd_functions; do $f; done
  zle reset-prompt
}
zle -N __zi_widget
bindkey '^[z' __zi_widget   # Alt+Z


__zi_insert_widget() {
  local dir
  dir=$(zoxide query --interactive </dev/tty) || { zle reset-prompt; return; }
  LBUFFER+="${(q-)dir}"
  zle reset-prompt
}
zle -N __zi_insert_widget
bindkey '^[x' __zi_insert_widget   # Alt+X

setopt interactive_comments
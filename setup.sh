#!/usr/bin/env zsh
# Link the dotfiles into ~ and optionally install packages.
#
# Safe to run again: links that are already right are left alone, and any
# other file in the way is moved to ~/dotfiles_old under the same path.
# Command output goes to setup.log next to this script.
emulate -R zsh

DOTFILES_DIR=${0:A:h}
BACKUP_DIR=$HOME/dotfiles_old
moved=0
LOGFILE=$DOTFILES_DIR/setup.log
export DOTFILES_DIR
cd $DOTFILES_DIR || exit 1
: >$LOGFILE

# Output: coloured on the terminal, plain in the log.
log() { print -r -- "$1" >>$LOGFILE }
info() { printf '\e[35m  %s\e[0m\n' "$1"; log "$1" }
ok() { printf '\e[32m  [✔] %s\e[0m\n' "$1"; log "[✔] $1" }
fail() { printf '\e[31m  [✖] %s\e[0m\n' "$1"; log "[✖] $1" }

# ask QUESTION: true on yes, false on no or end of input.
ask() {
  local reply
  while true; do
    printf '\e[33m  [?] %s [y/n] \e[0m' "$1"
    read -r reply || { echo; return 1 }
    case $reply in
      [Yy]*) log "[?] $1 yes"; return 0 ;;
      [Nn]*) log "[?] $1 no"; return 1 ;;
      *) echo "  Please answer yes or no." ;;
    esac
  done
}

# run DESCRIPTION COMMAND [ARG...]: run the command with its output in the log.
run() {
  local desc=$1
  shift
  log "\$ ${(q-)@}"
  if "$@" >>$LOGFILE 2>&1; then
    ok $desc
  else
    fail $desc
    return 1
  fi
}

# link SOURCE TARGET: make TARGET a symlink to SOURCE. Anything else at TARGET
# is moved to the same path under BACKUP_DIR, with a numeric suffix if a
# backup from an earlier run is already there.
link() {
  local src=$1 dst=$2
  if [[ -L $dst && $(readlink -- $dst) == $src ]]; then
    ok "${(D)dst} → ${(D)src}"
    return
  fi
  if [[ -e $dst || -L $dst ]]; then
    local backup=$BACKUP_DIR/${dst#$HOME/} n=0
    local to=$backup
    while [[ -e $to || -L $to ]]; do to=$backup.$((++n)); done
    mkdir -p -- ${to:h} && run "moved ${(D)dst} → ${(D)to}" mv -- $dst $to || return 1
    moved=1
  fi
  mkdir -p -- ${dst:h} && run "${(D)dst} → ${(D)src}" ln -s -- $src $dst
}

# link_tree SOURCE TARGET: link each entry of SOURCE into TARGET, descending
# into directories that already exist in TARGET, so files there that aren't
# in SOURCE stay put.
link_tree() {
  local f name
  for f in $1/*(N); do
    name=${f:t}
    if [[ -d $f && -d $2/$name && ! -L $2/$name ]]; then
      link_tree $f $2/$name
    else
      link $f $2/$name
    fi
  done
}

# Docker Desktop rewrites ~/.docker/config.json, so set the ghcr.io credential
# helper in it instead of linking the whole file.
docker_ghcr_helper() {
  local config=$HOME/.docker/config.json
  jq -e '.credHelpers["ghcr.io"] == "gh"' $config >/dev/null && return
  jq '.credHelpers["ghcr.io"] = "gh"' $config >$config.new && mv -- $config.new $config
}

# Same for the registry of every Gitea instance gt is signed in to.
docker_gt_helper() {
  local config=$HOME/.docker/config.json hosts
  hosts=$(gt auth status --json host 2>/dev/null | jq -c 'map(.host | sub("^[a-z]+://"; ""))') || return 0
  jq -e --argjson h "$hosts" '. as $c | all($h[]; $c.credHelpers[.] == "gt")' $config >/dev/null && return
  jq --argjson h "$hosts" 'reduce $h[] as $x (.; .credHelpers[$x] = "gt")' $config >$config.new &&
    mv -- $config.new $config
}

info "Dotfiles: $DOTFILES_DIR"
ask "Link the dotfiles into ~, moving files in the way to ${(D)BACKUP_DIR}?" || exit 1

# Prezto
if [[ ! -d ${ZDOTDIR:-$HOME}/.zprezto ]]; then
  ask "Install prezto? (the zsh config needs it)" || { fail "prezto is not installed"; exit 1 }
  run "installed prezto" git clone --recursive \
    https://github.com/sorin-ionescu/prezto.git ${ZDOTDIR:-$HOME}/.zprezto || exit 1
fi

# Packages
if (( ! $+commands[brew] )) && [[ -x /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi
if (( $+commands[brew] )); then
  if ask "Install packages from packages/Brewfile (brew, cask, mas, npm, uv, vscode)?"; then
    info "Running brew bundle, this can take a while"
    run "installed packages" brew bundle --file=$DOTFILES_DIR/packages/Brewfile
  fi
else
  fail "Homebrew not found, skipping packages"
fi

# Shell and git dotfiles: ~/.<name>
for f in zsh/{zlogin,zpreztorc,zprofile,zshenv,zshrc} \
  shell/{curlrc,inputrc} git/{gitattributes,gitconfig,gitignore}; do
  link $DOTFILES_DIR/$f $HOME/.${${f:t}#.}
done

# Docker
if [[ -f $HOME/.docker/config.json ]] && (( $+commands[jq] )); then
  run "docker: ghcr.io credentials from gh" docker_ghcr_helper
  (( $+commands[gt] )) && run "docker: Gitea registry credentials from gt" docker_gt_helper
fi

# Neovim
link $DOTFILES_DIR/vim/vimrc $HOME/.config/nvim/init.vim
plug=${XDG_DATA_HOME:-$HOME/.local/share}/nvim/site/autoload/plug.vim
if [[ ! -f $plug ]] && ask "Install vim-plug? (the vimrc expects it)"; then
  run "installed vim-plug" curl -fLo $plug --create-dirs \
    https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim
fi
if [[ -f $plug ]] && (( $+commands[nvim] )) && ask "Update vim-plug plugins?"; then
  run "updated vim plugins" nvim --headless +PlugUpdate +qall
fi

# macOS apps
if [[ $OSTYPE == darwin* ]]; then
  if (( $+commands[code] )); then
    link_tree $DOTFILES_DIR/vscode "$HOME/Library/Application Support/Code/User"
  fi
  link $DOTFILES_DIR/finicky $HOME/.config/finicky
fi

# Ghostty
link $DOTFILES_DIR/ghostty $HOME/.config/ghostty

(( moved )) && info "Moved replaced files to ${(D)BACKUP_DIR}"
info "Done. Open a new shell to load the changes; the log is in ${(D)LOGFILE}"

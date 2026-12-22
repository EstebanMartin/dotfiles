# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ Environment                                                                ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
# Not exported: it would make `cd` in bash scripts jump to ~/.config folders
set -g CDPATH . $HOME/.config
set -gx XDG_CONFIG_HOME "$HOME/.config"
set -gx XDG_DATA_HOME "$HOME/.local/share"
set -gx XDG_CACHE_HOME "$HOME/.cache"

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ Homebrew                                                                   ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
# Goes first: the `type -q` checks below need Homebrew's tools in PATH
# Prefixes: Apple Silicon, Intel Mac, Linux
for prefix in /opt/homebrew /usr/local /home/linuxbrew/.linuxbrew
    if test -x $prefix/bin/brew
        $prefix/bin/brew shellenv fish | source
        break
    end
end

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ Path                                                                       ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
# fish_add_path ignores folders that don't exist
test -d ~/.local/bin; or mkdir -p ~/.local/bin
fish_add_path -g ~/.local/bin ~/.config/scripts/sh

if type -q go
    fish_add_path -g ~/go/bin
end

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ Editor                                                                     ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
if type -q nvim
    set -q EDITOR; or set -gx EDITOR nvim
    set -q VISUAL; or set -gx VISUAL nvim
    set -gx MANPAGER 'nvim +Man!'
end

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ 1Password SSH agent                                                        ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
# Skipped over SSH, to keep a forwarded agent
set -l containers "$HOME/Library/Group Containers"
set -l macos_socket "$containers/2BUA8C4S2C.com.1password/t/agent.sock"
set -l linux_socket "$HOME/.1password/agent.sock"
for socket in $macos_socket $linux_socket
    if test -S "$socket"; and not set -q SSH_CONNECTION
        set -gx SSH_AUTH_SOCK "$socket"
        break
    end
end

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ Podman as Docker                                                           ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
# Symlinks, because scripts can't see fish aliases
if type -q podman; and not type -q docker
    ln -sf (command -s podman) ~/.local/bin/docker
end
if type -q podman-compose; and not type -q docker-compose
    ln -sf (command -s podman-compose) ~/.local/bin/docker-compose
end

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ Work overrides                                                             ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
set -l work_config ~/.config/fish/work/config.fish
if test -f $work_config
    source $work_config
end

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ Interactive only                                                           ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
status is-interactive; or return

set -g fish_greeting

# Ghostty usually loads this itself, except with `shell-integration = none`
if set -q GHOSTTY_RESOURCES_DIR; and not functions -q __ghostty_setup
    set -l integration "$GHOSTTY_RESOURCES_DIR/shell-integration/fish"
    source "$integration/vendor_conf.d/ghostty-shell-integration.fish"
end

if type -q fzf
    fzf --fish | source
    # Makes ctrl-t respect .gitignore
    if type -q rg
        set -gx FZF_CTRL_T_COMMAND 'rg --files --hidden --glob "!.git"'
    end
end

# A plain `cd (git ...)` would go home outside a repo
abbr -a cdr 'set -l root (git rev-parse --show-toplevel); and cd $root'
if type -q brew
    abbr -a bup 'brew update; brew upgrade; brew cleanup'
end

alias dot='git --git-dir=$HOME/.dotfiles/ --work-tree=$HOME'

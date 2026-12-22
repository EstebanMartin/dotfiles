#!/usr/bin/env bash
# Command palette (prefix k): fuzzy-pick a tmux command and run it.

if ! command -v fzf >/dev/null; then
    tmux display-message -d 0 "Command palette requires fzf"
    exit 1
fi

# Created detached (-d) because this script has no terminal to attach it to
create_session='new-session -d -s "%1" -c "#{pane_current_path}"'
# "if" skips an empty name, which would create a nameless session
new_session="if -F '%1' { $create_session ; switch-client -t '=%1:' }"

# Label, then its tmux command, written as at the prefix-: prompt
entries=(
    # --- Sessions -------------------------------------------------------------
    # "send-keys -K" presses the real shortcut: its picker lives in tmux.conf
    "Select Session"         'send-keys -K C-b s'
    "New Session"
        "command-prompt -p 'Session name:' { $new_session }"
    "Rename Session"         'command-prompt -I "#S" { rename-session "%%" }'
    "Detach Session"         'detach-client'
    "Kill Current Session"
        'confirm-before -p "Kill this session? (y/n)" { kill-session }'
    "Kill Server"
        'confirm-before -p "Kill all sessions? (y/n)" { kill-server }'

    # --- Windows --------------------------------------------------------------
    "New Window"             'new-window -c "#{pane_current_path}"'
    "Select Window"          'send-keys -K C-b w'
    "Rename Window"          'command-prompt -I "#W" { rename-window "%%" }'
    "Kill Current Window"    'kill-window'
    "Kill Other Windows"
        'confirm-before -p "Kill other windows? (y/n)" { kill-window -a }'

    # --- Panes ----------------------------------------------------------------
    "Split Horizontal"       'split-window -v -c "#{pane_current_path}"'
    "Split Vertical"         'split-window -h -c "#{pane_current_path}"'
    "Select Pane"            'display-panes'
    "Rotate Pane Focus"      'select-pane -Z -t :.+'
    "Toggle Zoom Pane"       'resize-pane -Z'
    "Move Pane to Window"    'break-pane'
    "Restart Pane"           'respawn-pane -k'
    "Kill Current Pane"      'kill-pane'
    "Kill Other Panes"
        'confirm-before -p "Kill other panes? (y/n)" { kill-pane -a }'

    # --- Other ----------------------------------------------------------------
    "Enter Copy Mode"        'copy-mode'
    "Reload Config"
        'source-file ~/.config/tmux/tmux.conf ; display-message "Reloaded"'
)

# Only labels are shown (with-nth), only the command is returned (accept-nth)
cmd=$(printf '%s\t%s\n' "${entries[@]}" |
    fzf --tmux center --no-sort --border --prompt="Command Palette > " \
        --delimiter='\t' --with-nth=1 --accept-nth=2 --bind "ctrl-e:abort")

if [ -n "$cmd" ]; then
    # source-file runs the text exactly as if it were in tmux.conf
    printf '%s\n' "$cmd" | tmux source-file -
fi

# Cancelling is not an error, but tmux would report it as one
exit 0

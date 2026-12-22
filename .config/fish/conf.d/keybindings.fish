status is-interactive; or return

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ Vi mode                                                                    ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
set -g fish_key_bindings fish_vi_key_bindings
set -g fish_cursor_default block
set -g fish_cursor_insert line
set -g fish_cursor_replace_one underscore
set -g fish_cursor_visual block

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ FZF widgets                                                                ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
function fzf_complete_directory -d 'Complete the path under the cursor with one of its folders'
    set -l typed_path (commandline -t | string unescape)
    set -l parent (string replace -r '[^/]*$' '' -- $typed_path)
    set -l query (string replace -r '^.*/' '' -- $typed_path)

    # A "~" inside a variable is not expanded by fish
    set -l real_parent (string replace -r '^~' $HOME -- $parent)
    set -l folders $real_parent*/
    set -q folders[1]; or return

    set -l choice (path basename $folders | fzf --height=40% --reverse --query=$query \
        --preview "ls -1 "(string escape -- $real_parent)"{} | head -50" --preview-window=right,40%)
    if test -n "$choice"
        set -l new_path (string escape -n -- $parent$choice/)
        # An escaped "\~" would no longer mean the home folder
        string match -q '~*' -- $parent; and set new_path (string replace -r '^\\\\~' '~' -- $new_path)
        commandline -t -- $new_path
    end
    commandline -f repaint
end

function fzf_checkout_branch -d 'Pick a branch and check it out'
    set -l current (git branch --show-current)
    # "$current" is quoted because it is empty on a detached HEAD
    set -l choice (git for-each-ref --sort=-committerdate --format='%(refname:short)' refs/heads \
        | string match -v -- "$current" \
        | fzf --height=40% --reverse \
            --preview 'git log --oneline --color=always -10 {}' --preview-window=right,50%)
    test -n "$choice"; and git checkout $choice
    commandline -f repaint
end

function fzf_cd_worktree -a project_dir -d 'Pick another worktree of the project and cd into it'
    set -l current (git rev-parse --show-toplevel 2>/dev/null)
    # Lines look like "/project/my-feature  77dd900 [my-branch]"
    set -l worktrees (git worktree list \
        | string match -v '*(bare)' \
        | string match -v -- "$current *" \
        | string replace -- "$project_dir/" '')
    set -q worktrees[1]; or return

    # Splitting on the commit hash keeps folder names with spaces whole
    set -l choice (printf '%s\n' $worktrees \
        | fzf --height=40% --reverse --delimiter=' +[0-9a-f]+ ' --accept-nth=1 \
            --preview "ls -1 "(string escape -- $project_dir)"/{1} | head -50" --preview-window=right,40%)
    test -n "$choice"; and cd $project_dir/$choice
    commandline -f repaint
end

function fzf_switch_branch_or_worktree -d 'Pick a branch, or a worktree in projects with a bare repo'
    set -l git_dir (git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
    or return

    if test (path basename $git_dir) = .git
        fzf_checkout_branch
    else
        fzf_cd_worktree (path dirname $git_dir)
    end
end

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ Key bindings                                                               ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
for mode in default insert
    # Accepts the selected completion if the menu is open, the grey suggestion otherwise
    bind -M $mode ctrl-y 'if commandline --paging-mode; commandline -f cancel; else; commandline -f accept-autosuggestion; end'

    # Search history when there is text, move in the completion menu when it is open
    bind -M $mode ctrl-n down-or-search
    bind -M $mode ctrl-p up-or-search

    bind -M $mode ctrl-e edit_command_buffer
    bind -M $mode ctrl-w fzf_switch_branch_or_worktree
    bind -M $mode alt-g fzf_complete_directory
end

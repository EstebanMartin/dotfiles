status is-interactive; or return

# Redraws finished prompts as a single glyph, to keep scrollback clean
set -g fish_transient_prompt 1

# activate.fish would wrap fish_prompt and break the transient prompt
set -g VIRTUAL_ENV_DISABLE_PROMPT 1

function fish_prompt
    # Must be first: every command overwrites it
    set -l last_pipestatus $pipestatus

    if contains -- --final-rendering $argv
        echo -n (set_color brblack)'❯ '(set_color normal)
        return
    end

    set -l segments

    # Makes it obvious that this isn't the local shell
    if set -q SSH_CONNECTION
        set -a segments (set_color bryellow)(prompt_hostname)(set_color normal)
    end

    # Git info is reused only when a vi mode switch caused the redraw
    # Other redraws can follow a checkout or a cd, like the fzf widgets
    if set -q __prompt_is_new; or test "$fish_bind_mode" = "$__prompt_last_mode"
        set -g __prompt_git_info (__prompt_git)
    end
    set -e __prompt_is_new
    set -g __prompt_last_mode $fish_bind_mode

    if test -n "$__prompt_git_info"
        set -a segments $__prompt_git_info
    else
        set -l folder (prompt_pwd --full-length-dirs 4)
        set -a segments (set_color cyan)$folder(set_color normal)
    end

    if set -q VIRTUAL_ENV
        set -l venv (path basename $VIRTUAL_ENV)
        # The project's name says more than ".venv"
        if contains -- $venv .venv venv
            set venv (path dirname $VIRTUAL_ENV | path basename)
        end
        set -a segments (set_color brblack)"($venv)"(set_color normal)
    end

    set -l job_count (jobs -p | count)
    if test $job_count -gt 0
        set -a segments (set_color yellow)"✦$job_count"(set_color normal)
    end

    # Quotes join the segments with spaces
    echo "$segments"
    __prompt_glyph $last_pipestatus
end

# This event fires for each new prompt, but not for redraws
function __prompt_mark_new --on-event fish_prompt
    set -g __prompt_is_new 1
end

# Example: "repo/worktree [branch MERGING M2 ?1] folder"
function __prompt_git
    git rev-parse --path-format=absolute --show-toplevel \
        --git-dir --git-common-dir --show-prefix 2>/dev/null \
        | read --local --line root git_dir common_dir folder
    or return

    # Without --no-optional-locks, the prompt could block other git commands
    set -l git_status (git --no-optional-locks status --porcelain=v2 \
        --branch --show-stash 2>/dev/null)
    set -l branch (string match -rg '^# branch\.head (.+)' $git_status)

    set -l repo_name (path basename $root)
    if test "$git_dir" != "$common_dir"
        set -l worktree $repo_name
        set -l project_dir (path dirname $common_dir)
        switch (path basename $common_dir)
            case .git
                set repo_name (path basename $project_dir)
            case .bare
                set repo_name (path basename $project_dir)
                # Worktrees can be nested, like "feat/login"
                set worktree (string replace -- "$project_dir/" '' $root)
            case '*'
                set repo_name (path basename $common_dir \
                    | string replace -r '\.git$' '')
        end

        # Worktrees usually have their branch's name: don't show it twice
        test "$worktree" = "$branch"; and set worktree ''
        set repo_name $repo_name/$worktree
    end

    set -l details (set_color magenta)$branch(set_color normal)
    if test "$branch" = '(detached)'
        set -l commit (string match -rg '^# branch\.oid (.{7})' $git_status)
        set details (set_color bryellow)"detached@$commit"(set_color normal)
    end
    set -a details (__prompt_git_operation $git_dir)
    set -a details (__prompt_git_changes $git_status)

    echo -n (set_color cyan)$repo_name(set_color normal)
    echo -n ' '(set_color brblack)'['(set_color normal)"$details"
    echo -n (set_color brblack)']'(set_color normal)
    if test -n "$folder"
        set folder (path normalize $folder)
        set folder (prompt_pwd --full-length-dirs 3 $folder)
        echo -n ' '(set_color cyan)$folder(set_color normal)
    end
end

# Reads git's own files because `git status --porcelain` doesn't report these
function __prompt_git_operation -a git_dir
    set -l operation
    if test -d $git_dir/rebase-merge
        read -l step <$git_dir/rebase-merge/msgnum
        read -l total <$git_dir/rebase-merge/end
        set operation "REBASE $step/$total"
    else if test -d $git_dir/rebase-apply
        set operation REBASE
        # `git am` shares this folder with rebase
        test -f $git_dir/rebase-apply/applying; and set operation AM
        read -l step <$git_dir/rebase-apply/next
        read -l total <$git_dir/rebase-apply/last
        set operation "$operation $step/$total"
    else if test -f $git_dir/MERGE_HEAD
        set operation MERGING
    else if test -f $git_dir/CHERRY_PICK_HEAD
        set operation CHERRY-PICK
    else if test -f $git_dir/REVERT_HEAD
        set operation REVERTING
    else if test -f $git_dir/BISECT_LOG
        set operation BISECTING
    end
    test -n "$operation"
    and echo (set_color bryellow)$operation(set_color normal)
end

# Prints one item per line, with the letters of `git status -s`
# Green is staged, red is not
function __prompt_git_changes
    set -l git_status $argv

    set -l conflicts (string match -r '^u' $git_status | count)
    test $conflicts -gt 0
    and echo (set_color brred)"U$conflicts"(set_color normal)

    # Changed files look like "1 MD ...": first letter is staged, second is not
    for letter in M T A D R C
        set -l staged (string match -r "^[12] $letter" $git_status | count)
        test $staged -gt 0
        and echo (set_color green)"$letter$staged"(set_color normal)
    end
    for letter in M T D
        set -l unstaged (string match -r "^[12] .$letter" $git_status | count)
        test $unstaged -gt 0
        and echo (set_color red)"$letter$unstaged"(set_color normal)
    end

    set -l untracked (string match -r '^\?' $git_status | count)
    test $untracked -gt 0
    and echo (set_color red)"?$untracked"(set_color normal)

    set -l stashes (string match -rg '^# stash (\d+)' $git_status)
    test -n "$stashes"; and echo (set_color blue)"\$$stashes"(set_color normal)

    # Looks like "# branch.ab +3 -1", missing when the branch has no upstream
    # The regex creates the variables $ahead and $behind
    if string match -rq '^# branch\.ab \+(?<ahead>\d+) -(?<behind>\d+)' $git_status
        set -l arrows
        test $ahead -gt 0; and set arrows "⇡$ahead"
        test $behind -gt 0; and set arrows "$arrows⇣$behind"
        test -n "$arrows"; and echo (set_color cyan)$arrows(set_color normal)
    else if not contains -- '# branch.head (detached)' $git_status
        # Without this, it would look fully synced
        echo (set_color brblack)'⇡?'(set_color normal)
    end
end

# Any failed command in a pipeline counts, not only the last one
# Except SIGPIPE (141) before the end: `git log | head` is not a failure
function __prompt_has_failure
    string match -qvr '^(0|141)$' -- $argv
    or test "$argv[-1]" = 141
end

function __prompt_glyph
    set -l last_pipestatus $argv

    switch $fish_bind_mode
        case default
            echo -n (set_color blue)'❮ '
        case visual
            echo -n (set_color magenta)'❮ '
        case replace_one replace
            echo -n (set_color red)'❮ '
        case '*'
            set -l color green
            __prompt_has_failure $last_pipestatus; and set color red
            echo -n (set_color $color)'❯ '
    end
    set_color normal
end

# The glyph already shows the vi mode
function fish_mode_prompt
end

function fish_right_prompt
    # Must be first: every command overwrites it
    set -l last_pipestatus $pipestatus

    # In scrollback it would sit next to the wrong command
    contains -- --final-rendering $argv; and return

    __prompt_has_failure $last_pipestatus
    or return
    # Turns 130 into SIGINT, and leaves normal exit codes as they are
    set -l codes (fish_status_to_signal $last_pipestatus | string join '|')
    echo -n (set_color brblack)"✘ $codes"(set_color normal)
end

# Printed as output, so slow commands keep their duration in scrollback
function __prompt_duration_footer --on-event fish_postexec
    test $CMD_DURATION -ge 1000; or return

    # For interactive programs it would only measure how long they stayed open
    set -l program (string trim -- $argv[1] | string split -f1 ' ')
    set -l interactive_programs nvim vim vi less more man ssh mosh top htop \
        btop tmux claude fzf fg ffg
    contains -- $program $interactive_programs; and return

    set -l seconds (math --scale=0 $CMD_DURATION / 1000)
    set -l duration {$seconds}s
    if test $seconds -ge 60
        set -l minutes (math --scale=0 $seconds / 60)
        set duration {$minutes}m(math $seconds % 60)s
    end
    echo (set_color brblack)"took $duration"(set_color normal)
end

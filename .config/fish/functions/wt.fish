# Replaces itself with the real wrapper on first use, to keep shell startup fast
function wt --description 'Git worktree helper'
    command wt init fish | source
    wt $argv
end

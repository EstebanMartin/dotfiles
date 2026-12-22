function ffg --description 'Pick a background job and bring it to the foreground'
    # Command is the last column (-1): Linux has an extra CPU column before it
    set -l job_group (jobs | fzf --height=~10 --delimiter=\t --with-nth=2,-1 --accept-nth=2)

    # Without this, cancelling fzf would resume the latest job
    test -n "$job_group"; and fg $job_group
end

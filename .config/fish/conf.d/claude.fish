# Makes every `claude` started from this shell load the mods kept in the dotfiles
set -l manifest_dirs ~/.config/claude/mods/*/.claude-plugin
if set -q manifest_dirs[1]
    # --path joins the list with ":", the format Claude Code expects
    set -gx --path CLAUDE_CODE_PLUGIN_DIRS (path dirname $manifest_dirs)
end

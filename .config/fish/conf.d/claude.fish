# Loads the mods kept in the dotfiles in every `claude` started from here
set -l manifest_dirs ~/.config/claude/mods/*/.claude-plugin
if set -q manifest_dirs[1]
    # --path joins the list with ":", the format Claude Code expects
    set -gx --path CLAUDE_CODE_PLUGIN_DIRS (path dirname $manifest_dirs)
end

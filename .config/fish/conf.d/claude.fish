# Loads the mods kept in the dotfiles in every `claude` started from here
set -l manifests ~/.config/claude/mods/*/.claude-plugin/plugin.json
if set -q manifests[1]
    # --path joins the list with ":", the format Claude Code expects
    set -gx --path CLAUDE_CODE_PLUGIN_DIRS (path dirname $manifests | path dirname)
end

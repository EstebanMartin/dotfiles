#!/bin/sh
# Idempotent: every step checks the current state first and only acts when it
# differs, so rerunning after changing a setting applies just that change.
set -eu

# Announce the section that is about to run
section() {
  printf '==> %s\n' "$1"
}

# True when someone is there to answer. Uses /dev/tty rather than stdin, so it
# also works when the script itself is piped in (curl ... | sh)
interactive() {
  [ -t 1 ] && (: </dev/tty) 2>/dev/null
}

# Wait for the user to finish something in another window
pause() {
  printf '    Press Enter when done: '
  read -r _ </dev/tty || true
}

# Remember something the user has to do by hand; the list is printed at the end
todo() {
  todos="${todos:-}  - $1
"
}

# Runs on exit, even after a failure, so steps already collected aren't lost
finish() {
  status=$?
  if [ "$logout_needed" = 1 ]; then
    todo "Log out and back in, so the new appearance, keyboard and text input settings apply"
  fi
  if [ "$status" -ne 0 ]; then
    printf '\nSetup stopped early because of an error (see above). Fix it and rerun: finished steps are skipped.\n'
  else
    printf '\nSetup finished.\n'
  fi
  if [ -n "${todos:-}" ]; then
    printf '\nWhat you need to do:\n%s' "$todos"
  elif [ "$status" -eq 0 ]; then
    echo "Nothing else for you to do."
  fi
}
todos=""
logout_needed=0
trap finish EXIT

# Install a Homebrew formula only if it isn't already installed
brew_install() {
  if ! brew list --formula "$1" >/dev/null 2>&1; then
    echo "Installing $1..."
    brew install "$1"
  fi
}

# Install a global npm package only if it isn't already installed
npm_install() {
  if ! npm list -g "$1" >/dev/null 2>&1; then
    echo "Installing $1 (npm)..."
    npm install -g "$1"
  fi
}

# Install a Homebrew cask only if it isn't already installed
brew_cask_install() {
  if ! brew list --cask "$1" >/dev/null 2>&1; then
    echo "Installing $1..."
    brew install --cask "$1"
  fi
}

# Write a macOS default only if it differs from the current value; sets
# defaults_changed=1 so the caller knows to restart the affected app.
# Usage: set_default <domain> <key> <-bool|-int|-float|-string> <value>
set_default() {
  current="$(defaults read "$1" "$2" 2>/dev/null || true)"
  case "$3" in
    -bool) if [ "$4" = true ]; then want=1; else want=0; fi ;;
    *) want="$4" ;;
  esac
  if [ "$current" != "$want" ]; then
    defaults write "$1" "$2" "$3" "$4"
    echo "Set $1 $2 = $4"
    defaults_changed=1
  fi
}

# =============================================================================
# macOS
# =============================================================================
section "macOS settings"

# --- Dock: auto-hide, on the left, no delay/animation ---
defaults_changed=0
set_default com.apple.dock autohide -bool true
set_default com.apple.dock orientation -string left
set_default com.apple.dock autohide-delay -float 0
set_default com.apple.dock autohide-time-modifier -float 0
set_default com.apple.dock show-recents -bool false  # no "recent apps" in the Dock
set_default com.apple.dock mru-spaces -bool false    # don't reorder Spaces by recent use
if [ "$defaults_changed" = 1 ]; then
  echo "Restarting the Dock"
  killall Dock
fi

# The settings from here to Finder only fully apply after logging out, which the
# last section offers to do

# --- Appearance: switch between light and dark automatically (applies after logout) ---
if [ "$(defaults read -g AppleInterfaceStyleSwitchesAutomatically 2>/dev/null || true)" != "1" ]; then
  defaults write -g AppleInterfaceStyleSwitchesAutomatically -bool true
  defaults delete -g AppleInterfaceStyle 2>/dev/null || true
  echo "Set appearance to switch automatically"
  logout_needed=1
fi

# --- Keyboard: fast key repeat, no accent popup (applies after logout) ---
defaults_changed=0
set_default -g ApplePressAndHoldEnabled -bool false
set_default -g KeyRepeat -int 2
set_default -g InitialKeyRepeat -int 15

# --- Keyboard: Caps Lock acts as Control on the built-in keyboard ---
# Same setting as System Settings > Keyboard > Modifier Keys, which is stored per
# keyboard: Apple Silicon names the built-in one by its alt_handler_id, Intel by
# its vendor and product IDs
BUILTIN_KEYBOARD="$(ioreg -r -c AppleHIDKeyboardEventDriverV2 -d 1 | awk -F' = ' '
  function emit() { if (builtin) print (alt != "" ? "alt_handler_id-" alt : vendor "-" product "-0") }
  /^\+-o/ { emit(); builtin = 0; alt = ""; vendor = ""; product = "" }
  /"Built-In" = Yes/ { builtin = 1 }
  /"alt_handler_id" =/ { alt = $2 }
  /"VendorID" =/ { vendor = $2 }
  /"ProductID" =/ { product = $2 }
  END { emit() }' | head -n 1)"
if [ -n "$BUILTIN_KEYBOARD" ]; then
  # Key codes in decimal: Caps Lock (0x700000039) -> Control (0x7000000E4)
  caps_key="com.apple.keyboard.modifiermapping.$BUILTIN_KEYBOARD"
  caps_src=30064771129
  caps_dst=30064771300
  caps_want="({HIDKeyboardModifierMappingDst=$caps_dst;HIDKeyboardModifierMappingSrc=$caps_src;})"
  if [ "$(defaults -currentHost read -g "$caps_key" 2>/dev/null | tr -d ' \n' || true)" != "$caps_want" ]; then
    defaults -currentHost write -g "$caps_key" -array \
      "<dict><key>HIDKeyboardModifierMappingDst</key><integer>$caps_dst</integer><key>HIDKeyboardModifierMappingSrc</key><integer>$caps_src</integer></dict>"
    # The setting above is only read at login, so also apply it to the current session
    hidutil property --matching '{"Built-In":1,"PrimaryUsagePage":1,"PrimaryUsage":6}' \
      --set "{\"UserKeyMapping\":[{\"HIDKeyboardModifierMappingSrc\":$caps_src,\"HIDKeyboardModifierMappingDst\":$caps_dst}]}" >/dev/null
    echo "Set Caps Lock to Control on the built-in keyboard"
  fi
fi

# --- Text input: no autocorrect, smart quotes or smart dashes ---
set_default -g NSAutomaticSpellingCorrectionEnabled -bool false
set_default -g NSAutomaticQuoteSubstitutionEnabled -bool false
set_default -g NSAutomaticDashSubstitutionEnabled -bool false
if [ "$defaults_changed" = 1 ]; then logout_needed=1; fi

# --- Finder: show hidden files, extensions and path bar; no .DS_Store on network/USB ---
defaults_changed=0
set_default com.apple.finder AppleShowAllFiles -bool true
set_default -g AppleShowAllExtensions -bool true
set_default com.apple.finder ShowPathbar -bool true
set_default com.apple.desktopservices DSDontWriteNetworkStores -bool true
set_default com.apple.desktopservices DSDontWriteUSBStores -bool true
if [ "$defaults_changed" = 1 ]; then
  echo "Restarting Finder"
  killall Finder
fi

# =============================================================================
# Homebrew
# =============================================================================
section "Homebrew"

# --- Install ---
if ! command -v brew >/dev/null 2>&1 && [ ! -x /opt/homebrew/bin/brew ] && [ ! -x /usr/local/bin/brew ]; then
  echo "Installing Homebrew (asks for your Mac password)..."
  # Non-interactive mode can't ask for a password, so cache sudo credentials first
  sudo -v
  NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi

# --- Configure: make brew available in this session (Apple Silicon or Intel) ---
if [ -x /opt/homebrew/bin/brew ]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [ -x /usr/local/bin/brew ]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi

# =============================================================================
# Dotfiles (bare repo with $HOME as the work tree)
# =============================================================================
section "Dotfiles"

DOTFILES_DIR="$HOME/.dotfiles"
DOTFILES_BACKUP="$HOME/.dotfiles-backup"

# --- Install: Homebrew's git is newer than the one bundled with macOS ---
brew_install git
brew_install git-lfs

dot() {
  git --git-dir="$DOTFILES_DIR" --work-tree="$HOME" "$@"
}

# --- Install: clone over HTTPS (works before SSH keys exist), push over SSH ---
# Only on first run; after that, syncing is `dot pull` (alias in config.fish)
if [ ! -d "$DOTFILES_DIR" ]; then
  echo "Cloning the dotfiles into $DOTFILES_DIR..."
  git clone --bare https://github.com/EstebanMartin/dotfiles.git "$DOTFILES_DIR"
  dot remote set-url --push origin git@github.com:EstebanMartin/dotfiles.git

  # A bare clone doesn't track remote branches, so `pull` wouldn't know what to pull
  dot config remote.origin.fetch "+refs/heads/*:refs/remotes/origin/*"
  dot fetch origin
  DOTFILES_BRANCH="$(dot symbolic-ref --short HEAD)"
  dot branch --set-upstream-to="origin/$DOTFILES_BRANCH" "$DOTFILES_BRANCH"

  # Move aside any existing files the checkout would overwrite
  dot ls-tree -r --name-only HEAD | while IFS= read -r f; do
    if [ -e "$HOME/$f" ] || [ -L "$HOME/$f" ]; then
      mkdir -p "$DOTFILES_BACKUP/$(dirname "$f")"
      mv "$HOME/$f" "$DOTFILES_BACKUP/$f"
      echo "Backed up ~/$f to $DOTFILES_BACKUP/$f"
    fi
  done
  dot checkout
  if [ -d "$DOTFILES_BACKUP" ]; then
    todo "Check $DOTFILES_BACKUP: your previous config files were moved there"
  fi
fi

# --- Configure: hide the rest of $HOME from `dot status` ---
if [ "$(dot config --get status.showUntrackedFiles || true)" != "no" ]; then
  dot config status.showUntrackedFiles no
fi

# =============================================================================
# Fish (shell config itself lives in the dotfiles: ~/.config/fish/config.fish)
# =============================================================================
section "Fish shell"

# --- Install ---
brew_install fish

# --- Configure: set as default shell ---
FISH_PATH="$(brew --prefix)/bin/fish"
if ! grep -qx "$FISH_PATH" /etc/shells; then
  echo "Adding fish to /etc/shells (may ask for your Mac password)"
  echo "$FISH_PATH" | sudo tee -a /etc/shells >/dev/null
fi
# Compare against the account's login shell, not $SHELL: $SHELL is inherited
# from whatever launched this script and can be stale or different
LOGIN_SHELL="$(dscl . -read "/Users/$(id -un)" UserShell | awk '{print $2}')"
if [ "$LOGIN_SHELL" != "$FISH_PATH" ]; then
  echo "Making fish your default shell (may ask for your Mac password)"
  # Through sudo, so it reuses the password typed above instead of asking again
  sudo chsh -s "$FISH_PATH" "$(id -un)"
  todo "Open a new terminal window to start using fish"
fi

# --- Configure: no "Last login" message ---
[ -e "$HOME/.hushlogin" ] || touch "$HOME/.hushlogin"

# =============================================================================
# Neovim
# =============================================================================
section "Neovim and its tools"

# --- Install ---
brew_install neovim

# --- ripgrep: used by fzf-lua's live_grep_native (<leader>fg) ---
brew_install ripgrep

# --- Tree-sitter: CLI that nvim-treesitter builds parsers with ---
brew_install tree-sitter-cli

# --- Language servers (vim.lsp.enable in plugin/nvim-lspconfig.lua) ---
brew_install efm-langserver
brew_install fish-lsp
brew_install lua-language-server
brew_install yaml-language-server

# --- Tools used by ftplugin/json.lua, lua/bruno/ and lua/opencollection/ ---
brew_install jq
brew_install bruno-cli
brew_install node
npm_install fixjson

# --- 1Password: the app holds the SSH keys (agent set up in ~/.ssh/config) ---
# Checked by path, since it's often installed without Homebrew
[ -d /Applications/1Password.app ] || brew_cask_install 1password

# --- 1Password CLI (`op`): resolves Bruno secrets in lua/bruno/ and lua/opencollection/ ---
brew_cask_install 1password-cli

# =============================================================================
# Go
# =============================================================================
section "Go"

# --- Install: toolchain, plus gopls (the language server nvim's gopls config uses) ---
brew_install go
brew_install gopls

# --- Install: debugger for nvim-dap-go, linter that efm runs ---
brew_install delve
brew_install golangci-lint

# =============================================================================
# fzf
# =============================================================================
section "fzf"

# --- Install ---
brew_install fzf

# =============================================================================
# tmux (config in ~/.config/tmux)
# =============================================================================
section "tmux"

# --- Install ---
brew_install tmux

# =============================================================================
# GitHub CLI (config in ~/.config/gh)
# =============================================================================
section "GitHub CLI"

# --- Install ---
brew_install gh

# =============================================================================
# mycli (MySQL client; config in ~/.myclirc)
# =============================================================================
section "mycli"

# --- Install ---
brew_install mycli

# =============================================================================
# Ghostty
# =============================================================================
section "Ghostty"

# --- Install ---
brew_cask_install ghostty

# --- Font: Iosevka (Iosevka Term is used in ~/.config/ghostty/config) ---
brew_cask_install font-iosevka

# --- Nvim.app: opens files from Finder in nvim inside Ghostty (source in scripts/applescript/nvim-app.applescript) ---
# Rebuilt only when the source or nvim's path changes; the hash of both is stored in the app's Info.plist
NVIM_APP="$HOME/Applications/Nvim.app"
NVIM_APP_SRC="$HOME/.config/scripts/applescript/nvim-app.applescript"
NVIM_PATH="$(command -v nvim)"
NVIM_APP_HASH="$({ cat "$NVIM_APP_SRC"; echo "$NVIM_PATH"; } | shasum | cut -d' ' -f1)"
if [ "$(/usr/libexec/PlistBuddy -c "Print :NvimAppHash" "$NVIM_APP/Contents/Info.plist" 2>/dev/null || true)" != "$NVIM_APP_HASH" ]; then
  echo "Building $NVIM_APP..."
  mkdir -p "$HOME/Applications"
  rm -rf "$NVIM_APP"
  sed "s|@NVIM@|$NVIM_PATH|" "$NVIM_APP_SRC" | osacompile -o "$NVIM_APP"

  # Register as an editor for any file, so it shows up in Finder's "Open With"
  plist="$NVIM_APP/Contents/Info.plist"
  /usr/libexec/PlistBuddy \
    -c "Add :CFBundleIdentifier string com.eramirezq.nvim" \
    -c "Set :CFBundleDocumentTypes:0:CFBundleTypeRole Editor" \
    -c "Add :CFBundleDocumentTypes:0:LSItemContentTypes array" \
    -c "Add :CFBundleDocumentTypes:0:LSItemContentTypes:0 string public.text" \
    -c "Add :CFBundleDocumentTypes:0:LSItemContentTypes:1 string public.data" "$plist"

  # Icon: the logo Homebrew's neovim ships (only 128px), replacing the default droplet icon
  icon_src="$(brew --prefix)/share/icons/hicolor/128x128/apps/nvim.png"
  iconset="$(mktemp -d)/nvim.iconset"
  mkdir "$iconset"
  for s in 16 32 128 256 512; do
    sips -z "$s" "$s" "$icon_src" --out "$iconset/icon_${s}x${s}.png" >/dev/null
    sips -z "$((s * 2))" "$((s * 2))" "$icon_src" --out "$iconset/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns "$iconset" -o "$NVIM_APP/Contents/Resources/nvim.icns"
  rm -rf "$(dirname "$iconset")"
  /usr/libexec/PlistBuddy -c "Delete :CFBundleIconName" "$plist" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Set :CFBundleIconFile nvim" "$plist"
  rm -f "$NVIM_APP/Contents/Resources/Assets.car" "$NVIM_APP/Contents/Resources/droplet.icns"

  # Written last, so a build that fails partway is retried on the next run
  /usr/libexec/PlistBuddy -c "Add :NvimAppHash string $NVIM_APP_HASH" "$plist"

  # Editing Info.plist breaks the signature, so re-sign ad hoc; then tell Launch Services about the app
  codesign --force --sign - "$NVIM_APP" 2>/dev/null
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$NVIM_APP"
  echo "Built $NVIM_APP"
fi

# =============================================================================
# Claude Code
# =============================================================================
section "Claude Code"

# --- Install: native installer (auto-updates in the background) ---
if [ ! -x "$HOME/.local/bin/claude" ]; then
  echo "Installing Claude Code..."
  /bin/bash -c "$(curl -fsSL https://claude.ai/install.sh)"
fi

# --- TypeScript: `tsc -p <mod folder>` type-checks the mods in ~/.config/claude/mods ---
brew_install typescript

# =============================================================================
# Finishing up: sign-ins that need the user, one at a time.
# Each is skipped if already done, and ends up in the final list if it isn't
# completed (or if nobody is there to answer)
# =============================================================================
section "Finishing up"

# --- 1Password: first, because the sign-ins below may need passwords from it ---
op_ready() {
  [ -n "$(op account list 2>/dev/null </dev/null || true)" ]
}
ssh_agent_ready() {
  SSH_AUTH_SOCK="$HOME/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock" ssh-add -l >/dev/null 2>&1
}
if ! { op_ready && ssh_agent_ready; } && interactive; then
  echo "1Password: opening the app. Sign in, then in Settings > Developer turn on"
  echo "    \"Integrate with 1Password CLI\" and \"Use the SSH agent\""
  open -a 1Password || true
  pause
fi
op_ready || todo "In 1Password, turn on Settings > Developer > \"Integrate with 1Password CLI\""
ssh_agent_ready || todo "In 1Password, unlock the app and turn on Settings > Developer > \"Use the SSH agent\" (needed for \`dot push\`)"

# --- GitHub CLI: `gh auth token` only checks locally, no network ---
# No SSH key prompt: the keys come from 1Password
if ! gh auth token >/dev/null 2>&1; then
  if interactive; then
    echo "GitHub: signing in through your browser (the one-time code is copied for you)"
    gh auth login --hostname github.com --git-protocol ssh --skip-ssh-key --web --clipboard </dev/tty || true
  fi
  gh auth token >/dev/null 2>&1 || todo "Run \`gh auth login\` to sign in to GitHub"
fi

# --- Claude Code ---
if ! "$HOME/.local/bin/claude" auth status >/dev/null 2>&1 </dev/null; then
  if interactive; then
    echo "Claude Code: signing in through your browser"
    "$HOME/.local/bin/claude" auth login </dev/tty || true
  fi
  "$HOME/.local/bin/claude" auth status >/dev/null 2>&1 </dev/null || todo "Run \`claude\` to sign in to Claude Code"
fi

# --- Log out: last, since it closes everything ---
if [ "$logout_needed" = 1 ] && interactive; then
  printf 'Some settings only apply after logging out. Log out now? Save your work first. [y/N] '
  read -r answer </dev/tty || answer=""
  case "$answer" in
    [yY]*) if osascript -e 'tell application "System Events" to log out' >/dev/null; then logout_needed=0; fi ;;
  esac
fi

#!/bin/sh
# On a new Mac, run:
#   sh -c "$(curl -fsSL https://raw.githubusercontent.com/EstebanMartin/dotfiles/main/.config/setup.sh)"
#
# Safe to rerun: each step only changes what isn't already set up
set -eu

section() {
  printf '==> %s\n' "$1"
}

# True when someone is there to answer
interactive() {
  # /dev/tty instead of stdin, so it also works with `curl ... | sh`
  [ -t 1 ] && (: </dev/tty) 2>/dev/null
}

pause() {
  printf '    Press Enter when done: '
  read -r _ </dev/tty || true
}

# Add a step for the user to the list printed at the end
todo() {
  todos="$todos  - $1
"
}

print_summary() {
  status=$?
  if "$logout_needed"; then
    todo "Log out and back in, so the new macOS settings apply"
  fi
  if [ "$status" -ne 0 ]; then
    printf '\nSetup stopped early because of an error (see above).\n'
    printf 'Fix it and rerun: finished steps are skipped.\n'
  else
    printf '\nSetup finished.\n'
  fi
  if [ -n "$todos" ]; then
    printf '\nWhat you need to do:\n%s' "$todos"
  elif [ "$status" -eq 0 ]; then
    echo "Nothing else for you to do."
  fi
}
todos=""
logout_needed=false
trap print_summary EXIT # also runs when a step fails

# Write a macOS default if it differs, and set defaults_changed=true if so
set_default() {
  domain="$1" key="$2" type="$3" value="$4"

  # `defaults read` prints booleans as 1 and 0
  case "$type $value" in
    "-bool true") expected=1 ;;
    "-bool false") expected=0 ;;
    *) expected="$value" ;;
  esac

  if [ "$(defaults read "$domain" "$key" 2>/dev/null)" != "$expected" ]; then
    defaults write "$domain" "$key" "$type" "$value"
    echo "Set $domain $key = $value"
    defaults_changed=true
  fi
}

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ macOS                                                                      ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
section "macOS settings"

# --- Dock: auto-hide, on the left, no delay/animation -------------------------
defaults_changed=false
set_default com.apple.dock autohide -bool true
set_default com.apple.dock orientation -string left
set_default com.apple.dock autohide-delay -float 0
set_default com.apple.dock autohide-time-modifier -float 0
# No "recent apps" in the Dock
set_default com.apple.dock show-recents -bool false
# Don't reorder Spaces by recent use
set_default com.apple.dock mru-spaces -bool false
if "$defaults_changed"; then
  echo "Restarting the Dock"
  killall Dock
fi

# --- Appearance: switch between light and dark automatically ------------------
defaults_changed=false
set_default NSGlobalDomain AppleInterfaceStyleSwitchesAutomatically -bool true
if "$defaults_changed"; then
  # Clear the fixed style
  defaults delete NSGlobalDomain AppleInterfaceStyle 2>/dev/null || true
  logout_needed=true
fi

# --- Keyboard -----------------------------------------------------------------
# Fast key repeat, no accent popup, no autocorrect, smart quotes or smart dashes
defaults_changed=false
set_default NSGlobalDomain ApplePressAndHoldEnabled -bool false
set_default NSGlobalDomain KeyRepeat -int 2
set_default NSGlobalDomain InitialKeyRepeat -int 15
set_default NSGlobalDomain NSAutomaticSpellingCorrectionEnabled -bool false
set_default NSGlobalDomain NSAutomaticQuoteSubstitutionEnabled -bool false
set_default NSGlobalDomain NSAutomaticDashSubstitutionEnabled -bool false
if "$defaults_changed"; then logout_needed=true; fi

# --- Keyboard: Caps Lock acts as Control on the built-in keyboard -------------
# macOS stores this per keyboard: by alt_handler_id on Apple Silicon,
# by vendor and product on Intel
builtin_keyboard_id() {
  ioreg -r -c AppleHIDKeyboardEventDriverV2 -d 1 | awk -F' = ' '
    function print_id() {
      if (!builtin) return
      print (alt != "" ? "alt_handler_id-" alt : vendor "-" product "-0")
    }
    # Next keyboard
    /^\+-o/ { print_id(); builtin = 0; alt = vendor = product = "" }
    /"Built-In" = Yes/ { builtin = 1 }
    /"alt_handler_id" =/ { alt = $2 }
    /"VendorID" =/ { vendor = $2 }
    /"ProductID" =/ { product = $2 }
    END { print_id() }' | head -n 1
}
keyboard_id="$(builtin_keyboard_id)"
if [ -n "$keyboard_id" ]; then
  mapping_key="com.apple.keyboard.modifiermapping.$keyboard_id"
  caps_lock=$((0x700000039))
  control=$((0x7000000E4))
  from=HIDKeyboardModifierMappingSrc
  to=HIDKeyboardModifierMappingDst

  current="$(defaults -currentHost read -g "$mapping_key" 2>/dev/null |
    tr -d ' \n')"
  expected="({$to=$control;$from=$caps_lock;})"
  if [ "$current" != "$expected" ]; then
    # Saved setting, only read at login
    defaults -currentHost write -g "$mapping_key" -array "<dict>
      <key>$from</key><integer>$caps_lock</integer>
      <key>$to</key><integer>$control</integer>
    </dict>"

    # Current session, lost on restart
    keyboard='{"Built-In":1,"PrimaryUsagePage":1,"PrimaryUsage":6}'
    hidutil property --matching "$keyboard" --set "{\"UserKeyMapping\":[{
      \"$from\":$caps_lock,
      \"$to\":$control
    }]}" >/dev/null

    echo "Set Caps Lock to Control on the built-in keyboard"
  fi
fi

# --- Trackpad: tap to click ---------------------------------------------------
defaults_changed=false
# Built-in
set_default com.apple.AppleMultitouchTrackpad Clicking -bool true
# Magic Trackpad
set_default com.apple.driver.AppleBluetoothMultitouch.trackpad \
  Clicking -bool true
if "$defaults_changed"; then logout_needed=true; fi

# --- Finder -------------------------------------------------------------------
# Show hidden files, extensions and path bar; no .DS_Store on network/USB
defaults_changed=false
set_default com.apple.finder AppleShowAllFiles -bool true
set_default NSGlobalDomain AppleShowAllExtensions -bool true
set_default com.apple.finder ShowPathbar -bool true
set_default com.apple.desktopservices DSDontWriteNetworkStores -bool true
set_default com.apple.desktopservices DSDontWriteUSBStores -bool true
if "$defaults_changed"; then
  echo "Restarting Finder"
  killall Finder
fi

# --- Touch ID for sudo (not inside tmux, which still asks for the password) ---
# Kept across macOS updates, unlike /etc/pam.d/sudo
SUDO_LOCAL=/etc/pam.d/sudo_local
if ! grep -qs '^auth.*pam_tid.so' "$SUDO_LOCAL"; then
  echo "Turning on Touch ID for sudo (asks for your Mac password)"
  echo "auth sufficient pam_tid.so" | sudo tee -a "$SUDO_LOCAL" >/dev/null
fi

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ Homebrew                                                                   ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
section "Homebrew"

# --- Install ------------------------------------------------------------------
if ! command -v brew >/dev/null 2>&1 &&
  [ ! -x /opt/homebrew/bin/brew ] && [ ! -x /usr/local/bin/brew ]; then
  echo "Installing Homebrew (asks for your Mac password)..."
  sudo -v # ask now, because NONINTERACTIVE can't
  NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL \
    https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi

# --- Configure: make brew available in this session ---------------------------
if [ -x /opt/homebrew/bin/brew ]; then # Apple Silicon
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [ -x /usr/local/bin/brew ]; then # Intel
  eval "$(/usr/local/bin/brew shellenv)"
fi

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ Packages                                                                   ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
# Only installs what's missing; doesn't upgrade the rest
section "Packages"

# Don't list every new package after an update
export HOMEBREW_NO_UPDATE_REPORT_NEW=1
export HOMEBREW_NO_ENV_HINTS=1
brew bundle --quiet --no-upgrade --file=- <<'EOF'
# --- Dotfiles -----------------------------------------------------------------
brew "git" # newer than the one bundled with macOS
brew "git-lfs"

# --- Shell and terminal -------------------------------------------------------
brew "fish"
brew "tmux"
brew "fzf"
cask "ghostty"
cask "font-iosevka" # Iosevka Term is used in ~/.config/ghostty/config

# --- Neovim -------------------------------------------------------------------
brew "neovim"
brew "ripgrep"         # fzf-lua's live_grep_native (<leader>fg)
brew "tree-sitter-cli" # nvim-treesitter builds parsers with it

# Language servers (vim.lsp.enable in plugin/nvim-lspconfig.lua)
brew "efm-langserver"
brew "fish-lsp"
brew "lua-language-server"
brew "yaml-language-server"

# Used by ftplugin/json.lua, lua/bruno/ and lua/opencollection/
brew "jq"
brew "bruno-cli"
brew "node"
npm "fixjson"

# --- Go -----------------------------------------------------------------------
brew "go"
brew "gopls"         # language server
brew "delve"         # debugger for nvim-dap-go
brew "golangci-lint" # linter that efm runs

# 1Password: holds the SSH keys
cask "1password" unless File.exist?("/Applications/1Password.app")
cask "1password-cli" # resolves Bruno secrets

# --- Other tools --------------------------------------------------------------
brew "gh"         # config in ~/.config/gh
brew "mycli"      # MySQL client; config in ~/.myclirc
brew "typescript" # `tsc -p <mod>` type-checks ~/.config/claude/mods
EOF

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ Dotfiles                                                                   ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
# Git dir in ~/.dotfiles, with $HOME as the work tree
section "Dotfiles"

DOTFILES_DIR="$HOME/.dotfiles"
DOTFILES_BACKUP="$HOME/.dotfiles-backup"

dot() {
  git --git-dir="$DOTFILES_DIR" --work-tree="$HOME" "$@"
}

# --- Install ------------------------------------------------------------------
# First run only; after that, sync with `dot pull` (alias in config.fish)
if [ ! -d "$DOTFILES_DIR" ]; then
  echo "Installing the dotfiles..."
  download="$(mktemp -d)"
  # HTTPS works before the SSH keys are set up
  git clone --separate-git-dir="$download/git" \
    https://github.com/EstebanMartin/dotfiles.git "$download/files"
  rm "$download/files/.git" # only points to the git dir

  # Copy into $HOME, moving the files it replaces to the backup folder
  rsync -rl --checksum --backup --backup-dir="$DOTFILES_BACKUP" \
    "$download/files/" "$HOME/"
  if [ -d "$DOTFILES_BACKUP" ]; then
    todo "Check $DOTFILES_BACKUP: your previous config files were moved there"
  fi

  # Last, so an interrupted install is retried
  mv "$download/git" "$DOTFILES_DIR"
fi
dot remote set-url --push origin git@github.com:EstebanMartin/dotfiles.git

# --- Configure: hide the rest of $HOME from `dot status` ----------------------
dot config status.showUntrackedFiles no

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ Fish                                                                       ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
# Shell config itself lives in the dotfiles: ~/.config/fish/config.fish
section "Fish shell"

# --- Configure: set as default shell ------------------------------------------
FISH_PATH="$(brew --prefix)/bin/fish"
if ! grep -qx "$FISH_PATH" /etc/shells; then
  echo "Adding fish to /etc/shells (may ask for your Mac password)"
  echo "$FISH_PATH" | sudo tee -a /etc/shells >/dev/null
fi
# $SHELL can be stale, so ask macOS for the real login shell
LOGIN_SHELL="$(dscl . -read "/Users/$(id -un)" UserShell | awk '{print $2}')"
if [ "$LOGIN_SHELL" != "$FISH_PATH" ]; then
  echo "Making fish your default shell (may ask for your Mac password)"
  sudo chsh -s "$FISH_PATH" "$(id -un)" # sudo reuses the password typed earlier
  todo "Open a new terminal window to start using fish"
fi

# --- Configure: no "Last login" message ---------------------------------------
touch "$HOME/.hushlogin"

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ Nvim.app                                                                   ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
# Opens files from Finder in nvim inside Ghostty
section "Nvim.app"

NVIM_APP="$HOME/Applications/Nvim.app"
NVIM_APP_SRC="$HOME/.config/scripts/applescript/nvim-app.applescript"
NVIM_PATH="$(command -v nvim)"
info_plist="$NVIM_APP/Contents/Info.plist"
resources="$NVIM_APP/Contents/Resources"
plist_buddy=/usr/libexec/PlistBuddy
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

# Rebuild only when the source or nvim's path changes
source_hash="$({ cat "$NVIM_APP_SRC"; echo "$NVIM_PATH"; } |
  shasum | cut -d' ' -f1)"
built_hash="$("$plist_buddy" -c "Print :NvimAppHash" "$info_plist" \
  2>/dev/null || true)"
if [ "$built_hash" != "$source_hash" ]; then
  echo "Building $NVIM_APP..."
  mkdir -p "$HOME/Applications"
  rm -rf "$NVIM_APP"
  sed "s|@NVIM@|$NVIM_PATH|" "$NVIM_APP_SRC" | osacompile -o "$NVIM_APP"

  # Show up in Finder's "Open With" for any file
  "$plist_buddy" \
    -c "Add :CFBundleIdentifier string com.eramirezq.nvim" \
    -c "Set :CFBundleDocumentTypes:0:CFBundleTypeRole Editor" \
    -c "Add :CFBundleDocumentTypes:0:LSItemContentTypes array" \
    -c "Add :CFBundleDocumentTypes:0:LSItemContentTypes:0 string public.text" \
    -c "Add :CFBundleDocumentTypes:0:LSItemContentTypes:1 string public.data" \
    "$info_plist"

  # Replace the default droplet icon with Neovim's logo
  nvim_logo="$(brew --prefix)/share/icons/hicolor/128x128/apps/nvim.png"
  sips -s format icns -z 512 512 "$nvim_logo" \
    --out "$resources/nvim.icns" >/dev/null
  "$plist_buddy" -c "Delete :CFBundleIconName" "$info_plist" 2>/dev/null || true
  "$plist_buddy" -c "Set :CFBundleIconFile nvim" "$info_plist"
  rm -f "$resources/Assets.car" "$resources/droplet.icns"

  # After the steps above, so a failed build is retried on the next run
  "$plist_buddy" -c "Add :NvimAppHash string $source_hash" "$info_plist"

  # The edits above broke the signature
  codesign --force --sign - "$NVIM_APP" 2>/dev/null
  # Tell Finder about the app
  "$lsregister" -f "$NVIM_APP"
  echo "Built $NVIM_APP"
fi

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ Claude Code                                                                ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
section "Claude Code"

CLAUDE="$HOME/.local/bin/claude"

# --- Install: native installer (auto-updates in the background) ---------------
if [ ! -x "$CLAUDE" ]; then
  echo "Installing Claude Code..."
  /bin/bash -c "$(curl -fsSL https://claude.ai/install.sh)"
fi

# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ Finishing up                                                               ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
# Sign-ins that need the user; unfinished ones go to the final list
section "Finishing up"

# --- 1Password: first, because the sign-ins below may need passwords from it --
onepassword_cli_ready() {
  [ -n "$(op account list 2>/dev/null </dev/null || true)" ]
}
ssh_agent_ready() {
  containers="$HOME/Library/Group Containers"
  socket="$containers/2BUA8C4S2C.com.1password/t/agent.sock"
  SSH_AUTH_SOCK="$socket" ssh-add -l >/dev/null 2>&1
}
if ! { onepassword_cli_ready && ssh_agent_ready; } && interactive; then
  echo "1Password: opening the app. Sign in, then in Settings > Developer"
  echo "    turn on \"Integrate with 1Password CLI\" and \"Use the SSH agent\""
  open -a 1Password || true
  pause
fi
turn_on="In 1Password, turn on Settings > Developer >"
onepassword_cli_ready ||
  todo "$turn_on \"Integrate with 1Password CLI\""
ssh_agent_ready ||
  todo "$turn_on \"Use the SSH agent\", and unlock the app (for \`dot push\`)"

# --- GitHub CLI ---------------------------------------------------------------
github_signed_in() {
  gh auth token >/dev/null 2>&1
}
if ! github_signed_in; then
  if interactive; then
    echo "GitHub: signing in through your browser (the code is copied for you)"
    # Skip the SSH key prompt: the keys come from 1Password
    gh auth login --hostname github.com --git-protocol ssh \
      --skip-ssh-key --web --clipboard </dev/tty || true
  fi
  github_signed_in || todo "Run \`gh auth login\` to sign in to GitHub"
fi

# --- Claude Code --------------------------------------------------------------
claude_signed_in() {
  "$CLAUDE" auth status >/dev/null 2>&1 </dev/null
}
if ! claude_signed_in; then
  if interactive; then
    echo "Claude Code: signing in through your browser"
    "$CLAUDE" auth login </dev/tty || true
  fi
  claude_signed_in || todo "Run \`claude\` to sign in to Claude Code"
fi

# --- Log out: last, since it closes everything --------------------------------
if "$logout_needed" && interactive; then
  printf 'Some settings only apply after logging out. Save your work first.\n'
  printf 'Log out now? [y/N] '
  read -r answer </dev/tty || answer=""
  case "$answer" in
    [yY]*)
      if osascript -e 'tell application "System Events" to log out' >/dev/null
      then
        logout_needed=false
      fi
      ;;
  esac
fi

-- Run before sharing the main display: moves its windows to the other display
-- and fills it, using "Move to ..." and "Fill" in each app's Window menu
-- Terminals and editors stay
use framework "AppKit"
use scripting additions

set skipApps to {"Ghostty", "Terminal", "WezTerm", "Kitty", ¬
	"Bruno", "Code", "Cursor"}

set allScreens to current application's NSScreen's screens()
set mainFrame to (allScreens's objectAtIndex:0)'s frame()
set {mainW, mainH} to item 2 of mainFrame

tell application "System Events"
	repeat with proc in (every process whose visible is true)
		if name of proc is not in skipApps then
			-- raising a window reorders the list, so search again each time
			-- moved windows leave the main display, so this always ends
			repeat (count of windows of proc) times
				set i to my firstWindowOnMain(proc, mainW, mainH)
				if i is 0 then exit repeat
				try
					set frontmost of proc to true
					perform action "AXRaise" of window i of proc
					tell menu "Window" of menu bar 1 of proc
						-- one Apple Event for every name; a `whose` filter costs one round trip per menu item
						set itemNames to name of every menu item
						set moved to false
						repeat with j from 1 to count of itemNames
							set itemName to item j of itemNames
							-- separators have no name
							if itemName is not missing value and itemName starts with "Move to" then
								click menu item j
								set moved to true
								exit repeat
							end if
						end repeat
						if not moved then error "no Move to item"
						click menu item "Fill"
					end tell
				on error -- app without a Window menu, or without these items
					exit repeat
				end try
			end repeat
		end if
	end repeat
end tell

-- Index of proc's first window on the main display (by its top-left corner),
-- 0 if none
-- Fetches every position in one Apple Event instead of one per window
on firstWindowOnMain(proc, mainW, mainH)
	tell application "System Events"
		try
			set positions to position of every window of proc
		on error
			return 0
		end try
	end tell
	repeat with i from 1 to count of positions
		set p to item i of positions
		if class of p is list then
			set {wx, wy} to p
			if wx >= 0 and wx < mainW and wy >= 0 and wy < mainH then return i
		end if
	end repeat
	return 0
end firstWindowOnMain

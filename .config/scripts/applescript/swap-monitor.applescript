-- Move the frontmost window to the other display through its app's Window menu ("Move to …" / "Move Window to …").
tell application "System Events"
	set proc to first application process whose frontmost is true
	if not (exists menu bar item "Window" of menu bar 1 of proc) then
		error "" & (name of proc) & " has no Window menu."
	end if
	tell menu "Window" of menu bar item "Window" of menu bar 1 of proc
		-- one Apple event for every name; a `whose` filter costs one round trip per menu item
		set itemNames to name of every menu item
		repeat with i from 1 to count of itemNames
			set itemName to item i of itemNames
			-- separators have no name
			if itemName is not missing value then
				if itemName starts with "Move to" or itemName starts with "Move Window" then
					click menu item i
					return
				end if
			end if
		end repeat
	end tell
	error "No \"Move to …\" item in the Window menu of " & (name of proc) & " (only one display?)."
end tell

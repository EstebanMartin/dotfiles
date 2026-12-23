-- Focus the first tab whose URL starts with the given URL in the default browser, or open it there.
-- usage: osascript focus-or-open-url.applescript <url>
on run argv
	local targetURL, bundleID, w, urls, tabIndex
	if (count of argv) is 0 then return
	set targetURL to item 1 of argv
	
	-- no https handler entry means the default browser was never changed, i.e. Safari
	-- (defaults+grep is ~200ms faster than asking NSWorkspace through AppleScriptObjC)
	set bundleID to do shell script "defaults read ~/Library/Preferences/com.apple.LaunchServices/com.apple.launchservices.secure LSHandlers 2>/dev/null | grep -B2 'LSHandlerURLScheme = https;' | grep LSHandlerRoleAll | awk -F'\"' '{print $2}'"
	if bundleID is "" then set bundleID to "com.apple.safari"
	
	-- a browser that isn't running has no tabs to search, and telling it anything would launch it
	if application id bundleID is running then
		try -- e.g. Automation permission denied (-1743): fall through to opening the URL
			if bundleID is "com.apple.safari" then
				tell application id "com.apple.safari"
					repeat with w in windows
						try -- one Apple Event per window instead of one per tab
							set urls to URL of tabs of w
						on error -- windows without tabs (e.g. Settings)
							set urls to {}
						end try
						set tabIndex to my indexOfURL(urls, targetURL)
						if tabIndex > 0 then
							set miniaturized of w to false
							set current tab of w to tab tabIndex of w
							set index of w to 1
							activate
							return
						end if
					end repeat
				end tell
			else if bundleID is in {"com.google.chrome", "com.vivaldi.vivaldi", "com.brave.browser", "com.microsoft.edgemac"} then
				-- Chromium browsers share one scripting dictionary; Brave's is used so Chrome need not be installed
				using terms from application "Brave Browser"
					tell application id bundleID
						repeat with w in windows
							try -- one Apple Event per window instead of one per tab
								set urls to URL of tabs of w
							on error -- windows without tabs (e.g. Settings)
								set urls to {}
							end try
							set tabIndex to my indexOfURL(urls, targetURL)
							if tabIndex > 0 then
								set minimized of w to false
								set active tab index of w to tabIndex
								set index of w to 1
								activate
								return
							end if
						end repeat
					end tell
				end using terms from
			end if
		end try
	end if
	
	do shell script "open -b " & quoted form of bundleID & " " & quoted form of targetURL
end run

-- Index of the first URL in urls that starts with prefix, 0 if none (Safari reports blank tabs as missing value)
on indexOfURL(urls, prefix)
	repeat with i from 1 to count of urls
		set u to item i of urls
		if u is not missing value and u starts with prefix then return i
	end repeat
	return 0
end indexOfURL

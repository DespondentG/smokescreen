set launcher to POSIX path of (path to resource "smokescreen.sh")
display notification "Connecting to your phone…" with title "SmokeScreen"
set r to do shell script "/bin/bash " & quoted form of launcher
if r starts with "ERROR: " then
	activate
	display dialog (text 8 thru -1 of r) with title "SmokeScreen" buttons {"OK"} default button "OK" with icon caution
else if r contains ": " then
	display notification (text ((offset of ": " in r) + 2) thru -1 of r) with title "SmokeScreen"
end if

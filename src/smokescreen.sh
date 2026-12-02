#!/bin/bash
# SmokeScreen launcher: finds the Android phone (the fixed Wi-Fi port 5555
# first, then Wireless debugging, then USB), wakes it so the mirror shows
# a live screen, keeps the phone's own display dark, and starts scrcpy.
# Prints one status line for the app to show.

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
CONF_DIR="$HOME/.config/smokescreen"
IP_FILE="$CONF_DIR/ip"
ADDR_FILE="$CONF_DIR/last-wireless"   # last Wireless debugging ip:port that worked
TIMEOUT_FILE="$CONF_DIR/original-screen-timeout"
LOG="$HOME/Library/Logs/SmokeScreen.log"
SESSION_TIMEOUT_S=1800   # phone stays awake up to 30 min idle while mirrored
# Phone layout size while mirrored. "auto" = the exact shape of your Mac's
# full-screen area (below the notch), so full screen fills edge to edge.
# Or set e.g. "1812x2176" (Z Fold5 unfolded), or "" for the phone's own size.
MIRROR_SIZE="auto"
if [ "$MIRROR_SIZE" = "auto" ]; then
  MIRROR_SIZE=$(osascript -l JavaScript -e 'ObjC.import("AppKit"); var s=$.NSScreen.mainScreen;
    var f=s.frame, k=s.backingScaleFactor, t=0; try { t=s.safeAreaInsets.top } catch (e) {}
    Math.round(f.size.width*k)+"x"+Math.round((f.size.height-t)*k)' 2>/dev/null)
  [[ "$MIRROR_SIZE" =~ ^[0-9]+x[0-9]+$ ]] || MIRROR_SIZE="1812x2176"
fi
IME_FILE="$CONF_DIR/original-show-ime-with-hard-keyboard"
SCRCPY_OPTS=(--turn-screen-off --power-off-on-close --screen-off-timeout="$SESSION_TIMEOUT_S"
             --keyboard=uhid --window-title "SmokeScreen")

mkdir -p "$CONF_DIR"
exec 2>>"$LOG"
log() { echo "$(date '+%F %T') $*" >>"$LOG"; }

command -v adb >/dev/null && command -v scrcpy >/dev/null || {
  echo "ERROR: scrcpy or adb is missing. Run: brew install scrcpy && brew install --cask android-platform-tools"
  exit 1
}

if pgrep -x scrcpy >/dev/null; then
  echo "ALREADY: Your phone is already on SmokeScreen."
  exit 0
fi

# Fresh adb server owned by this app, so macOS lets it reach the home network.
adb kill-server >/dev/null 2>&1
adb start-server >/dev/null 2>&1

# Run a command but give up after N seconds. adb connect to an address that's
# gone (phone off the network) otherwise waits about 75 s, freezing the app.
limit() { local secs=$1; shift; "$@" & local p=$!; (sleep "$secs"; kill $p) 2>/dev/null & local w=$!
  wait $p 2>/dev/null; local rc=$?; { kill $w; wait $w; } 2>/dev/null; return $rc; }

online() { adb devices | awk -v s="$1" 'NR>1 && $1==s && $2=="device"{f=1} END{exit !f}'; }
usb_serial() { adb devices | awk 'NR>1 && $2=="device" && $1 !~ /:/ && $1 !~ /_adb-tls/ {print $1; exit}'; }

start_mirror() {  # $1 = serial, $2 = message
  # Clean up after older SmokeScreen versions that changed the timeout themselves.
  if [ -s "$TIMEOUT_FILE" ]; then
    adb -s "$1" shell settings put system screen_off_timeout "$(cat "$TIMEOUT_FILE")" >/dev/null 2>&1
    rm -f "$TIMEOUT_FILE"
  fi
  # Remember the phone's own "show on-screen keyboard with a physical keyboard"
  # setting (unless a previous session didn't get to restore it).
  local ime_orig
  if [ -s "$IME_FILE" ]; then
    ime_orig=$(cat "$IME_FILE")
  else
    ime_orig=$(adb -s "$1" shell settings get secure show_ime_with_hard_keyboard 2>/dev/null | tr -d '\r')
    [[ "$ime_orig" =~ ^[01]$ ]] || ime_orig=1
    echo "$ime_orig" >"$IME_FILE"
  fi
  # Your Mac keyboard acts as a physical keyboard (--keyboard=uhid), so hide the
  # phone's on-screen keyboard while mirroring.
  adb -s "$1" shell settings put secure show_ime_with_hard_keyboard 0 >/dev/null 2>&1

  # Lay the phone out at the unfolded size, even when it's folded, so the
  # mirror is wide instead of the narrow cover-screen shape.
  [ -n "$MIRROR_SIZE" ] && adb -s "$1" shell wm size "$MIRROR_SIZE" >/dev/null 2>&1

  # scrcpy wakes the phone on start, keeps its own panel dark, and restores the
  # phone's normal screen timeout when the window closes.
  nohup scrcpy -s "$1" "${SCRCPY_OPTS[@]}" >>"$LOG" 2>&1 </dev/null &
  local pid=$!
  log "mirroring $1 (pid $pid) at ${MIRROR_SIZE:-native} size"

  # When the window closes, put the phone's screen size and keyboard setting
  # back to normal. Keeps retrying for 10 minutes in case Wi-Fi dropped.
  local restore="settings put secure show_ime_with_hard_keyboard $ime_orig"
  [ -n "$MIRROR_SIZE" ] && restore="wm size reset && $restore"
  nohup bash -c "while kill -0 $pid 2>/dev/null; do sleep 2; done
    for i in \$(seq 1 120); do
      if adb -s '$1' shell '$restore' >/dev/null 2>&1; then
        rm -f '$IME_FILE'
        echo \"\$(date '+%F %T') session ended, phone settings restored\" >>'$LOG'; exit 0
      fi
      adb connect '$1' >/dev/null 2>&1; sleep 5
    done
    echo \"\$(date '+%F %T') could not restore phone settings; reopen and close SmokeScreen\" >>'$LOG'" \
    >/dev/null 2>&1 </dev/null &
  echo "$2"
  exit 0
}

# Switch the phone's adb to the fixed Wi-Fi port 5555 (lasts until the phone
# restarts), so next time SmokeScreen can connect straight to ip:5555 without
# hunting for Wireless debugging's random port. Prints the serial to use.
fixed_port() {  # $1 = serial that is online now
  local s=$1 ip
  case "$s" in *:5555) echo "$s"; return ;; esac
  case "$s" in *:*) ip=${s%:*} ;;
    *) ip=$(adb -s "$s" shell ip -f inet addr show wlan0 2>/dev/null | awk '/inet /{sub(/\/.*/,"",$2); print $2; exit}') ;;
  esac
  if [ "$(adb -s "$s" shell getprop service.adb.tcp.port 2>/dev/null | tr -d '\r')" != 5555 ]; then
    adb -s "$s" tcpip 5555 >/dev/null 2>&1   # restarts adb on the phone
    sleep 2
    log "switched $s to fixed port 5555"
  fi
  case "$s" in *:*) ;; *) limit 8 adb -s "$s" wait-for-device >/dev/null 2>&1; echo "$s"; return ;; esac
  limit 4 adb connect "$ip:5555" >>"$LOG" 2>&1
  if online "$ip:5555"; then echo "$ip:5555"; return; fi
  limit 4 adb connect "$s" >>"$LOG" 2>&1   # fall back to the original connection
  echo "$s"
}
go() { start_mirror "$(fixed_port "$1")" "$2"; }

# If the cable is plugged in, make sure Wireless debugging is on for next time.
usb=$(usb_serial)
if [ -n "$usb" ]; then
  adb -s "$usb" shell settings put global adb_wifi_enabled 1 >/dev/null 2>&1
  ip=$(adb -s "$usb" shell ip -f inet addr show wlan0 2>/dev/null | awk '/inet /{sub(/\/.*/,"",$2); print $2; exit}')
  [ -n "$ip" ] && echo "$ip" >"$IP_FILE"
  log "USB $usb plugged in, Wi-Fi IP $ip, Wireless debugging switched on"
fi

# Run a dns-sd query for N seconds (dns-sd never exits on its own).
dnssd() { local secs=$1; shift; (dns-sd "$@" & p=$!; sleep "$secs"; kill $p) 2>/dev/null; }

# Find the phone's Wireless debugging address using macOS Bonjour.
find_wireless() {
  local inst res host port ip
  inst=$(dnssd 2 -B _adb-tls-connect._tcp local. | awk '/^ *[0-9].* Add /{print $NF; exit}')
  [ -z "$inst" ] && return 1
  res=$(dnssd 2 -L "$inst" _adb-tls-connect._tcp local. | grep -o 'reached at [^ ]*' | head -1)
  host=$(echo "$res" | sed -E 's/^reached at (.*):[0-9]+$/\1/')
  port=$(echo "$res" | grep -oE '[0-9]+$')
  [ -z "$port" ] && return 1
  ip=$(dnssd 2 -G v4 "$host" | awk '/^ *[0-9].* Add /{print $(NF-1); exit}')
  [ -z "$ip" ] && ip=$(cat "$IP_FILE" 2>/dev/null)
  [ -n "$ip" ] && echo "$ip:$port"
}

# 0) Fixed port 5555, set up by an earlier session (until the phone restarts).
ip=$(cat "$IP_FILE" 2>/dev/null)
if [ -n "$ip" ]; then
  limit 4 adb connect "$ip:5555" >>"$LOG" 2>&1
  online "$ip:5555" && start_mirror "$ip:5555" "OK_WIFI: Your phone is on SmokeScreen."
fi

# 1) Wireless debugging: the phone announces itself on the network (port changes each time).
for attempt in 1 2; do
  addr=$(find_wireless)
  if [ -n "$addr" ]; then
    log "found Wireless debugging at $addr"
    found_untrusted=1
    limit 4 adb connect "$addr" >>"$LOG" 2>&1
    if online "$addr"; then
      echo "${addr%:*}" >"$IP_FILE"
      echo "$addr" >"$ADDR_FILE"
      go "$addr" "OK_WIFI: Your phone is on SmokeScreen."
    fi
  fi
  sleep 1
done

# 1b) The phone sometimes stops announcing itself (often while its screen is off)
# even though Wireless debugging is still on at the same port. Try the last
# address that worked.
last=$(cat "$ADDR_FILE" 2>/dev/null)
if [ -n "$last" ] && [ "$last" != "$addr" ]; then
  limit 4 adb connect "$last" >>"$LOG" 2>&1
  if online "$last"; then
    log "phone not announcing itself; reconnected to last address $last"
    echo "${last%:*}" >"$IP_FILE"
    go "$last" "OK_WIFI: Your phone is on SmokeScreen."
  fi
fi

# 2) USB cable.
usb=$(usb_serial)
[ -n "$usb" ] && go "$usb" "OK_USB: Your phone is on SmokeScreen (over the USB cable)."

if [ -n "$found_untrusted" ]; then
  echo "ERROR: Your phone is on Wi-Fi but no longer trusts this Mac (this happens after a restart if Always allow wasn't ticked). Plug the phone in with USB once, tap Allow and tick Always allow from this computer, then open SmokeScreen again."
  exit 1
fi

if adb devices | grep -q unauthorized; then
  echo "ERROR: Your phone is asking to allow debugging. Tap Allow on the phone (tick Always allow), then open SmokeScreen again."
  exit 1
fi

echo "ERROR: Couldn't find your phone. On the phone, swipe down from the top and tap Wireless debugging, then open SmokeScreen again. Make sure the phone is on the same Wi-Fi as your Mac."
exit 1

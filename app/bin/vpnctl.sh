#!/bin/sh
#
# vpnctl.sh - the engine of VPN+.
#
# The interface runs it as root through the Homebrew Channel service, and the
# boot hook runs it when the TV starts. Every command except "boot" ends by
# printing the current status as key=value lines, which js/backend.js parses.
#
# It must stay compatible with BusyBox ash and the few tools found on webOS.
# The VPN_* variables only exist so that tests can redirect paths.
#
# SPDX-License-Identifier: GPL-3.0-or-later

PATH=$PATH:/usr/sbin:/sbin:/usr/bin:/bin

APPS=/media/developer/apps/usr/palm/applications
APP=${VPN_APP:-$APPS/io.github.vaerik24.vpnplus}
BIN=${VPN_BIN:-$APP/res/openvpn}

STORE=${VPN_STORE:-/var/lib/webosbrew/vpn}   # survives reinstalling the app
PROFILES=$STORE/profiles
HOOK=${VPN_INITD:-/var/lib/webosbrew/init.d}/vpn-autostart

LOG=${VPN_LOG:-/tmp/lgtv-vpn.log}            # OpenVPN's own log
LAUNCH_LOG=$LOG.out                          # why OpenVPN could not start
LINK=$LOG.link                              # "on" while the tunnel is up
WANTED=$LOG.wanted                           # exists while the user wants the VPN up
MGMT_PORT=7505

# ---------------------------------------------------------------- helpers

running() { pidof openvpn >/dev/null 2>&1; }

# get KEY DEFAULT / put KEY VALUE: one small file per setting
get() { if [ -s "$STORE/$1" ]; then cat "$STORE/$1"; else echo "$2"; fi; }
put() { echo "$2" > "$STORE/$1"; }

list_profiles() { (cd "$PROFILES" 2>/dev/null && ls -1 *.ovpn 2>/dev/null); }

# The selected profile, or the first one if none was selected
current_profile() {
  name=$(get last "")
  if [ -z "$name" ] || [ ! -f "$PROFILES/$name" ]; then name=$(list_profiles | head -n 1); fi
  echo "$name"
}

# Ask OpenVPN's management interface. nc has no timeout option on webOS, so
# the pause leaves OpenVPN time to answer before we hang up.
management() {
  { echo "$1"; sleep 1; echo exit; } | nc 127.0.0.1 $MGMT_PORT 2>/dev/null | tr -d '\r'
}

# ---------------------------------------------------------------- app icon

# Show the green icon in the TV's app list while connected. The two states use
# different files, so that the TV cannot keep showing a cached picture.
update_icon() {
  tries=0
  while [ $tries -lt 15 ]; do
    link=$(cat "$LINK" 2>/dev/null)       # read every time: it may have changed
    if [ "$link" = on ]; then suffix=-on; else suffix=; fi
    if luna-send -n 1 -f luna://com.webos.applicationManager/updateLaunchPoint \
      "{\"launchPointId\":\"${APP##*/}_default\",\"icon\":\"$APP/icon$suffix.png\",\"largeIcon\":\"$APP/largeIcon$suffix.png\"}" 2>/dev/null |
      grep -q '"returnValue": *true'; then return 0; fi
    tries=$((tries + 1))                  # early in startup, the TV may not be ready
    sleep 1
  done
}

# set_link on|off: OpenVPN calls this through --up and --down, and waits for it
set_link() {
  echo "$1" > "$LINK"
  [ "$(get icon unknown)" = "$1" ] && return
  put icon "$1"        # first, so that repeated calls do not pile up
  update_icon </dev/null >/dev/null 2>&1 &
}

# ---------------------------------------------------------------- status

# Turn what OpenVPN logged into a short code that the interface can translate
error_code() {
  if [ ! -f "$LOG" ]; then
    [ -s "$LAUNCH_LOG" ] && echo bin
  elif grep -q 'AUTH_FAILED' "$LOG"; then echo auth
  elif grep -qE "can't ask for|auth-user-pass.*fails|Auth username is empty" "$LOG"; then echo noauth
  elif grep -qE 'Options error|Error opening configuration' "$LOG"; then echo options
  elif grep -qE 'Cannot (open|allocate) TUN|Cannot ioctl' "$LOG"; then echo tun
  elif grep -qE 'TLS (handshake|key negotiation) failed|Server poll timeout|Cannot resolve' "$LOG"; then echo unreachable
  fi
}

# Address of the VPN server inside the tunnel, given the TV's own address.
# OpenVPN sends it as "route-gateway", or as a lone host route in net30 mode.
gateway() {
  reply=$(grep 'PUSH_REPLY' "$LOG" 2>/dev/null | tail -n 1 | tr "'," '\n\n')
  gw=$(echo "$reply" | sed -n 's/^route-gateway \([0-9.]*\)$/\1/p' | head -n 1)
  [ -n "$gw" ] || gw=$(echo "$reply" | sed -n 's/^route \([0-9.]*\)$/\1/p' | head -n 1)
  # No log when another app started the VPN: servers use the first address
  [ -n "$gw" ] || gw=$(echo "$1" | sed -n 's/^\([0-9]*\.[0-9]*\.[0-9]*\)\.[0-9]*$/\1.1/p')
  echo "$gw"
}

print_status() {
  state=DISCONNECTED since='' ip='' error=''
  if running; then
    state=CONNECTING
    # Example: 1766439365,CONNECTED,SUCCESS,10.8.0.6,203.0.113.10,1194,,
    line=$(management state | grep -E '^[0-9]+,[A-Z_]+' | tail -n 1)
    if [ -n "$line" ]; then
      since=$(echo "$line" | cut -d, -f1)
      state=$(echo "$line" | cut -d, -f2)
      ip=$(echo "$line" | cut -d, -f4)
    fi
    [ "$state" = CONNECTED ] || error=$(error_code)
  elif [ -f "$WANTED" ]; then
    error=$(error_code)
    [ -n "$error" ] || error=stopped
  fi

  # Catch up if OpenVPN could not tell, for example after a power cut
  if [ "$state" = CONNECTED ]; then set_link on; else set_link off; fi

  echo "root=$(id -u)"
  echo "state=$state"
  echo "error=$error"
  case "$error" in
    bin) echo "message=$(tail -n 1 "$LAUNCH_LOG" | sed 's#^/[^ ]*/##')" ;;
    stopped) echo "message=$(tail -n 1 "$LOG" 2>/dev/null)" ;;
  esac
  if [ "$state" = CONNECTED ]; then
    echo "ip=$ip"
    echo "gateway=$(gateway "$ip")"
    echo "age=$(($(date +%s) - since))"
    echo "rx=$(cat /sys/class/net/tun0/statistics/rx_bytes 2>/dev/null)"
    echo "tx=$(cat /sys/class/net/tun0/statistics/tx_bytes 2>/dev/null)"
  fi
  echo "profile=$(current_profile)"
  if [ "$(readlink "$HOOK")" = "$APP/bin/autostart.sh" ]; then echo autostart=on; else echo autostart=off; fi
  echo "notify=$(get notify on)"
  echo "theme=$(get theme auto)"
  echo "lang=$(get lang auto)"
  list_profiles | sed 's/^/item=/'
}

# ---------------------------------------------------------------- connection

# Check that the OpenVPN program really starts here, and note the reason if not
openvpn_works() {
  chmod 755 "$BIN" 2> "$LAUNCH_LOG"
  "$BIN" --version > "$LAUNCH_LOG" 2>&1 </dev/null
  grep -q '^OpenVPN 2' "$LAUNCH_LOG" || return 1
  rm -f "$LAUNCH_LOG"
}

# File holding the user name and password for a profile, or nothing if the
# profile needs none or already names a file that exists
credentials_for() {
  grep -qE '^[[:space:]]*auth-user-pass' "$PROFILES/$1" || return
  named=$(sed -n 's/^[[:space:]]*auth-user-pass[[:space:]]*//p' "$PROFILES/$1" | head -n 1 | tr -d '\r"')
  if [ -n "$named" ] && (cd "$PROFILES" && [ -f "$named" ]); then return; fi
  for file in "$PROFILES/${1%.ovpn}.auth" "$PROFILES/auth.txt"; do
    if [ -f "$file" ]; then echo "$file"; return; fi
  done
}

connect() {
  running && return 0
  profile=$(current_profile)
  [ -n "$profile" ] || return 1
  : > "$WANTED"
  rm -f "$LOG" "$LAUNCH_LOG"
  openvpn_works || return 1

  # Given before --config, so a profile can override them: give up quickly on
  # a silent server and try again, waiting up to a minute between attempts;
  # accept servers that still use AES-CBC.
  set -- --log "$LOG" --verb 3 --server-poll-timeout 8 --connect-retry 1 60 --tls-timeout 1 \
    --data-ciphers AES-256-GCM:AES-128-GCM:CHACHA20-POLY1305:AES-256-CBC:AES-128-CBC \
    --data-ciphers-fallback AES-256-CBC \
    --cd "$PROFILES" --config "$PROFILES/$profile"

  credentials=$(credentials_for "$profile")
  [ -z "$credentials" ] || set -- "$@" --auth-user-pass "$credentials"

  # A server with a public address may announce its own network as a VPN route.
  # Its own packets would then loop into the tunnel, so pin the way to reach it.
  server=$(sed -n 's/^[[:space:]]*remote[[:space:]][[:space:]]*\([^[:space:]]*\).*/\1/p' "$PROFILES/$profile" | head -n 1)
  case "$server" in
    ''|10.*|192.168.*|172.1[6-9].*|172.2[0-9].*|172.3[01].*) ;;
    *) set -- "$@" --route remote_host 255.255.255.255 net_gateway ;;
  esac

  # OpenVPN gives its scripts an empty environment
  set -- "$@" --script-security 2 --up-restart \
    --setenv PATH "$PATH" --setenv VPN_APP "$APP" --setenv VPN_STORE "$STORE" --setenv VPN_LOG "$LOG" \
    --up "/bin/sh $APP/bin/vpnctl.sh link on" --down "/bin/sh $APP/bin/vpnctl.sh link off"

  "$BIN" "$@" --management 127.0.0.1 $MGMT_PORT --daemon </dev/null >> "$LAUNCH_LOG" 2>&1
}

disconnect() {
  rm -f "$WANTED"
  running || return 0
  kill $(pidof openvpn) 2>/dev/null
  tries=0
  while running && [ $tries -lt 6 ]; do sleep 1; tries=$((tries + 1)); done
  running && kill -9 $(pidof openvpn) 2>/dev/null
  return 0
}

# Select a profile, and move a running VPN over to it
select_profile() {
  case "$1" in */*|'') return 1 ;; esac
  [ -f "$PROFILES/$1" ] || return 1
  previous=$(current_profile)
  put last "$1"
  if running && [ "$previous" != "$1" ]; then disconnect; connect; fi
}

# ---------------------------------------------------------------- TV startup

# A link rather than a copy, so that nothing runs once the app is uninstalled
autostart() {
  rm -f "$HOOK"
  [ "$1" = on ] || return 0
  mkdir -p "${HOOK%/*}"
  chmod 755 "$APP/bin/autostart.sh"
  ln -s "$APP/bin/autostart.sh" "$HOOK"
}

# text KEY: notification wording in the language of the interface
text() {
  # Shown as HTML inside JSON: drop the characters that mean something there
  name=$(current_profile | sed 's/\.ovpn$//' | tr -d '"\\<>&')
  case "$(get locale en):$1" in
    fr:connected) echo "VPN connecté : $name (passerelle $2)" ;;
    fr:auth) echo "VPN $name : identifiant ou mot de passe refusé" ;;
    fr:failed) echo "VPN $name : échec de la connexion. Ouvrez VPN+ pour voir pourquoi." ;;
    fr:waiting) echo "VPN $name : le serveur ne répond pas, nouvel essai en cours" ;;
    fr:sample) echo "VPN+ : voici la notification du démarrage" ;;
    *:connected) echo "VPN connected: $name (gateway $2)" ;;
    *:auth) echo "VPN $name: wrong user name or password" ;;
    *:failed) echo "VPN $name: connection failed. Open VPN+ to see why." ;;
    *:waiting) echo "VPN $name: the server is not answering, still trying" ;;
    *:sample) echo "VPN+: this is the startup notification" ;;
  esac
}

# Early in startup the notification service may not be up yet: try again
notify() {
  [ "$(get notify on)" = on ] || return 0
  tries=0
  while [ $tries -lt 15 ]; do
    luna-send -a webosbrew -f -n 1 luna://com.webos.notification/createToast \
      "{\"sourceId\":\"webosbrew\",\"message\":\"$1\"}" 2>/dev/null |
      grep -q '"returnValue": *true' && return 0
    tries=$((tries + 1))
    sleep 1
  done
}

boot() {
  rm -f "$STORE/icon"    # the TV may have been cut off while connected
  tries=0
  while ! ip route | grep -q '^default' && [ $tries -lt 120 ]; do sleep 1; tries=$((tries + 1)); done

  connect
  waited=0
  while [ $waited -lt 300 ]; do
    [ -f "$WANTED" ] || return 0      # disconnected from the app meanwhile
    if grep -q 'Initialization Sequence Completed' "$LOG" 2>/dev/null; then
      ip=$(grep 'PUSH_REPLY' "$LOG" | tail -n 1 | sed -n 's/.*,ifconfig \([0-9.]*\).*/\1/p')
      notify "$(text connected "$(gateway "$ip")")"
      return 0
    fi
    if ! running; then
      if [ "$(error_code)" = auth ]; then notify "$(text auth)"; else notify "$(text failed)"; fi
      return 1
    fi
    [ $waited -ne 30 ] || notify "$(text waiting)"
    sleep 1
    waited=$((waited + 1))
  done
}

# ---------------------------------------------------------------- commands

prepare() {
  mkdir -p "$PROFILES" || return 1
  # Profiles hold keys and passwords: root only
  chmod 700 "$STORE" "$PROFILES"
  rm -f "$STORE/icon"    # set the icon again, in case the app was reinstalled
  for file in "$PROFILES"/*; do [ -f "$file" ] && chmod 600 "$file"; done
  return 0
}

case "$1" in
  init) prepare ;;
  status) ;;
  connect) connect ;;
  disconnect) disconnect ;;
  select) select_profile "$2" ;;
  autostart) autostart "$2" ;;
  notify)
    case "$2" in on|off) put notify "$2" ;; esac
    if [ "$2" = on ]; then notify "$(text sample)"; fi ;;
  theme) case "$2" in auto|light|night) put theme "$2" ;; esac ;;
  lang) case "$2" in auto|en|fr) put lang "$2" ;; esac ;;
  locale) case "$2" in en|fr) put locale "$2" ;; esac ;;   # language in use, for notifications
  boot) boot; exit ;;
  link) set_link "$2"; exit 0 ;;                             # called by OpenVPN
  *)
    echo "usage: vpnctl.sh init|status|connect|disconnect|boot"
    echo "       vpnctl.sh select PROFILE | autostart on|off | notify on|off"
    echo "       vpnctl.sh theme auto|light|night | lang auto|en|fr | locale en|fr"
    exit 2 ;;
esac
print_status

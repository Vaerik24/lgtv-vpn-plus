#!/bin/bash
#
# Runs vpnctl.sh against a real OpenVPN server on a simulated network.
# Needs root, Linux, and: openvpn openssl busybox iproute2 iputils-ping
#
#   sudo tests/integration.sh          run the tests
#   sudo OPENVPN=/path/openvpn tests/integration.sh   test another client program
#   sudo tests/integration.sh shell    open a shell on the simulated TV instead
#
# Network: [vpnplus-tv] 203.0.113.1 <-> 203.0.113.2 [vpnplus-server] 198.18.5.216
# The server announces 198.18.5.0/24, its own network, as a VPN route: the case
# where the tunnel would swallow its own packets.
#
# SPDX-License-Identifier: GPL-3.0-or-later

ROOT=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d)
export VPN_APP=$ROOT/app VPN_STORE=$W/store VPN_INITD=$W/init.d VPN_LOG=$W/vpn.log
export VPN_BIN=$W/openvpn
P=$VPN_STORE/profiles
failures=0

tv() { ip netns exec vpnplus-tv env PATH="$W/bin:/usr/sbin:/usr/bin:/bin" "$@"; }
ctl() { tv busybox sh "$ROOT/app/bin/vpnctl.sh" "$@"; }
has() { grep -qF -- "$2" <<< "$1"; }
check() { if "${@:2}"; then echo "  ok    $1"; else echo "  FAIL  $1"; failures=$((failures + 1)); fi; }
password() { printf 'user\n%s\n' "$1" > "$P/auth.txt"; }
pings_server() { tv ping -c 1 -W 2 10.8.0.1 > /dev/null; }
until_state() {   # until_state STATE [ERROR]: wait up to 15 s, leaves the status in $out
  for _ in $(seq 15); do
    out=$(ctl status)
    has "$out" "state=$1" && has "$out" "error=$2" && return 0
    sleep 0.3
  done
  return 1
}

cleanup() {
  pkill -f "$W" 2>/dev/null
  ip netns del vpnplus-tv 2>/dev/null; ip netns del vpnplus-server 2>/dev/null
  rm -rf "$W"
}
trap cleanup EXIT

# ---- tools of the TV: BusyBox, plus a fake luna-send that records notifications
mkdir -p "$W/bin" "$W/pki"
for tool in nc pidof grep sed cut tail head tr id date ls cat cp cmp chmod mkdir rm sleep ln readlink; do
  ln -s "$(command -v busybox)" "$W/bin/$tool"
done
printf '#!/bin/sh\ncase "$*" in *createToast*) f=toasts ;; *) f=icons ;; esac\necho "$*" >> %s/$f\necho "{ \\"returnValue\\": true }"\n' "$W" > "$W/bin/luna-send"
chmod +x "$W/bin/luna-send"
cp "${OPENVPN:-$(command -v openvpn)}" "$W/openvpn"
cp "$(command -v openvpn)" "$W/vpnserver"    # another name, as pidof sees every process

# ---- network
ip netns add vpnplus-tv; ip netns add vpnplus-server
ip link add vptv netns vpnplus-tv type veth peer name vpsrv netns vpnplus-server
ip netns exec vpnplus-tv sh -c 'ip link set lo up; ip addr add 203.0.113.1/30 dev vptv; ip link set vptv up; ip route add default via 203.0.113.2'
ip netns exec vpnplus-server sh -c 'ip link set lo up; ip addr add 203.0.113.2/30 dev vpsrv; ip link set vpsrv up; ip addr add 198.18.5.216/24 dev lo'

# ---- server
cd "$W/pki" || exit 1
openssl req -x509 -newkey rsa:2048 -nodes -keyout ca.key -out ca.crt -days 2 -subj /CN=test-ca 2>/dev/null
openssl req -newkey rsa:2048 -nodes -keyout server.key -out server.csr -subj /CN=test-server 2>/dev/null
openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -CAcreateserial -days 2 -out server.crt 2>/dev/null
printf '#!/bin/sh\n[ "$(sed -n 2p "$1")" = good ]\n' > verify.sh; chmod +x verify.sh
cat > server.conf <<END
dev tun
proto udp
local 198.18.5.216
port 1194
server 10.8.0.0 255.255.255.0
topology ${TOPOLOGY:-net30}
ca ca.crt
cert server.crt
key server.key
dh none
${SERVER_EXTRA:-}
verify-client-cert none
username-as-common-name
script-security 2
auth-user-pass-verify $W/pki/verify.sh via-file
keepalive 10 60
push "route 198.18.5.0 255.255.255.0"
END
start_server() { ip netns exec vpnplus-server "$W/vpnserver" --cd "$W/pki" --config server.conf --daemon --log "$W/server.log"; sleep 1; }
start_server

# ---- tests
echo "Profiles"
out=$(ctl init)
check "starts without any profile" has "$out" "profile="
check "copies nothing by itself" test -z "$(ls "$P")"
{ printf 'client\ndev tun\nproto udp\nremote 198.18.5.216 1194\nauth-user-pass\n<ca>\n'; cat ca.crt; echo '</ca>'; } > "$P/Home.ovpn"
cp "$P/Home.ovpn" "$P/Mum's house.ovpn"
password good
out=$(ctl init)
check "lists profiles" has "$out" "item=Mum's house.ovpn"
check "profiles are readable by root only" test "$(stat -c %a "$P/auth.txt")" = 600
[ "$1" = shell ] && { echo "vpnctl: busybox sh $ROOT/app/bin/vpnctl.sh"; tv bash; exit; }

echo "Connection"
ctl connect >/dev/null
check "connects" until_state CONNECTED
sleep 1; check "turns the app icon green" grep -q icon-on.png <(tail -n 1 "$W/icons")
check "reports the gateway" has "$out" "gateway=10.8.0.1"
check "reaches the server, although it announces its own network" pings_server
out=$(ctl select "Mum's house.ovpn")
check "selects another profile" has "$out" "profile=Mum's house.ovpn"
check "moves the running VPN to it" until_state CONNECTED
check "with the right file" grep -q "house.ovpn" <(tr '\0' ' ' < "/proc/$(tv pidof openvpn | cut -d' ' -f1)/cmdline")
ctl disconnect >/dev/null
check "disconnects" until_state DISCONNECTED
sleep 1; check "restores the app icon" grep -q /icon.png <(tail -n 1 "$W/icons")

echo "Errors"
password bad; ctl connect >/dev/null
check "wrong password" until_state DISCONNECTED auth
rm "$P/auth.txt"; ctl connect >/dev/null
check "missing auth.txt" until_state DISCONNECTED noauth
printf 'user\ngood\n' > "$P/Mum's house.auth"; ctl connect >/dev/null
check "credentials of a single profile" until_state CONNECTED
ctl disconnect >/dev/null; password good
echo 'nonsense 1' > "$P/Broken.ovpn"; ctl select Broken.ovpn >/dev/null; ctl connect >/dev/null
check "broken profile" until_state DISCONNECTED options
rm "$P/Broken.ovpn"
out=$(VPN_BIN=/etc/hostname ctl connect; ctl disconnect)
VPN_BIN=$W/missing ctl connect >/dev/null; out=$(ctl status)
check "program that cannot run" has "$out" "error=bin"
out=$(ctl select ../../etc/passwd)
check "refuses a path as a profile" test ! -s "$VPN_STORE/last" -o "$(cat "$VPN_STORE/last")" != ../../etc/passwd
ctl disconnect >/dev/null; ctl select Home.ovpn >/dev/null

echo "TV startup"
out=$(ctl autostart on)
check "turns on" has "$out" "autostart=on"
check "as a link into the app" test "$(readlink "$VPN_INITD/vpn-autostart")" = "$VPN_APP/bin/autostart.sh"
ctl locale fr >/dev/null
begin=$(date +%s%N)
tv sh "$VPN_INITD/vpn-autostart"
for _ in $(seq 100); do [ -s "$W/toasts" ] && break; sleep 0.1; done
echo "        connected and notified in $((($(date +%s%N) - begin) / 1000000)) ms"
check "notification names the profile and gateway" grep -q 'VPN connecté : Home (passerelle 10.8.0.1)' "$W/toasts"
ctl disconnect >/dev/null; rm "$W/toasts"; password bad
tv sh "$VPN_INITD/vpn-autostart"; sleep 5
check "notification of a wrong password" grep -q 'mot de passe refusé' "$W/toasts"
password good; rm "$W/toasts"; ctl notify off >/dev/null
tv sh "$VPN_INITD/vpn-autostart"; sleep 5
check "no notification when turned off" test ! -e "$W/toasts"
ctl disconnect >/dev/null
out=$(ctl autostart off)
check "turns off" test ! -e "$VPN_INITD/vpn-autostart"

echo "Server down, then back"
pkill -f "$W/vpnserver"; ctl connect >/dev/null; sleep 9
check "says that the server is silent" has "$(ctl status)" "error=unreachable"
start_server
check "connects by itself once it is back" until_state CONNECTED
ctl disconnect >/dev/null

echo
if [ $failures -eq 0 ]; then echo "All tests passed"; else echo "$failures failed"; exit 1; fi

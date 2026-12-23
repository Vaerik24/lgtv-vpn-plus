# VPN+ for LG webOS TVs

*[Version française](README.fr.md)*

An OpenVPN client for rooted LG TVs, made for the remote control. The VPN
applies to the whole TV, so Kodi and the other apps can reach your home network
or NAS.

![Connected, night mode](docs/connected-night.png)

- Connects when the TV starts, with a notification naming the profile and the gateway
- App icon that turns green while connected
- Several profiles, selected from the TV
- Shows the gateway, the TV's address and the data exchanged
- Light, night or automatic appearance
- English and French
- Explains what went wrong when a connection fails

**Status:** version 0.0.5, young software. The connection logic is tested
against a real OpenVPN server on a simulated network; reports from real TVs are
welcome.

## Requirements

- A rooted LG TV with [Homebrew Channel](https://github.com/webosbrew/webos-homebrew-channel), showing root status **ok**
- An OpenVPN server and its `.ovpn` file

## Install

1. Download the `.ipk` file from the [releases](https://github.com/Vaerik24/lgtv-vpn-plus/releases), or build it (see below).
2. Install it with [webOS Dev Manager](https://github.com/webosbrew/dev-manager-desktop).
3. Open VPN+ once: it creates its folder.
4. Copy your files to `/var/lib/webosbrew/vpn/profiles` on the TV, as root.

VPN+ never copies or imports profiles by itself.

### User name and password

If your server asks for them, put them in `auth.txt`, next to the profile:

```
my-user-name
my-password
```

There is no need to edit the `auth-user-pass` line of the profile. For a profile
with its own credentials, name the file after it: `Home.auth` for `Home.ovpn`.

### Synology NAS

Export the profile from VPN Server > OpenVPN and replace `YOUR_SERVER_IP`.
Leave compression off: the bundled OpenVPN has no LZO support. In Kodi, use the
gateway shown by VPN+ as the server address, for example `smb://10.8.0.1/Movies`.

## Security

- Profiles and passwords are stored **unencrypted**, readable by root only. Use a dedicated account on your server, limited to the VPN.
- The app runs commands as root through Homebrew Channel. All of them are in [`app/bin/vpnctl.sh`](app/bin/vpnctl.sh).
- OpenVPN's management port (7505) listens on the TV itself only, without a password.
- `.gitignore` keeps profiles and keys out of this repository. Remove addresses and names before posting a log.

## How it works

| File | Role |
| --- | --- |
| `app/bin/vpnctl.sh` | Starts and stops OpenVPN, reports its status, handles TV startup |
| `app/js/backend.js` | Runs that script through Homebrew Channel |
| `app/js/app.js` | Draws the interface, handles the remote |
| `app/js/i18n.js` | All the texts; add a language here |
| `scripts/build-openvpn.sh` | Builds the bundled OpenVPN from source |
| `tests/integration.sh` | Tests against a real OpenVPN server |

**Automatic connection.** The option links `/var/lib/webosbrew/init.d/vpn-autostart`
to `app/bin/autostart.sh`, which Homebrew Channel runs at startup. It waits for the network, connects, then
notifies. Turn the option off before uninstalling to remove that link. With
Quick Start+, the TV resumes instead of starting, so the script does not run again.

**App icon.** OpenVPN calls `vpnctl.sh link on` and `link off` when the tunnel
goes up and down, which changes the icon through webOS. These replace any `up`
and `down` scripts of the profile. After a power cut, the icon is corrected at
the next connection or when the app opens.

**Routing loop.** A server with a public address may announce its own network as
a VPN route. The tunnel would then swallow its own packets: connected, but no
data. VPN+ pins the route to the server to prevent that.

**OpenVPN.** The bundled program is a single static file. Earlier builds used
OpenSSL 1.0 from the TV, which some webOS versions do not provide.

## Uninstall

Turn off automatic connection, disconnect, then remove the app. Your profiles
and settings stay in `/var/lib/webosbrew/vpn`; delete that folder if you no
longer need them.

## Troubleshooting

```
cat /tmp/lgtv-vpn.log       # OpenVPN's log
cat /tmp/lgtv-vpn.log.out   # why OpenVPN could not start
sh /media/developer/apps/usr/palm/applications/io.github.vaerik24.vpnplus/bin/vpnctl.sh status
```

## Build and test

```
npm install
npm run build     # creates the .ipk
scripts/build-openvpn.sh   # optional: rebuilds app/res/openvpn, needs pip install ziglang
npm run manifest  # after build: creates the manifest for Homebrew Channel
npm test          # Linux and root; needs openvpn, busybox, iproute2, openssl
```

## Made with AI

Most of VPN+ was written by [Claude](https://claude.ai), Anthropic's AI
assistant: the code, the design, the tests and this documentation. Vaerik24
came up with the project, decided what it should do and tries it on a real TV.

The code runs as root on your TV, so feel free to read it before installing.
Reviews, bug reports and fixes are welcome.

## Licence

GNU GPL v3, see [LICENSE](LICENSE). Based on
[lgtv-vpn](https://github.com/sekrell/lgtv-vpn) by sekrell; other credits in
[NOTICE.md](NOTICE.md). Not affiliated with OpenVPN Inc. or LG Electronics.

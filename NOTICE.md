# Credits and licences

VPN+ is a modified version of [lgtv-vpn](https://github.com/sekrell/lgtv-vpn) by
sekrell, changed in December 2026. It is released under the GNU GPL v3, like
the original.

From lgtv-vpn come the idea and the method: running OpenVPN as root through
Homebrew Channel, and driving it through its management port. The interface and
the script that drives OpenVPN were then rewritten, largely with Claude, an AI
assistant by Anthropic.

| Part | Origin | Licence |
| --- | --- | --- |
| `app/res/openvpn` | [OpenVPN 2.6.24](https://github.com/OpenVPN/openvpn/tree/v2.6.24), built unchanged by `scripts/build-openvpn.sh` | GPL v2 with OpenSSL exceptions, see `OpenVPN-COPYING.txt` and `GPL-2.0.txt` |
| included in it | [OpenSSL 3.5.10](https://github.com/openssl/openssl/tree/openssl-3.5.10) | Apache 2.0, see `OpenSSL.txt` |
| included in it | [LZ4 1.10.0](https://github.com/lz4/lz4/tree/v1.10.0) | BSD 2-Clause, see `LZ4.txt` |
| included in it | [libcap-ng 0.8.5](https://github.com/stevegrubb/libcap-ng/tree/v0.8.5) | LGPL v2.1, see `libcap-ng.txt` |
| included in it | musl C library, from [Zig](https://ziglang.org) | MIT, see `musl.txt` |
| `app/lib/webOSTV.js` | LG webOSTV.js library 1.2.4 | Apache 2.0, see `app/lib/LICENSE-2.0.txt` |
| `app/fonts` | Familjen Grotesk | SIL OFL 1.1, see `app/fonts/OFL.txt` |

Licence files named without a folder are in `app/licenses`.

SHA-256 of `app/res/openvpn`:
`665ef14b86dc6c778862b4f17d8916b2d9fe7a04ffb28a810f5ad34bbcde1ad7`

VPN+ is not affiliated with or endorsed by OpenVPN Inc. or LG Electronics.

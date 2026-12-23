#!/bin/sh
# Homebrew Channel runs this when the TV starts, through a link in
# /var/lib/webosbrew/init.d. It must return at once: a slow boot script can put
# the TV in failsafe mode, so the work happens in the background.
# SPDX-License-Identifier: GPL-3.0-or-later
APP=${VPN_APP:-/media/developer/apps/usr/palm/applications/io.github.vaerik24.vpnplus}
sh "$APP/bin/vpnctl.sh" boot </dev/null >/dev/null 2>&1 &

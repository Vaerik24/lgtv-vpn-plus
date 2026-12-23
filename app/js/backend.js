// Runs bin/vpnctl.sh as root through the Homebrew Channel service.
// SPDX-License-Identifier: GPL-3.0-or-later
var backend = (function () {
  'use strict';
  var SCRIPT = '/media/developer/apps/usr/palm/applications/io.github.vaerik24.vpnplus/bin/vpnctl.sh';
  var TIMEOUT = 20000;

  // Profile names come from file names: quote them so the shell takes them as is
  function quote(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }

  // "key=value" lines to an object; "item" lines are the profile names
  function parse(text) {
    var status = { items: [] };
    text.split('\n').forEach(function (line) {
      var i = line.indexOf('=');
      if (i < 0) return;
      var key = line.slice(0, i), value = line.slice(i + 1).trim();
      if (key === 'item') status.items.push(value); else status[key] = value;
    });
    if (!status.state) throw new Error('Unexpected answer');
    return status;
  }

  // run(['select', 'Home.ovpn']) resolves to the status after the command
  function run(args) {
    return new Promise(function (resolve, reject) {
      var timer = setTimeout(function () { reject(new Error('Timeout')); }, TIMEOUT);
      webOS.service.request('luna://org.webosbrew.hbchannel.service', {
        method: 'exec',
        parameters: { command: 'sh ' + SCRIPT + ' ' + args.map(quote).join(' ') },
        onSuccess: function (r) { clearTimeout(timer); resolve(r.stdoutString || ''); },
        onFailure: function (r) { clearTimeout(timer); reject(new Error((r && r.errorText) || 'Service error')); }
      });
    }).then(parse);
  }

  return { run: run };
})();

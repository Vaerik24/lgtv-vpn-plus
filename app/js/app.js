// Interface of VPN+: draws the status and handles the remote control.
// Written for the old Chromium of webOS 4 and later: no async/await, no build step.
// SPDX-License-Identifier: GPL-3.0-or-later
(function () {
  'use strict';
  var VERSION = '0.0.5';
  var POLL_IDLE = 2500, POLL_BUSY = 300;      // each status read already takes about 1 s
  var SLOW = 15000;                           // connecting for longer: say so
  var KEY = { LEFT: 37, UP: 38, RIGHT: 39, DOWN: 40, ESC: 27, BACK: 461 };
  var CHOICES = { theme: ['auto', 'light', 'night'], lang: ['auto'].concat(LANGS) };

  var $ = function (id) { return document.getElementById(id); };
  var status = null;        // last status read
  var busy = false;         // a user command is running
  var request = 0;          // number of the latest request: older answers are ignored
  var connectingSince = 0;
  var pollTimer = null;
  var view = 'home';
  var prefs = { theme: 'auto', lang: 'auto' };
  var t = TEXTS.en;

  // ------------------------------------------------------------ text, theme

  function fill(text, values) {
    return text.replace(/\{(\w+)\}/g, function (_, key) { return values[key]; });
  }
  function profileName(file) { return file ? file.replace(/\.ovpn$/i, '') : t.none; }

  function size(bytes) {
    var n = Number(bytes) || 0, i = 0;
    while (n >= 1000 && i < 4) { n /= 1000; i++; }
    return (i && n < 10 ? n.toFixed(1).replace('.', t.decimal) : Math.round(n)) + ' ' + t.units[i];
  }
  function duration(seconds) {
    var m = Math.floor(seconds / 60), h = Math.floor(m / 60), d = Math.floor(h / 24);
    if (!(m >= 1)) return t.justNow;
    var time = d ? d + ' ' + t.day + ' ' + (h % 24) + ' ' + t.hour
      : h ? h + ' ' + t.hour + ' ' + (m % 60) + ' ' + t.minute
      : m + ' ' + t.minute;
    return fill(t.forTime, { time: time });
  }

  function locale() {
    if (prefs.lang !== 'auto') return prefs.lang;
    var tv = (navigator.language || '').slice(0, 2).toLowerCase();
    return LANGS.indexOf(tv) < 0 ? 'en' : tv;
  }

  function applyPrefs() {
    var hour = new Date().getHours();
    var night = prefs.theme === 'night' || (prefs.theme === 'auto' && (hour >= 20 || hour < 7));
    document.body.setAttribute('data-theme', night ? 'night' : 'light');
    t = TEXTS[locale()];
    document.documentElement.lang = locale();
    [].forEach.call(document.querySelectorAll('[data-t]'), function (el) { el.textContent = t[el.getAttribute('data-t')]; });
    $('theme').querySelector('b').textContent = t.themes[prefs.theme];
    $('lang').querySelector('b').textContent = t.langs[prefs.lang];
    $('about').textContent = fill(t.about, { version: VERSION });
    // Remembered here only to avoid a flash at the next start; vpnctl.sh has the real value
    try { localStorage.setItem('prefs', JSON.stringify(prefs)); } catch (e) { /* not available */ }
  }

  // ------------------------------------------------------------ drawing

  function headline(link, title, detail) {
    document.body.setAttribute('data-link', link);
    if ($('state').textContent !== title) $('state').textContent = title;
    $('detail').textContent = detail;
  }

  function errorText(s) {
    return (t.errors[s.error] || t.errors.stopped) + (s.message ? ' ' + t.details + ' ' + s.message.slice(0, 120) : '');
  }

  // Dimmed items can still be reached, so the remote never loses its place
  function dim(el, yes) { el.classList.toggle('off', yes); }

  function drawFacts(s) {
    var facts = s.state === 'CONNECTED'
      ? [[t.gateway, s.gateway], [t.address, s.ip], [t.received, size(s.rx)], [t.sent, size(s.tx)]] : [];
    $('facts').textContent = '';
    facts.forEach(function (fact) {
      var box = document.createElement('div');
      box.appendChild(document.createElement('dt')).textContent = fact[0];
      box.appendChild(document.createElement('dd')).textContent = fact[1] || '–';
      $('facts').appendChild(box);
    });
  }

  function drawProfiles(s) {
    var list = $('profileList'), wanted = s.items.join('\n');
    if (list.getAttribute('data-items') !== wanted) {
      list.setAttribute('data-items', wanted);
      list.textContent = '';
      s.items.forEach(function (file) {
        var row = document.createElement('button');
        row.className = 'item row';
        row.appendChild(document.createElement('span')).textContent = profileName(file);
        row.appendChild(document.createElement('b'));
        row.addEventListener('click', function () { choose(file); });
        list.appendChild(row);
      });
    }
    s.items.forEach(function (file, i) {
      list.children[i].lastChild.textContent = file === s.profile ? t.selected : '';
    });
  }

  function draw(s) {
    status = s;
    var on = s.state === 'CONNECTED', idle = s.state === 'DISCONNECTED', empty = !s.items.length;
    var root = s.root === '0', name = profileName(s.profile);
    if (on || idle) connectingSince = 0; else connectingSince = connectingSince || Date.now();

    if (!root) headline('off', t.noRoot, t.noRootDetail);
    else if (on) headline('on', t.connected, fill(t.connectedDetail, { profile: name, since: duration(s.age) }));
    else if (!idle) {
      var slow = s.error === 'unreachable' || Date.now() - connectingSince > SLOW;
      headline('busy', t.connecting, slow ? t.errors.unreachable + ' ' + t.retrying : fill(t.connectingDetail, { profile: name }));
    } else if (empty) headline('off', t.noProfile, t.noProfileDetail);
    else if (s.error) headline('off', t.failed, errorText(s));
    else headline('off', t.disconnected, t.disconnectedDetail);

    $('action').textContent = on ? t.disconnect : idle ? t.connect : t.cancel;
    dim($('action'), !root || (idle && empty));
    $('profileName').textContent = name;
    $('autostart').setAttribute('aria-checked', s.autostart === 'on');
    $('notify').setAttribute('aria-checked', s.notify === 'on');
    dim($('notify'), s.autostart !== 'on');
    drawFacts(s);
    drawProfiles(s);
    if (!document.activeElement || !document.activeElement.classList.contains('item')) focusFirst();
  }

  function readPrefs(s) {
    if (s.theme === prefs.theme && s.lang === prefs.lang) return;
    prefs = { theme: s.theme, lang: s.lang };
    applyPrefs();
  }

  // ------------------------------------------------------------ commands

  // Run a command, draw the result, then keep polling while the app is visible.
  // A user command makes any status read still in flight obsolete.
  function send(args) {
    clearTimeout(pollTimer);
    var me = ++request;
    busy = args[0] !== 'status';
    return backend.run(args).then(function (s) {
      if (me === request) { readPrefs(s); draw(s); }
    }).catch(function () {
      if (me === request) headline('off', t.noService, t.noServiceDetail);
    }).then(function () {
      if (me !== request) return;
      busy = false;
      if (!document.hidden) pollTimer = setTimeout(poll, connectingSince ? POLL_BUSY : POLL_IDLE);
    });
  }
  function poll() { send(['status']); }

  function toggleConnection() {
    if (status.state === 'DISCONNECTED') {
      connectingSince = Date.now();
      headline('busy', t.connecting, fill(t.connectingDetail, { profile: profileName(status.profile) }));
      send(['connect']);
    } else {
      headline('busy', t.disconnecting, '');
      send(['disconnect']);
    }
  }

  function choose(file) {
    if (busy) return;
    var restart = status.state !== 'DISCONNECTED' && file !== status.profile;
    status.profile = file;
    draw(status);
    show('home');
    if (restart) headline('busy', t.connecting, fill(t.connectingDetail, { profile: profileName(file) }));
    send(['select', file]);
  }

  function toggle(id) {
    var on = $(id).getAttribute('aria-checked') !== 'true';
    $(id).setAttribute('aria-checked', on);
    send([id, on ? 'on' : 'off']);
  }

  function cycle(id, step) {
    if (busy) return;
    var values = CHOICES[id];
    prefs[id] = values[(values.indexOf(prefs[id]) + step + values.length) % values.length];
    applyPrefs();
    if (status) { status[id] = prefs[id]; draw(status); }
    // Notifications are sent by the script, which cannot see the TV's language
    send([id, prefs[id]]).then(function () { if (id === 'lang') send(['locale', locale()]); });
  }

  // ------------------------------------------------------------ navigation

  function items() { return [].slice.call($(view).querySelectorAll('.item')); }
  function focusFirst() {
    var first = view === 'home' ? $('action') : $(view).querySelector('.rows .item') || items()[0];
    first.focus();
  }
  function show(next) {
    var previous = view;
    view = next;
    ['home', 'profiles', 'settings'].forEach(function (id) { $(id).hidden = id !== next; });
    if (next === 'home' && previous !== 'home') $(previous === 'profiles' ? 'openProfiles' : 'openSettings').focus();
    else if (next === 'profiles' && status.items.length) {
      $('profileList').children[Math.max(0, status.items.indexOf(status.profile))].focus();
    } else focusFirst();
  }
  function back() { if (view === 'home') webOS.platformBack(); else show('home'); }

  document.addEventListener('keydown', function (e) {
    var focused = document.activeElement, all = items(), i = all.indexOf(focused);
    switch (e.keyCode) {
      case KEY.UP: (all[i - 1] || all[0]).focus(); break;
      case KEY.DOWN: (all[i + 1] || all[all.length - 1]).focus(); break;
      case KEY.LEFT:
        if (focused.classList.contains('choice')) cycle(focused.id, -1);
        else $(view).querySelector('.side .item').focus();
        break;
      case KEY.RIGHT:
        if (focused.classList.contains('choice')) cycle(focused.id, 1);
        else if (i === 0 && all[1]) all[1].focus();
        break;
      case KEY.BACK: case KEY.ESC: back(); break;
      default: return;
    }
    e.preventDefault();
  });

  // Magic Remote: the pointer moves the focus
  document.addEventListener('mouseover', function (e) {
    var item = e.target.closest('.item');
    if (item) item.focus();
  });

  function onClick(id, action) {
    $(id).addEventListener('click', function () {
      if (status && !busy && !$(id).classList.contains('off')) action();
    });
  }
  onClick('action', toggleConnection);
  onClick('openProfiles', function () { show('profiles'); });
  onClick('openSettings', function () { show('settings'); });
  onClick('autostart', function () { toggle('autostart'); });
  onClick('notify', function () { toggle('notify'); });
  onClick('theme', function () { cycle('theme', 1); });
  onClick('lang', function () { cycle('lang', 1); });
  [].forEach.call(document.querySelectorAll('.back'), function (el) { el.addEventListener('click', back); });

  document.addEventListener('visibilitychange', function () {
    clearTimeout(pollTimer);
    if (!document.hidden && !busy) { applyPrefs(); poll(); }
  });

  // ------------------------------------------------------------ start

  try { prefs = JSON.parse(localStorage.getItem('prefs')) || prefs; } catch (e) { /* first start */ }
  applyPrefs();
  headline('busy', t.loading, t.loadingDetail);
  $('action').textContent = t.connect;
  focusFirst();
  send(['init']).then(function () { if (status) send(['locale', locale()]); });
})();

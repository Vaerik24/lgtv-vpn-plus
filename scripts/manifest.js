// Writes the manifest that Homebrew Channel reads to find and check the package.
// Run it after "npm run build", then attach both files to the GitHub release.
// SPDX-License-Identifier: GPL-3.0-or-later
const fs = require('fs');
const crypto = require('crypto');

const REPO = 'https://github.com/Vaerik24/lgtv-vpn-plus';
const app = JSON.parse(fs.readFileSync('app/appinfo.json', 'utf8'));
const file = `${app.id}_${app.version}_all.ipk`;
const ipk = fs.readFileSync(file);

const manifest = {
  id: app.id,
  version: app.version,
  type: app.type,
  title: app.title,
  appDescription: 'OpenVPN for the whole TV, made for the remote control',
  iconUri: 'https://raw.githubusercontent.com/Vaerik24/lgtv-vpn-plus/main/app/largeIcon.png',
  sourceUrl: REPO,
  rootRequired: true,
  ipkUrl: `${REPO}/releases/download/v${app.version}/${file}`,
  ipkHash: { sha256: crypto.createHash('sha256').update(ipk).digest('hex') },
  ipkSize: ipk.length
};
fs.writeFileSync(`${app.id}.manifest.json`, JSON.stringify(manifest, null, 2) + '\n');
console.log(`${app.id}.manifest.json`);

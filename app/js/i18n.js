// Every sentence of the interface. To add a language, copy a block, add its
// code to LANGS, then to "lang", "locale" and text() in bin/vpnctl.sh.
// SPDX-License-Identifier: GPL-3.0-or-later
var LANGS = ['en', 'fr'];

var TEXTS = {
  en: {
    loading: 'One moment…', loadingDetail: 'Reading the VPN status',
    connected: 'Connected', connectedDetail: 'With {profile}, {since}.',
    disconnected: 'Disconnected', disconnectedDetail: 'The TV is using your usual connection.',
    connecting: 'Connecting…', connectingDetail: 'Contacting the server of {profile}',
    disconnecting: 'Disconnecting…', retrying: 'Still trying.', failed: 'Failed',
    noProfile: 'No profile', noProfileDetail: 'Add an .ovpn file, then come back here. Open Profile to see how.',
    noRoot: 'Root needed', noRootDetail: 'Open Homebrew Channel and check that root status says ok.',
    noService: 'No answer', noServiceDetail: 'Homebrew Channel is not answering. Check that it is installed and that the TV is rooted.',
    connect: 'Connect', disconnect: 'Disconnect', cancel: 'Cancel', back: 'Back',
    profile: 'Profile', profiles: 'Profiles', none: 'None', selected: 'Selected',
    profilesHelp: 'Copy your .ovpn files to /var/lib/webosbrew/vpn/profiles, with the user name and password in auth.txt.',
    settings: 'Settings', autostart: 'Connect when the TV starts', notify: 'Show a notification at startup',
    theme: 'Appearance', themes: { auto: 'Automatic', light: 'Light', night: 'Night' },
    lang: 'Language', langs: { auto: 'Same as TV', en: 'English', fr: 'Français' },
    about: 'VPN+ {version}, based on lgtv-vpn by sekrell. GNU GPL v3. Automatic night mode runs from 8 pm to 7 am.',
    gateway: 'Gateway', address: 'TV address', received: 'Received', sent: 'Sent',
    justNow: 'for less than a minute', forTime: 'for {time}',
    day: 'd', hour: 'h', minute: 'min', units: ['B', 'KB', 'MB', 'GB', 'TB'], decimal: '.', details: 'Details:',
    errors: {
      auth: 'Wrong user name or password. Correct auth.txt in the profiles folder.',
      noauth: 'User name and password not found. Add auth.txt to the profiles folder.',
      options: 'OpenVPN does not accept a line of this profile. Export it again from your server.',
      tun: 'The TV could not create the VPN link. Restart it, then try again.',
      unreachable: 'The server is not answering. Check that it is on and that its port is open.',
      bin: 'The TV refuses to run OpenVPN.',
      stopped: 'The connection stopped. Try again.'
    }
  },
  fr: {
    loading: 'Un instant…', loadingDetail: 'Lecture de l’état du VPN',
    connected: 'Connecté', connectedDetail: 'Avec {profile}, {since}.',
    disconnected: 'Déconnecté', disconnectedDetail: 'La TV utilise votre connexion habituelle.',
    connecting: 'Connexion…', connectingDetail: 'Contact du serveur de {profile}',
    disconnecting: 'Déconnexion…', retrying: 'Nouvel essai en cours.', failed: 'Échec',
    noProfile: 'Aucun profil', noProfileDetail: 'Ajoutez un fichier .ovpn, puis revenez ici. Ouvrez Profil pour savoir comment.',
    noRoot: 'Root requis', noRootDetail: 'Ouvrez Homebrew Channel et vérifiez que « Root status » indique ok.',
    noService: 'Pas de réponse', noServiceDetail: 'Homebrew Channel ne répond pas. Vérifiez qu’il est installé et que la TV est rootée.',
    connect: 'Connecter', disconnect: 'Déconnecter', cancel: 'Annuler', back: 'Retour',
    profile: 'Profil', profiles: 'Profils', none: 'Aucun', selected: 'Sélectionné',
    profilesHelp: 'Copiez vos fichiers .ovpn dans /var/lib/webosbrew/vpn/profiles, avec l’identifiant et le mot de passe dans auth.txt.',
    settings: 'Paramètres', autostart: 'Se connecter au démarrage de la TV', notify: 'Afficher une notification au démarrage',
    theme: 'Apparence', themes: { auto: 'Automatique', light: 'Claire', night: 'Nuit' },
    lang: 'Langue', langs: { auto: 'Celle de la TV', en: 'English', fr: 'Français' },
    about: 'VPN+ {version}, d’après lgtv-vpn de sekrell. GNU GPL v3. Le mode nuit automatique va de 20 h à 7 h.',
    gateway: 'Passerelle', address: 'Adresse de la TV', received: 'Reçu', sent: 'Envoyé',
    justNow: 'depuis moins d’une minute', forTime: 'depuis {time}',
    day: 'j', hour: 'h', minute: 'min', units: ['o', 'Ko', 'Mo', 'Go', 'To'], decimal: ',', details: 'Détail :',
    errors: {
      auth: 'Identifiant ou mot de passe refusé. Corrigez auth.txt dans le dossier des profils.',
      noauth: 'Identifiants introuvables. Ajoutez auth.txt dans le dossier des profils.',
      options: 'OpenVPN refuse une ligne de ce profil. Exportez-le à nouveau depuis votre serveur.',
      tun: 'La TV n’a pas pu créer la liaison VPN. Redémarrez-la, puis réessayez.',
      unreachable: 'Le serveur ne répond pas. Vérifiez qu’il est allumé et que son port est ouvert.',
      bin: 'La TV refuse de lancer OpenVPN.',
      stopped: 'La connexion s’est arrêtée. Réessayez.'
    }
  }
};

# VPN+ pour TV LG webOS

*[English version](README.md)*

Un client OpenVPN pour TV LG rootées, pensé pour la télécommande. Le VPN
s'applique à toute la TV : Kodi et les autres applis peuvent donc joindre votre
réseau ou votre NAS.

![Connecté, mode clair](docs/connected-light.png)

- Connexion au démarrage de la TV, avec une notification qui indique le profil et la passerelle
- Icône qui devient verte une fois connecté
- Plusieurs profils, à choisir depuis la TV
- Affiche la passerelle, l'adresse de la TV et les données échangées
- Apparence claire, nuit ou automatique
- Français et anglais
- Explique la cause quand une connexion échoue

**État :** version 0.0.5, logiciel jeune. La connexion est testée avec un vrai
serveur OpenVPN sur un réseau simulé ; les retours sur de vraies TV sont les bienvenus.

## Prérequis

- Une TV LG rootée avec [Homebrew Channel](https://github.com/webosbrew/webos-homebrew-channel), « Root status » sur **ok**
- Un serveur OpenVPN et son fichier `.ovpn`

## Installation

1. Téléchargez le fichier `.ipk` depuis les [versions publiées](https://github.com/Vaerik24/lgtv-vpn-plus/releases), ou créez-le (voir plus bas).
2. Installez-le avec [webOS Dev Manager](https://github.com/webosbrew/dev-manager-desktop).
3. Ouvrez VPN+ une fois : il crée son dossier.
4. Copiez vos fichiers dans `/var/lib/webosbrew/vpn/profiles` sur la TV, en root.

VPN+ ne copie et n'importe jamais de profil tout seul.

### Identifiant et mot de passe

Si votre serveur les demande, mettez-les dans `auth.txt`, à côté du profil :

```
mon-identifiant
mon-mot-de-passe
```

Inutile de modifier la ligne `auth-user-pass` du profil. Pour un profil qui a ses
propres identifiants, donnez son nom au fichier : `Maison.auth` pour `Maison.ovpn`.

### NAS Synology

Exportez le profil depuis VPN Server > OpenVPN et remplacez `YOUR_SERVER_IP`.
Laissez la compression désactivée : l'OpenVPN fourni ne gère pas LZO. Dans Kodi,
utilisez la passerelle affichée par VPN+, par exemple `smb://10.8.0.1/Film`.

## Sécurité

- Les profils et mots de passe sont stockés **en clair**, lisibles par root seulement. Utilisez un compte dédié, limité au VPN.
- L'appli lance des commandes en root via Homebrew Channel. Elles sont toutes dans [`app/bin/vpnctl.sh`](app/bin/vpnctl.sh).
- Le port de gestion d'OpenVPN (7505) n'écoute que sur la TV elle-même, sans mot de passe.
- Avant de publier un journal, retirez-en les adresses et les noms.

## Dépannage

```
cat /tmp/lgtv-vpn.log       # journal d'OpenVPN
cat /tmp/lgtv-vpn.log.out   # pourquoi OpenVPN n'a pas pu démarrer
```

Avant de désinstaller VPN+, désactivez la connexion au démarrage et
déconnectez-vous. Vos profils et réglages restent dans `/var/lib/webosbrew/vpn` ;
supprimez ce dossier si vous n'en avez plus besoin.

Le fonctionnement interne et la compilation sont décrits dans le
[README anglais](README.md#how-it-works).

## Fait avec une IA

VPN+ a été écrit en grande partie par [Claude](https://claude.ai), l'assistant IA
d'Anthropic : le code, le design, les tests et cette documentation. Vaerik24 a eu
l'idée du projet, a décidé de ce qu'il devait faire et l'essaie sur une vraie TV.

Le code tourne en root sur votre TV : n'hésitez pas à le lire avant d'installer.
Relectures, signalements de bugs et corrections sont les bienvenus.

## Licence

GNU GPL v3, voir [LICENSE](LICENSE). Basé sur
[lgtv-vpn](https://github.com/sekrell/lgtv-vpn) de sekrell ; autres crédits dans
[NOTICE.md](NOTICE.md). Sans lien avec OpenVPN Inc. ni LG Electronics.

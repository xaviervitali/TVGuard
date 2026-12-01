# TVGuard — préparation App Store

## ⛔ Bloquant avant toute soumission

Les apps VPN doivent être publiées par un **compte développeur « organisation »** (règle 5.4 de l'App Store Review Guidelines). Le compte actuel (équipe « Xavier Vitali », Team ID `225PH672YX`) est individuel.

1. Créer une personne morale (SASU, EURL…).
2. Obtenir un numéro D-U-N-S pour cette société (gratuit, via Apple).
3. Demander au support Apple Developer la conversion du compte en organisation. Le Team ID est normalement conservé, donc rien à changer dans le projet.

En attendant : **TestFlight interne** (jusqu'à 100 membres de l'équipe App Store Connect, sans validation Apple).

---

## Checklist

### Dans App Store Connect (à faire par toi)
- [ ] Créer l'app : plateforme **tvOS**, bundle ID `com.xaviervitali.TVGuard`, SKU `tvguard-tvos`, langue principale Anglais (ou Français).
- [ ] Coller les textes ci-dessous (EN + FR).
- [ ] Prix : **0,99 €** (palier le plus bas), toutes zones sauf Chine continentale (les VPN y exigent une licence).
- [ ] Catégorie : **Utilitaires** (pas de catégorie secondaire).
- [ ] Classification d'âge : 4+ (aucun contenu sensible).
- [ ] Confidentialité de l'app : **« Données non collectées »**.
- [ ] URL de politique de confidentialité : héberger `docs/privacy.html` (GitHub Pages par ex.) après avoir remplacé `[EMAIL]`.
- [ ] URL d'assistance : même page, ou une page de contact.
- [ ] Captures d'écran tvOS (1920×1080 ou 3840×2160) : `docs/screenshots/`, générées par `Tools/screenshots.sh <udid>`.
- [ ] Conformité export (chiffrement), voir plus bas.
- [ ] Notes pour la validation, avec un fichier `.conf` de test fonctionnel, voir plus bas.

### Upload du build (je peux le faire une fois la fiche créée)
- [ ] Archive Release, upload via Xcode Organizer ou `xcodebuild -exportArchive` (destination upload).
- [ ] Augmenter `CURRENT_PROJECT_VERSION` dans `project.yml` à chaque nouvel upload.

### Conformité export (chiffrement)
TVGuard utilise du chiffrement standard (WireGuard : ChaCha20-Poly1305, Curve25519) pour un tunnel VPN. Ce n'est **pas** une app « sans chiffrement » : la clé `ITSAppUsesNonExemptEncryption` a été retirée de l'Info.plist pour que la question soit posée dans App Store Connect.
- Répondre « oui, l'app utilise du chiffrement » puis « algorithmes standard ».
- À vérifier au moment de la soumission : déclaration de classification annuelle (US, BIS) et éventuelle déclaration ANSSI pour la distribution en France. Les exigences changent ; suivre ce qu'App Store Connect demande à ce moment-là.

### Marque
« WireGuard » est une marque déposée de Jason A. Donenfeld. Ne pas la mettre dans le nom ni le sous-titre de l'app ; l'utiliser seulement de façon descriptive dans le texte (« compatible avec WireGuard® »), avec la mention ci-dessous.

---

## Textes — English

**Name** (30 max) : `TVGuard`
**Subtitle** (30 max) : `Your own VPN on Apple TV`

**Promotional text** (170 max) :
> Bring your own VPN to Apple TV. Send a WireGuard® configuration from your phone in seconds and connect with one click. No account, no tracking.

**Description** :
> TVGuard is a simple VPN client for Apple TV that connects to the VPN server you already use.
>
> Have a WireGuard® configuration file from your VPN provider, your router or your own server? Send it to your Apple TV and connect with one click of the remote.
>
> EASY IMPORT
> • Open "Add a profile" on your TV and scan the QR code with your phone.
> • Pick your .conf file, or paste the configuration, and send it.
> • No typing with the remote, no iCloud, no companion app needed.
>
> SIMPLE
> • All your profiles in one list.
> • One click to connect, one click to disconnect.
> • Works with any WireGuard-compatible provider or self-hosted server.
>
> PRIVATE
> • No account, no ads, no analytics.
> • Your configuration and private keys stay on your Apple TV, in the secure Keychain.
> • TVGuard does not provide VPN servers: your traffic goes only to the server you choose.
>
> One-time purchase, no subscription.
>
> Requires a WireGuard configuration file (.conf) from a VPN provider or your own server. OpenVPN files are not supported yet.
>
> WireGuard is a registered trademark of Jason A. Donenfeld.

**Keywords** (100 max) : `vpn,wireguard,tunnel,privacy,proxy,secure,network,router,conf,server,remote,home,streaming`

---

## Textes — Français

**Nom** : `TVGuard`
**Sous-titre** : `Votre propre VPN sur Apple TV`

**Texte promotionnel** :
> Votre VPN sur Apple TV. Envoyez une configuration WireGuard® depuis votre téléphone en quelques secondes et connectez-vous en un clic. Sans compte, sans pistage.

**Description** :
> TVGuard est un client VPN simple pour Apple TV, qui se connecte au serveur VPN que vous utilisez déjà.
>
> Vous avez un fichier de configuration WireGuard® de votre fournisseur VPN, de votre box ou de votre propre serveur ? Envoyez-le sur votre Apple TV et connectez-vous d'un clic de télécommande.
>
> IMPORT FACILE
> • Ouvrez « Ajouter un profil » sur la TV et scannez le QR code avec votre téléphone.
> • Choisissez votre fichier .conf, ou collez la configuration, et envoyez.
> • Pas de saisie à la télécommande, pas d'iCloud, pas d'app compagnon.
>
> SIMPLE
> • Tous vos profils dans une seule liste.
> • Un clic pour se connecter, un clic pour se déconnecter.
> • Compatible avec tout fournisseur WireGuard ou serveur auto-hébergé.
>
> CONFIDENTIEL
> • Sans compte, sans publicité, sans statistiques.
> • Votre configuration et vos clés privées restent sur votre Apple TV, dans le trousseau sécurisé.
> • TVGuard ne fournit pas de serveurs VPN : votre trafic va uniquement vers le serveur que vous choisissez.
>
> Achat unique, sans abonnement.
>
> Nécessite un fichier de configuration WireGuard (.conf) d'un fournisseur VPN ou de votre propre serveur. Les fichiers OpenVPN ne sont pas encore pris en charge.
>
> WireGuard est une marque déposée de Jason A. Donenfeld.

**Mots-clés** : `vpn,wireguard,tunnel,confidentialité,proxy,sécurité,réseau,box,conf,serveur,maison,streaming`

---

## Notes pour la validation (App Review)

> TVGuard is a VPN client: it does not provide VPN servers. Users import a WireGuard configuration from their own provider or server.
>
> To test:
> 1. Open TVGuard and select "Add a profile". A QR code and a local address (http://<apple-tv-ip>:8080) are shown.
> 2. Open that address from a phone or computer on the same network, and paste the test configuration below (or upload it as a file), then press "Send to Apple TV".
> 3. Allow the VPN configuration when tvOS asks.
> 4. Select the profile to connect.
>
> Test configuration:
> [COLLER ICI UN .conf DE TEST FONCTIONNEL — serveur dédié aux tests, à révoquer après validation]
>
> The local web page only runs while the "Add a profile" screen is open and is reachable only on the local network. No data is collected.

⚠️ Il faut fournir à Apple un serveur WireGuard de test qui fonctionne (une config dédiée, que tu révoqueras après la validation). Sans ça, la validation échoue presque toujours pour une app VPN.

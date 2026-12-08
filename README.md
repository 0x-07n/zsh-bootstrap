# zsh-bootstrap

Installe un environnement Zsh avec Oh My Zsh, Starship et les outils de ligne
de commande sur Debian et Ubuntu (APT), Fedora (DNF), Arch Linux (Pacman) et
openSUSE (Zypper), y compris sous WSL avec une distribution compatible.

## Installation et mise à jour

Pour installer depuis GitHub, exécutez cette commande.

```bash
curl -fsSL https://raw.githubusercontent.com/0x-07n/zsh-bootstrap/main/install.sh | bash
```

Depuis un clone local, exécutez `bash install.sh --local`. Pour installer dans
`${XDG_DATA_HOME:-~/.local/share}/zsh-bootstrap`, exécutez `bash install.sh`.
L'installation demande les droits administrateur uniquement pour les opérations
du gestionnaire de paquets qui en ont besoin. Elle vous propose de définir Zsh
comme shell de connexion. Exécutez ensuite `exec zsh`.

Depuis le dépôt installé, lancez `bash update.sh`, ou `zsh-bootstrap update`.
La mise à jour récupère le dépôt, installe les dépendances manquantes et
actualise les configurations. Si votre copie de `update.sh` date d'avant
cette évolution, récupérez d'abord sa nouvelle version avec
`git pull --ff-only && bash update.sh` depuis le dépôt installé.

Starship et les icônes de terminal utilisent les glyphes Nerd Fonts. Sélectionnez
une Nerd Font dans les réglages de votre terminal, côté Windows si vous utilisez
Windows Terminal avec WSL.

## Configuration

À l'ouverture d'un Zsh interactif dans un terminal, un écran ASCII centré
propose de valider l'authentification sudo. Le mot de passe est masqué et
transmis à sudo. Après une erreur, un avertissement apparaît sous le champ.
Après validation, le terminal est effacé avant d'afficher l'invite Zsh.
Une validation déjà en cache évite l'écran. Les
commandes suivantes profitent du cache aussi longtemps que le prévoit la
configuration sudo de la machine.

Appuyez sur `Ctrl+C` pour accéder au shell sans valider sudo. Pour désactiver
l'écran à chaque démarrage, ajoutez `export ZSH_BOOTSTRAP_SUDO_AUTH=0` à
`~/.zshenv`.

- Oh My Zsh active notamment `command-not-found`, `colored-man-pages` et
  `you-should-use`. Le premier interroge le service de la distribution. Sous
  Fedora, PackageKit utilise le bus système, qui peut être absent sous WSL.
- Sur APT, `update`, `upgrade` et `install` appellent les commandes APT
  correspondantes avec `sudo`.
- Vim et Neovim sont installés, et `EDITOR` et `VISUAL` pointent vers `nvim`.
  Les deux éditeurs chargent le même fichier Vimscript via leur répertoire
  `after/plugin`. Un nouveau fichier `.sh` reçoit le shebang `#!/bin/bash`
  suivi de deux lignes vides, avec le curseur en troisième ligne. La première
  sauvegarde complète à ce chemin ajoute uniquement le droit d’exécution du
  propriétaire. Les scripts déjà présents sont ouverts normalement.

## Illustration de terminal

Lancez `zsh-bootstrap background` dans le terminal à personnaliser.
Le menu propose trois styles de mains en ASCII et une option pour les
désactiver. Vous pouvez aussi choisir directement avec
`zsh-bootstrap background ascii`, `zsh-bootstrap background couleur`,
`zsh-bootstrap background peau` ou `zsh-bootstrap background none`.

### Terminal Linux

Sur Linux, y compris dans une console texte, le choix s’applique aux nouvelles
sessions Zsh interactives du compte. Une image du GIF d’origine est convertie
en caractères et en couleurs de terminal, puis affichée au-dessus de l’invite.
Cet aperçu statique nécessite au moins 64 colonnes et 19 lignes. Le même
affichage est disponible sous WSL quand la session ne fournit pas de profil
Windows Terminal.

### Windows Terminal (WSL)

Depuis un onglet WSL dans Windows Terminal, les trois styles sont des GIF animés.
La commande cible le profil de l’onglet courant et requiert Windows Terminal
1.24 ou plus récent. Elle installe un fragment par profil et copie le GIF choisi
depuis le dépôt. Redémarrez Windows Terminal pour recharger le profil. Si un
fond est déjà défini directement dans les paramètres du profil, retirez-le
dans l’interface de Windows Terminal pour donner la priorité au fragment.
L’option `none` retire le fragment et rétablit l’apparence définie par vos
paramètres Windows Terminal.

## Désinstallation

Si vous avez activé un fond animé sous WSL, retirez-le avec
`zsh-bootstrap background none` depuis chaque profil concerné.

Exécutez `zsh-bootstrap uninstall` ou `bash uninstall.sh` depuis le dépôt
installé. La commande restaure les fichiers personnels remplacés pendant
l'installation et conserve les fichiers modifiés depuis le dernier déploiement.
Les sauvegardes sont stockées dans
`${XDG_STATE_HOME:-~/.local/state}/zsh-bootstrap`. Les sauvegardes produites
par les anciennes versions restent à leur emplacement d’origine.

La désinstallation retire les liens gérés et les clones de plugins créés par
zsh-bootstrap qui sont restés intacts. Elle conserve le dépôt, Oh My Zsh,
Starship, les polices et les paquets système.

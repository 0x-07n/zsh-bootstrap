# zsh-bootstrap

Installe un environnement Zsh avec Oh My Zsh, Starship et les outils de ligne
de commande sur Debian et Ubuntu (APT), Fedora (DNF), Arch Linux (Pacman) et
openSUSE (Zypper), y compris sous WSL avec une distribution compatible.

## Installation et mise à jour

Pour installer depuis GitHub, clonez le dépôt et vérifiez la révision que
vous souhaitez exécuter.

```bash
git clone https://github.com/0x-07n/zsh-bootstrap.git
cd zsh-bootstrap
git log -1
bash install.sh
```

Cette commande installe le dépôt dans
`${XDG_DATA_HOME:-~/.local/share}/zsh-bootstrap`. Pour déployer directement
depuis le clone courant, exécutez `bash install.sh --local`.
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

## Recherche et navigation

L’installation détecte les exécutables déjà disponibles et installe les
outils manquants via le gestionnaire de paquets de la distribution.
`zsh-bootstrap doctor` permet de vérifier leur présence.

| Outil | Usage |
| --- | --- |
| `fzf` | Sélection interactive de chemins, d’entrées d’historique et de résultats de recherche |
| `fd` ou `fdfind` | Liste les chemins, y compris cachés, en respectant les fichiers d’exclusion |
| `bat` ou `batcat` | Affiche le texte avec coloration et numéros de ligne |
| `eza` | Affiche une arborescence, les entrées cachées et les icônes Nerd Font |
| `ripgrep` (`rg`) | Recherche dans le texte d’un projet |
| `zoxide` | Mémorise les répertoires visités pour `z` et `zi` |

| Raccourci ou saisie dans Zsh | Action |
| --- | --- |
| `Ctrl+R` | Recherche dans l’historique et réinsère la commande sélectionnée |
| `Ctrl+T` | Insère un ou plusieurs chemins à la position du curseur |
| `Alt+C` | Change de répertoire |
| `nvim **` puis `Tab` | Complète le chemin avec un aperçu |
| `ssh **` puis `Tab` | Sélectionne un hôte issu de la configuration SSH ou de `known_hosts` |
| `kill **` puis `Tab` | Insère le PID d’un processus actif |
| `Tab` dans FZF | Marque les éléments dans les sélecteurs multiples |
| `Ctrl+U` / `Ctrl+D` dans FZF | Fait défiler l’aperçu |

Tapez `nvim ` (avec une espace finale), puis `Ctrl+T`. Marquez les fichiers
avec `Tab`. Validez la sélection avec `Entrée`, puis exécutez la commande
Neovim avec un second `Entrée`.

| Commande | Action |
| --- | --- |
| `ff [--all]` | Sélectionne des fichiers avec aperçu et affiche leurs chemins |
| `fe [--all]` | Ouvre les fichiers sélectionnés dans Neovim |
| `fr [--all] [motif]` | Met à jour la recherche ripgrep au fil de la frappe et ouvre Neovim à la ligne du résultat |
| `fcd [--all]` | Sélectionne un répertoire et s’y déplace |
| `fh` | Affiche la commande sélectionnée dans l’historique, y compris ses sauts de ligne |
| `z motif` | Se déplace vers un répertoire connu de zoxide |
| `zi [motif]` | Choisit interactivement un répertoire connu de zoxide |

Par exemple, lancez `fr 'TODO|FIXME'` depuis un projet, puis validez un
résultat avec `Entrée`. Par défaut, la recherche inclut les entrées cachées,
respecte les règles d’ignorance et écarte notamment `.git`, `node_modules`,
`.venv` et les caches. `fe --all` et `fr --all 'motif'` lèvent les exclusions
de recherche, avec maintien du filtrage des secrets pour `fr`. La commande
`cd` garde son comportement habituel.

Pour exécuter les tests avec les outils installés, utilisez
`python3 tests/test-navigation.py -v` et `bash tests/test-cheatsheet.sh`.

### Personnalisation et compatibilité

Définissez vos options avant le chargement du module, par exemple dans
`~/.zshenv`. Les valeurs explicites de `FZF_DEFAULT_OPTS`, `FZF_DEFAULT_COMMAND`,
`FZF_CTRL_T_COMMAND`, `FZF_CTRL_T_OPTS`, `FZF_CTRL_R_OPTS`, `FZF_ALT_C_COMMAND`,
`FZF_ALT_C_OPTS` et `FZF_COMPLETION_OPTS` ont priorité sur les valeurs du dépôt.
Par défaut, FZF occupe 60 % du terminal et bascule l’aperçu sous la liste
sur un terminal étroit. Sélectionnez **JetBrainsMono Nerd Font** dans le
terminal pour afficher les icônes d’eza.

- FZF 0.48 et versions ultérieures fournissent l’intégration via `fzf --zsh`.
  Sur les versions antérieures, Zsh charge les scripts fournis par le paquet
  ou sous `FZF_BASE`. Le module utilise des entrées délimitées par NUL
  pour préserver l’historique multiligne avec ces scripts. Voir la
  [documentation FZF](https://github.com/junegunn/fzf#setting-up-shell-integration).
  Les versions récentes de zoxide requièrent FZF 0.51 ou ultérieur pour `zi`.
  [Documentation zoxide](https://github.com/ajeetdsouza/zoxide#3-install-fzf-optional).
- Sur les distributions sans paquet eza dans les dépôts actifs, l’aperçu utilise
  `ls` si l’archive officielle d’eza est également indisponible. Pour eza,
  zoxide et Starship, les archives téléchargées sont vérifiées par SHA-256
  avant installation dans `~/.local/bin`. Si fd manque, les fichiers utilisent
  ripgrep et les répertoires
  utilisent `find`, dont la recherche ne lit pas les règles `.gitignore`.
- Les widgets officiels utilisent des listes de chemins délimitées par des
  sauts de ligne. Pour les noms contenant un saut de ligne ou se terminant
  par une espace, utilisez `fe` ou `fcd`, qui transmettent les chemins
  délimités par NUL. Avec les scripts FZF historiques, utilisez aussi ces
  commandes pour les noms contenant un antislash.
- Les aperçus de contenu sont limités aux fichiers UTF-8 d’au plus 1 Mio.
  Les filtres vérifient les noms usuels de secrets, les cibles des liens et
  les marqueurs de clé privée. Un secret stocké dans un fichier de texte
  ordinaire peut rester visible. L’aperçu de l’historique affiche le texte
  des commandes enregistrées par Zsh.
- Sous WSL, installez les paquets dans la distribution Linux et sélectionnez
  la police dans le profil Windows Terminal. Si Windows Terminal intercepte
  un raccourci, libérez cette combinaison dans les réglages du profil.

## Auto-appariement Neovim

En mode Insertion, Neovim ferme automatiquement les parenthèses, crochets,
accolades, chevrons, guillemets et accents graves. Saisir le délimiteur fermant déjà sous le curseur
le franchit. Retour arrière supprime les deux délimiteurs d’une paire vide.
Dans une paire vide `()`, `{}` ou `[]`, **Entrée** crée une ligne
intermédiaire indentée et aligne le délimiteur fermant sur la ligne ouvrante.
Les guillemets, les accents graves, les chevrons et les paires non vides utilisent l’Entrée habituelle. Le
niveau supplémentaire suit `shiftwidth` (ou `tabstop` si `shiftwidth = 0`),
avec quatre espaces par défaut si la largeur d’indentation n’a pas été
configurée. Les réglages du buffer restent en place, dont `autoindent`,
`smartindent` et `indentexpr`.

Les mappings personnels et ceux des plugins ont priorité. Lorsqu’un menu
de complétion natif est visible, l’Entrée suit le comportement habituel.
Si vous utilisez déjà [nvim-autopairs](https://github.com/windwp/nvim-autopairs),
activez `map_cr = true` dans sa configuration pour lui confier cette touche.
Vous pouvez vérifier le mapping actif avec `:verbose imap <CR>`.

La fonctionnalité est activée par défaut à partir de Neovim 0.7. Pour la
désactiver, ajoutez `vim.g.zsh_bootstrap_autopairs = false` dans votre
`init.lua`, ou `let g:zsh_bootstrap_autopairs = v:false` dans `init.vim`.
Utilisez `vim.b.zsh_bootstrap_autopairs = false` pour la désactiver dans un
buffer particulier.

En Markdown, `gg=G` conserve l’indentation existante des listes et des blocs
lorsqu’aucun moteur d’indentation n’est configuré pour le buffer. Neovim
continue d’utiliser le moteur de chaque type de fichier pour le code.

## Repères visuels Neovim

Dans un script shell, les mots-clés `if`, `then`, `elif`, `else` et `fi`
restent colorés même lorsque le curseur est ailleurs. Les mots-clés d’une
même condition partagent la même nuance de turquoise. Deux nuances
distinguent les conditions successives au premier niveau et les niveaux
d’imbrication. Les délimiteurs reconnus par Neovim,
comme les parenthèses, se mettent aussi en évidence sous le curseur.

Dans les scripts shell, la palette distingue aussi les commandes en cyan,
les chaînes en jaune doux, les variables en violet, les options et tests
en orange, les opérateurs et redirections en corail, et les délimiteurs en
bleu clair. Ajoutez `vim.g.zsh_bootstrap_shell_palette = false` dans
`init.lua` pour retrouver les couleurs de votre thème.

Une ligne signalée en erreur reçoit un fond rouge discret. Les scripts
reconnus comme Bash sont vérifiés avec `bash -n` à l’ouverture, à la
sauvegarde et à la sortie du mode Insertion. Cette commande vérifie la
syntaxe sans exécuter le contenu du script. Pour les autres langages, la
couleur s’applique aux diagnostics fournis par un serveur de langage ou
un linter déjà configuré.

Dans `init.lua`, vous pouvez désactiver chaque option avec
`vim.g.zsh_bootstrap_block_match = false`,
`vim.g.zsh_bootstrap_error_lines = false` ou
`vim.g.zsh_bootstrap_bash_diagnostics = false`.

## Complétion des variables shell

Dans un script shell, tapez `$` ou `${` en mode Insertion pour voir les
variables repérées dans les lignes précédentes du buffer. Les affectations,
les déclarations courantes et les variables de boucle `for` sont prises en
compte. Continuez à taper pour filtrer, puis utilisez **Ctrl+N** ou
**Ctrl+P** pour choisir et **Ctrl+Y** pour valider.

La liste est une aide à la saisie fondée sur le texte du fichier. Elle ne
résout pas la portée des fonctions ni les variables importées. Ajoutez
`vim.g.zsh_bootstrap_shell_completion = false` dans `init.lua` pour
désactiver ce menu.

## Complétion Java

Dans un fichier `.java`, tapez au moins deux caractères en mode Insertion.
Neovim propose les identifiants repérés dans le fichier et les mots-clés
Java correspondants. Continuez à taper pour filtrer, utilisez **Ctrl+N**
ou **Ctrl+P** pour choisir, puis **Ctrl+Y** pour valider.

La recherche se fait dans le texte du buffer et fonctionne sans JDK ni
serveur de langage. Elle ignore la portée des déclarations et laisse la
complétion après un point à votre configuration Java. Ajoutez
`vim.g.zsh_bootstrap_java_completion = false` dans `init.lua` pour désactiver
ce menu.

## Blocs Java en texte grisé

En mode Insertion, tapez un déclencheur seul sur sa ligne, puis appuyez
sur **Tab** pour insérer le bloc. Par exemple, `if` donne `if () {` suivi
du corps indenté et de l’accolade fermante. Le curseur se place dans la
condition. Pour les blocs sans expression à saisir, il se place dans le corps.

| Usage | Déclencheurs |
| --- | --- |
| Conditions et sélection | `if`, `elseif`, `else`, `switch`, `case`, `default` |
| Boucles | `for`, `foreach`, `while`, `do` |
| Exceptions et synchronisation | `try`, `trywith`, `catch`, `finally`, `synchronized` |
| Types et déclarations | `class`, `interface`, `enum`, `record`, `annotation`, `module`, `static` |
| Méthodes et constructeurs | `method`, `constructor`, `main` |

`foreach` insère une boucle `for` améliorée et `trywith` un bloc
`try` avec ressources. Les modèles `case` et `default` utilisent la
syntaxe à flèche. Le nom de classe du constructeur et les autres éléments
dépendant de votre code sont à renseigner. Pour désactiver les blocs Java,
ajoutez `vim.g.zsh_bootstrap_java_snippets = false` dans `init.lua`.

## Blocs shell en texte grisé

Sur une ligne d’un script shell, tapez `if`, `for`, `while` ou `case` en mode
Insertion. Neovim affiche un squelette en gris, y compris les lignes
suivantes. Appuyez sur **Tab** pour l’insérer et placer le curseur à
l’emplacement de la condition, de la liste ou de la valeur. Si vous continuez
à taper, la suggestion disparaît.

Les modèles sont prédéfinis et fonctionnent hors ligne. Les mappings
personnels de Tab et les menus de complétion sont prioritaires. Pour
désactiver les modèles, définissez
`vim.g.zsh_bootstrap_shell_snippets = false` dans `init.lua`.

## Cheatsheet Neovim

La cheatsheet regroupe en français les raccourcis des modes NORMAL, INSERT,
VISUAL et COMMAND. Elle se met à jour quand vous changez de mode. Elle est
masquée au démarrage et s’ouvre par défaut dans un panneau à droite. Vous
pouvez la placer en bas à droite dans une fenêtre flottante à bord arrondi
tout en continuant à éditer. Chaque onglet mémorise sa vue et sa visibilité.

| Touche | Commande | Action |
| --- | --- | --- |
| F2 | `:CheatsheetToggle` | Afficher ou masquer |
| F3 | | Basculer entre le panneau et la fenêtre flottante |
| | `:CheatsheetSidebar` | Afficher le panneau à droite |
| | `:CheatsheetFloat` | Afficher la fenêtre flottante |
| F4 | `:CheatsheetPage` | Parcourir les pages lorsque le contenu dépasse la hauteur disponible |
| | `:CheatsheetPage!` | Revenir à la page précédente |

Si le panneau laisse trop peu de place à l’éditeur, la vue flottante prend le
relais jusqu’à ce que le terminal soit de nouveau assez large. Les deux vues
s’ajustent au redimensionnement. Sous la taille minimale, la cheatsheet se
masque temporairement.

### Personnalisation

Déclarez `vim.g.zsh_bootstrap_cheatsheet` dans votre propre `init.lua` avant
le chargement des plugins. Sous `init.vim`, vous pouvez placer la même
affectation Lua entre `lua << EOF` et `EOF`.

| Option | Défaut | Effet |
| --- | --- | --- |
| `startup` | `false` | Ouvrir la cheatsheet dans l’onglet initial |
| `mode` | `"sidebar"` | Vue initiale, `"sidebar"` ou `"float"` |
| `sidebar_width` | `44` | Largeur du panneau en colonnes, avec un minimum de 22 |
| `min_editor_width` | `40` | Colonnes à réserver à l’édition pour afficher le panneau |
| `float_width` | `48` | Largeur maximale du flottant, hors bordure, avec un minimum de 22 |
| `float_height` | `18` | Hauteur maximale du flottant, hors bordure, avec un minimum de 5 |
| `float_blend` | `10` | Transparence Neovim de 0 à 100 |
| `float_background` | `"NormalFloat"` | Groupe de surbrillance du fond flottant |
| `keys` | `{ toggle = "<F2>", switch = "<F3>", page = "<F4>" }` | Touches globales dans les modes Normal, Insert, Visual, Select et Command. Utilisez `false` pour désactiver une touche |
| `icons` | `false` | Glyphes Nerd Fonts à la place du préfixe ASCII `>` |
| `categories` | `{}` | Liste des identifiants à afficher par mode. Omettez un mode pour afficher toutes ses catégories. Une liste vide le masque |
| `custom` | `{}` | Catégories supplémentaires par mode, avec restriction facultative par type de fichier |

Identifiants utilisables dans `categories` par mode

- **NORMAL** — `cursor`, `words`, `file`, `clipboard`, `edit`, `search`, `history`, `windows`
- **INSERT** — `edit`, `completion`, `cursor`
- **VISUAL** — `selection`, `edit`
- **COMMAND** — `file`, `search`, `buffers`, `windows`

Chaque catégorie personnalisée définit un `id`, un `title` et une liste
`entries` de paires `{ touche, description }`. Le champ facultatif
`filetypes` limite cette catégorie aux types de fichiers indiqués. Les
raccourcis personnalisés décrivent les actions que vous avez configurées
dans Neovim. Vous pouvez les ajouter à tout mode.

```lua
vim.g.zsh_bootstrap_cheatsheet = {
    startup = true,
    mode = "float",
    sidebar_width = 50,
    float_width = 52,
    float_blend = 15,
    keys = { toggle = "<F6>", switch = "<F7>" },
    icons = true,
    categories = {
        NORMAL = { "cursor", "words", "history", "lua" },
    },
    custom = {
        NORMAL = {
            {
                id = "lua",
                title = "Lua",
                filetypes = { "lua" },
                entries = { { ":luafile %", "Exécuter le fichier Lua courant" } },
            },
        },
    },
}
```

Le fond et les raccourcis reprennent les groupes de surbrillance du thème
actif. Pour ajuster les couleurs, votre thème peut définir
`ZshBootstrapCheatsheetTitle`, `ZshBootstrapCheatsheetMode`,
`ZshBootstrapCheatsheetCategory`, `ZshBootstrapCheatsheetKey` et
`ZshBootstrapCheatsheetHint`.

### Compatibilité

La cheatsheet utilise Neovim **0.7 ou plus récent** et fonctionne hors ligne.
Elle est chargée par `after/plugin` depuis `${XDG_CONFIG_HOME:-~/.config}/nvim`.
L’installation, la mise à jour et la désinstallation gèrent ses fichiers
avec les mêmes sauvegardes que les autres configurations du dépôt.

| Distribution | Versions de Neovim dans les dépôts |
| --- | --- |
| [Debian](https://packages.debian.org/source/neovim) | 11 avec 0.4.4, 12 avec 0.7.2, 13 avec 0.10.4 |
| [Ubuntu](https://packages.ubuntu.com/neovim) | 22.04 LTS avec 0.6.1, 24.04 LTS avec 0.9.5, 26.04 LTS avec 0.11.6 |
| [Fedora](https://packages.fedoraproject.org/pkgs/neovim/neovim/) | 44 et 45 avec 0.12.7 |
| [Arch Linux](https://archlinux.org/packages/extra/x86_64/neovim/) | Dépôt roulant, 0.13.0 au moment de la vérification |
| openSUSE | [Leap 16.0](https://download.opensuse.org/distribution/leap/16.0/repo/oss/x86_64/) avec 0.11.3, [Leap 16.1](https://download.opensuse.org/distribution/leap/16.1/repo/oss/x86_64/) avec 0.12.4, [Tumbleweed](https://cdn.opensuse.org/tumbleweed/repo/oss/x86_64/) avec 0.12.7 |

Avec les paquets d’origine de Debian 11 et Ubuntu 22.04, seul le Vimscript
de création des scripts Bash est chargé. Sous WSL, la compatibilité dépend de
la version de Neovim de la distribution. Vim classique continue de charger
le Vimscript Bash.

[`which-key.nvim`](https://github.com/folke/which-key.nvim) est un complément
facultatif à partir de Neovim 0.9.4. Il révèle les mappings disponibles
pendant la saisie d’un préfixe, par exemple `<leader>`. La cheatsheet fournit
un aide-mémoire des commandes de base et des fiches configurables par mode
ou par type de fichier. L’installation de `which-key.nvim` est indépendante.

### Dépannage et validation

- Si F2, F3 ou F4 exécute une autre action, utilisez `:verbose map <F2>`
  ou la touche concernée pour identifier le mapping. Les mappings existants
  et leurs séquences préfixées restent prioritaires. Essayez la commande Ex
  correspondante ou choisissez une touche libre dans `keys`.
- Si `:CheatsheetToggle` est inconnue, vérifiez `nvim --version`, puis
  `:echo stdpath('config')` et `:set loadplugins? runtimepath?`.
  Redémarrez Neovim après le déploiement. Une session lancée avec
  `--clean`, `-u NONE` ou un `NVIM_APPNAME` personnalisé ne charge pas
  l’emplacement XDG standard.
- Si le panneau disparaît après un redimensionnement, agrandissez le terminal
  ou réduisez `sidebar_width` et `min_editor_width`.
- Si les glyphes sont illisibles, laissez `icons = false` ou choisissez
  une Nerd Font dans le terminal.

La suite headless lance Neovim et Vim dans un espace XDG temporaire et valide
le déploiement avec un dépôt Git local. Elle utilise des doublures pour les
services système et les dépendances shell déjà provisionnées.

```bash
bash tests/test-cheatsheet.sh
NVIM=/chemin/vers/nvim VIM_BIN=/chemin/vers/vim bash tests/test-cheatsheet.sh
```

## Fond animé dans Windows Terminal (WSL)

Depuis l’onglet WSL à personnaliser, lancez `zsh-bootstrap background`.
Le menu propose trois GIF de mains en ASCII et une option sans fond
zsh-bootstrap. Vous pouvez aussi choisir directement avec
`zsh-bootstrap background ascii`, `zsh-bootstrap background couleur`,
`zsh-bootstrap background peau` ou `zsh-bootstrap background none`.

La commande cible le profil de l’onglet courant et requiert Windows Terminal
1.24 ou plus récent. Elle installe un fragment par profil et copie le GIF choisi
depuis le dépôt. Redémarrez Windows Terminal pour recharger le profil. Si un
fond est déjà défini directement dans les paramètres du profil, retirez-le
dans l’interface de Windows Terminal pour donner la priorité au fragment.
L’option `none` retire le fragment et rétablit l’apparence définie par vos
paramètres Windows Terminal.

## Désinstallation

Si vous avez activé un fond animé, retirez-le avec
`zsh-bootstrap background none` depuis chaque profil concerné.

Exécutez `zsh-bootstrap uninstall` ou `bash uninstall.sh` depuis le dépôt
installé. La commande restaure les fichiers personnels remplacés pendant
l'installation et conserve les fichiers modifiés depuis le dernier déploiement.
Les sauvegardes sont stockées dans
`${XDG_STATE_HOME:-~/.local/state}/zsh-bootstrap`. Les sauvegardes produites
par les anciennes versions restent à leur emplacement d’origine.

La désinstallation retire les liens gérés et les clones de plugins créés par
zsh-bootstrap qui sont restés intacts. Elle conserve le dépôt, Oh My Zsh,
Starship, les polices, les paquets système et la base de navigation de zoxide.

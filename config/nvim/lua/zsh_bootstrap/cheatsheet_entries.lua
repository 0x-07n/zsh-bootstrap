return {
    NORMAL = {
        { id = "cursor", title = "Curseur", entries = {
            { "h j k l", "Gauche, bas, haut, droite" },
            { "0 ^ $", "Début, premier caractère utile, fin de ligne" },
        } },
        { id = "words", title = "Mots", entries = {
            { "w b e", "Mot suivant, précédent, fin" },
        } },
        { id = "file", title = "Fichier", entries = {
            { "gg / G", "Début / fin du fichier" },
            { "<C-d> / <C-u>", "Descendre / monter d’un demi-écran" },
        } },
        { id = "clipboard", title = "Copier et coller", entries = {
            { "yy / dd", "Copier / couper une ligne" },
            { "p / P", "Coller après / avant" },
        } },
        { id = "edit", title = "Édition", entries = {
            { "x / dw", "Effacer un caractère / un mot" },
            { "ciw / r", "Changer un mot / un caractère" },
        } },
        { id = "search", title = "Recherche", entries = {
            { "/mot / ?mot", "Chercher en avant / arrière" },
            { "n / N", "Résultat suivant / inverse" },
            { ":%s/a/b/g", "Remplacer a par b dans le fichier" },
        } },
        { id = "history", title = "Historique", entries = {
            { "u / <C-r>", "Annuler / rétablir" },
        } },
        { id = "windows", title = "Fichiers, fenêtres et buffers", entries = {
            { ":e fichier", "Ouvrir un fichier" },
            { ":w / :q", "Enregistrer / fermer la fenêtre" },
            { "<C-w> w", "Passer à l’autre fenêtre" },
            { ":bn / :bp", "Buffer suivant / précédent" },
        } },
    },
    INSERT = {
        { id = "edit", title = "Insertion", entries = {
            { "Texte", "Saisir du texte" },
            { "<CR> / <Tab>", "Nouvelle ligne / tabulation" },
            { "<C-w>", "Effacer le mot précédent" },
            { "<C-u>", "Effacer jusqu’au début de l’insertion" },
        } },
        { id = "completion", title = "Autocomplétion", entries = {
            { "<C-n> / <C-p>", "Compléter, choix suivant / précédent" },
            { "<C-y> / <C-e>", "Valider / annuler la suggestion" },
        } },
        { id = "cursor", title = "Curseur", entries = {
            { "Flèches", "Déplacer le curseur" },
            { "<Home> / <End>", "Début / fin de ligne" },
            { "<Esc>", "Revenir au mode NORMAL" },
        } },
    },
    VISUAL = {
        { id = "selection", title = "Sélection", entries = {
            { "v / V / <C-v>", "Caractères / lignes / bloc" },
            { "h j k l", "Étendre ou réduire la sélection" },
            { "o", "Changer d’extrémité" },
        } },
        { id = "edit", title = "Édition", entries = {
            { "y / d", "Copier / supprimer la sélection" },
            { "> / <", "Indenter / désindenter" },
            { "c", "Remplacer par du texte" },
            { "gv", "Rétablir la dernière sélection" },
        } },
    },
    COMMAND = {
        { id = "file", title = "Fichier", entries = {
            { ":w / :wq", "Enregistrer / enregistrer et quitter" },
            { ":q / :qa", "Fermer la fenêtre / quitter tout" },
        } },
        { id = "search", title = "Recherche et remplacement", entries = {
            { "/mot / ?mot", "Chercher en avant / arrière" },
            { ":%s/a/b/gc", "Remplacer avec confirmation" },
        } },
        { id = "buffers", title = "Buffers", entries = {
            { ":ls", "Lister les buffers" },
            { ":b nom", "Afficher un buffer" },
            { ":bn / :bp", "Buffer suivant / précédent" },
            { ":bd", "Fermer le buffer courant" },
        } },
        { id = "windows", title = "Fenêtres", entries = {
            { ":split / :vsplit", "Scinder à l’horizontale / verticale" },
            { ":close / :only", "Fermer ici / garder cette fenêtre" },
        } },
    },
}

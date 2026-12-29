# Exemples prêts à l'emploi

Modèles de scripts et fichiers de config issus de l'environnement
`~/WineGames` documenté dans `../GUIDE-JEUX-WINE-ISOLE.md`.

| Fichier | Rôle |
|---|---|
| `wine-sandbox` | Lanceur générique isolé `bwrap` (montages, réseau coupé via seccomp, manettes). Copie de `~/WineGames/bin/wine-sandbox`. |
| `gen-noinet-seccomp.py` | Génère le filtre seccomp `noinet.seccomp` (AF_UNIX + AF_NETLINK seulement, gère x86_64 et i386/WoW64). |
| `setup-prefix.sh` | Crée/initialise un préfixe Wine `win64` (WoW64) avec pilote Wayland. |
| `play-game.template.sh` | Modèle de lanceur de jeu avec verrou `flock`. À copier et adapter. |
| `install-game.sh` | Installe un jeu depuis un dossier source monté en lecture seule, réseau coupé. |
| `desktop/game.desktop.template` | Modèle de raccourci `.desktop` (bureau ou `~/.local/share/applications`). |
| `test-sandbox.sh` | Vérifie réseau (AF_UNIX/AF_NETLINK OK, AF_INET/INET6/PACKET bloqués) et Wine 64 + 32 bits. |

## Mise en place rapide

```bash
mkdir -p ~/WineGames/bin
cp examples/wine-sandbox examples/gen-noinet-seccomp.py ~/WineGames/bin/
chmod +x ~/WineGames/bin/{wine-sandbox,gen-noinet-seccomp.py}
python3 ~/WineGames/bin/gen-noinet-seccomp.py ~/WineGames/bin/noinet.seccomp

# Préfixe (si besoin)
examples/setup-prefix.sh

# Un nouveau jeu : copier le modèle et adapter les 4 variables en tête
cp examples/play-game.template.sh ~/WineGames/bin/play-mon-jeu
$EDITOR ~/WineGames/bin/play-mon-jeu
chmod +x ~/WineGames/bin/play-mon-jeu

# Raccourci
cp examples/desktop/game.desktop.template ~/.local/share/applications/mon-jeu-isolated.desktop
$EDITOR ~/.local/share/applications/mon-jeu-isolated.desktop

# Vérifier le bac à sable
examples/test-sandbox.sh
```

## Variables utiles

- `WINE_GAMES_ROOT` : racine alternative (défaut `~/WineGames`).
- `WINE_GAMES_ROOT=/tmp/test` permet de tester sans toucher à l'installation réelle.
- `wine-sandbox --net` pour un cas nécessitant réellement Internet (à éviter).

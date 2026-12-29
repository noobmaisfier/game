#!/usr/bin/env bash
# Modèle d'installation d'un jeu Windows dans le bac à sable, hors ligne.
# Le dossier source (extrait d'ISO, installeur téléchargé et scanné) est monté
# en LECTURE SEULE : rien n'est modifié dans ~/Downloads ou ~/Quarantaine.
#
# Usage :
#   ./install-game.sh /chemin/source /chemin/vers/installateur.exe [args...]
#
# Exemple :
#   ./install-game.sh ~/Quarantaine/MonJeu ~/Quarantaine/MonJeu/setup.exe -silent
set -euo pipefail

if [[ $# -lt 2 ]]; then
  echo "Usage: $0 <dossier_source> <chemin_installeur_relative_ou_absolue> [args...]" >&2
  exit 2
fi

ROOT="${WINE_GAMES_ROOT:-$HOME/WineGames}"
SANDBOX="${SANDBOX:-$ROOT/bin/wine-sandbox}"
[[ -x "$SANDBOX" ]] || { echo "Introuvable : $SANDBOX" >&2; exit 1; }

SRC="$(realpath "$1")"; shift
INSTALLER="$1"; shift

[[ -d "$SRC" ]] || { echo "Dossier source introuvable : $SRC" >&2; exit 1; }

# Si l'installeur est donné relativement au dossier source, on le convertit en
# chemin vu depuis le bac à sable (/mnt/src/...).
if [[ "$INSTALLER" != /* ]]; then
  IN_SANDBOX="/mnt/src/$INSTALLER"
else
  IN_SANDBOX="/mnt/src/$(realpath --relative-to="$SRC" "$INSTALLER" 2>/dev/null || basename "$INSTALLER")"
fi

echo "==> Installation hors ligne de $IN_SANDBOX (source en lecture seule : $SRC)"
"$SANDBOX" --ro "$SRC" /mnt/src -- \
  bash -c 'cd /mnt/src && exec wine "$0" "$@"' "$IN_SANDBOX" "$@"

echo "==> Terminé. Le préfixe se trouve dans $ROOT/prefix"

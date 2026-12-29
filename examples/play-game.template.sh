#!/usr/bin/env bash
# Modèle de lanceur isolé pour un jeu Windows.
# Copier sous ~/WineGames/bin/play-<nom>, adapter GAME_NAME/GAME_DIR/GAME_EXE,
# puis : chmod +x ~/WineGames/bin/play-<nom>
set -euo pipefail

ROOT="${WINE_GAMES_ROOT:-$HOME/WineGames}"
GAME_NAME="Mon Jeu"                       # nom affiché dans les notifications
GAME_DIR="$ROOT/games/MonJeu"             # dossier contenant l'exécutable
GAME_EXE="jeu.exe"                        # exécutable à lancer
LOCK_FILE="$ROOT/run/mon-jeu.lock"        # verrou d'instance unique

mkdir -p "$(dirname "$LOCK_FILE")"

# --- Verrou exclusif : une seule instance à la fois ---
exec 9>"$LOCK_FILE"
if ! flock -n 9; then
  msg="$GAME_NAME est déjà lancé."
  notify-send -a "$GAME_NAME" "Jeu déjà en cours" "$msg" 2>/dev/null || echo "$msg" >&2
  exit 0
fi

# --- Lancement dans le bac à sable (réseau coupé par défaut) ---
status=0
"$ROOT/bin/wine-sandbox" -- \
  bash -c 'cd "$1" && shift && exec wine "./$0" "$@"' \
  "$GAME_EXE" "$GAME_DIR" "$@" || status=$?

exit "$status"

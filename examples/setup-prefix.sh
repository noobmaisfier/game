#!/usr/bin/env bash
# Initialise (ou met à jour) un préfixe Wine dédié aux jeux, en mode Wayland.
# Usage : ./setup-prefix.sh [chemin/prefix]
# Par défaut : ~/WineGames/prefix
set -euo pipefail

ROOT="${WINE_GAMES_ROOT:-$HOME/WineGames}"
PREFIX="${1:-$ROOT/prefix}"

mkdir -p "$ROOT"/{bin,games,home,run} "$PREFIX"

export WINEPREFIX="$PREFIX"
export WINEARCH=win64          # WoW64 : supporte aussi les jeux 32 bits
export WINEDLLOVERRIDES="${WINEDLLOVERRIDES:-mscoree,mshtml=}"

echo "==> Initialisation du préfixe : $PREFIX"
wineboot --init

echo "==> Pilote graphique Wayland"
wine reg add 'HKCU\Software\Wine\Drivers' /v Graphics /d wayland /f >/dev/null

echo "==> Arrêt propre du serveur Wine"
wineserver -w || true

cat <<EOF
Préfixe prêt : $PREFIX
Pense à installer les scripts de lancement dans $ROOT/bin et à générer le
filtre hors-réseau :
  python3 gen-noinet-seccomp.py $ROOT/bin/noinet.seccomp
EOF

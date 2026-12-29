#!/usr/bin/env bash
# Vérifie le bac à sable : coupure réseau, AF_UNIX/AF_NETLINK autorisés,
# exécution Wine 64 bits et 32 bits (WoW64).
set -euo pipefail

ROOT="${WINE_GAMES_ROOT:-$HOME/WineGames}"
SANDBOX="${SANDBOX:-$ROOT/bin/wine-sandbox}"
[[ -x "$SANDBOX" ]] || { echo "Introuvable : $SANDBOX" >&2; exit 1; }

fail=0
check() { # label, expected_substring, actual
  if grep -q -- "$2" <<<"$3"; then
    printf 'OK   %s\n' "$1"
  else
    printf 'FAIL %s (attendu : %s)\n%s\n' "$1" "$2" "$3"
    fail=1
  fi
}

echo "== Réseau (dans le bac à sable) =="
out="$("$SANDBOX" -- python3 - <<'PY'
import socket
for name, fam, typ in [("AF_UNIX", socket.AF_UNIX, socket.SOCK_STREAM),
                       ("AF_NETLINK_RAW", socket.AF_NETLINK, socket.SOCK_RAW),
                       ("AF_INET", socket.AF_INET, socket.SOCK_STREAM),
                       ("AF_INET6", socket.AF_INET6, socket.SOCK_STREAM),
                       ("AF_PACKET", 17, socket.SOCK_STREAM)]:
    try:
        socket.socket(fam, typ); print(name, "OK")
    except OSError as e:
        print(name, "BLOQUE", e.errno)
PY
)"
echo "$out"
check "AF_UNIX autorisé"        "AF_UNIX OK"        "$out"
check "AF_NETLINK autorisé"     "AF_NETLINK_RAW OK" "$out"
check "AF_INET bloqué"          "AF_INET BLOQUE"    "$out"
check "AF_INET6 bloqué"         "AF_INET6 BLOQUE"   "$out"
check "AF_PACKET bloqué"        "AF_PACKET BLOQUE"  "$out"

echo "== Wine 64 bits =="
out="$("$SANDBOX" -- wine cmd /c echo SANDBOX_OK 2>&1 | tr -d '\r')"
check "cmd 64 bits" "SANDBOX_OK" "$out"

echo "== Wine 32 bits (WoW64 / i386) =="
out="$("$SANDBOX" -- wine 'C:\windows\syswow64\cmd.exe' /c echo WOW64_OK 2>&1 | tr -d '\r')"
check "cmd 32 bits" "WOW64_OK" "$out"

if [[ $fail -ne 0 ]]; then
  echo "==> Au moins un test a échoué." >&2
  exit 1
fi
echo "==> Tous les tests sont passés."

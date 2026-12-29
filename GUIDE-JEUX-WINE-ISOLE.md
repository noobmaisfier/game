# Guide référentiel — Jeux Windows dans un bac à sable Wine isolé

Ce document récapitule l'environnement mis en place pour jouer à des jeux
Windows (GTA San Andreas, Need for Speed: Hot Pursuit) sous Linux/Wayland,
dans un bac à sable `bwrap` sans réseau et sans accès aux fichiers personnels,
avec support manette USB et branchement à chaud.

---

## 1. Vue d'ensemble

```
~/WineGames/
├── bin/
│   ├── wine-sandbox            # lanceur générique isolé (bwrap)
│   ├── gen-noinet-seccomp.py   # générateur du filtre seccomp hors-réseau
│   ├── noinet.seccomp          # filtre binaire compilé (160 octets, 20 ins.)
│   ├── play-gta-sa             # lanceur GTA San Andreas (verrou flock)
│   └── play-nfs-hp             # lanceur NFS Hot Pursuit (verrou flock)
├── games/
│   └── GTA_SA/                 # installation GTA San Andreas
├── home/                       # HOME factice du bac à sable
├── prefix/                     # préfixe Wine commun (WoW64)
│   └── drive_c/Games/NFS_HP/   # installation NFS Hot Pursuit
├── run/                        # fichiers de verrou (gta-sa.lock, nfs-hp.lock)
└── README.md                   # doc succincte historique
```

- **Wine** : 11.23, mode WoW64 (les jeux 32 bits tournent via le loader
  64 bits ; processus Unix tous x86_64, code 32 bits en mode compatibilité
  i386 dans le même processus).
- **Préfixe commun** : `~/WineGames/prefix`, pilote graphique Wayland natif.
- **Affichage** : Sway/Wayland (écran eDP-1, 1366x768), fenêtres plein écran
  envoyées sur le workspace 7 (choix de l'utilisateur, pas une règle Sway).
- **Accès** : raccourcis bureau et entrées `.desktop` pour chaque jeu.

---

## 2. Installation et configuration du préfixe

### Préfixe et pilote graphique

```bash
WINEPREFIX=~/WineGames/prefix winecfg
# ou directement via le registre :
wine reg add 'HKCU\Software\Wine\Drivers' /v Graphics /d wayland /f
```

`wine-sandbox` force déjà `WINEDLLOVERRIDES=mscoree,mshtml=` et
`WINEDEBUG=-all` (surchargeable via l'environnement).

### GTA San Andreas

- Installé dans `~/WineGames/games/GTA_SA` (`gta_sa.exe`).
- Résolution `1280x768`, widescreen activé : dans `gta_sa.set`, octet/index
  `0x06` pour l'option widescreen. Le fichier est conservé dans le prefix
  (sauvegardes persistantes dans `~/WineGames/prefix/drive_c/users/...`).
- Lanceur : `~/WineGames/bin/play-gta-sa` (verrou `run/gta-sa.lock`).

### Need for Speed: Hot Pursuit

- Source : ISO extraite dans `~/Quarantaine/NFSHP/extracted` (lecture seule).
- Installation silencieuse **dans le bac à sable** :

  ```bash
  ~/WineGames/bin/wine-sandbox --ro "$HOME/Quarantaine/NFSHP/extracted" /mnt/iso -- \
    bash -c 'cd /mnt/iso && exec wine ./EASetup.exe -silent INSTALLLOCATION=C:\Games\NFS_HP'
  ```

- Emplacement : `~/WineGames/prefix/drive_c/Games/NFS_HP` (~7,8 Go).
- **Activation Solidshield** : l'activateur `Crack/NFSHP_Activator.exe` a été
  exécuté **uniquement dans `wine-sandbox`** (réseau coupé, hors ligne) ; il a
  généré :
  `~/WineGames/prefix/drive_c/ProgramData/Solidshield/D0668C6BD41971EE0B2714B9656D1E5E/activ.dat`.
  Le jeu passe l'activation et le menu principal s'affiche.
- **Analyse antivirus** : ClamAV signale `Activation.x86.dll`
  (PUA.Win.Packer.Embedpe-3) et `Crack/NFSHP_Activator.exe`
  (Win.Trojan.Black-5, packé). Exécuté uniquement confiné dans le bac à sable.
- **Hors ligne** : les fonctions en ligne (Autolog, `F1 Connect`,
  `HOT PURSUIT ONLINE`, `AUTOLOG RECOMMENDS`, `NFS NEWS`) sont ignorées ;
  utiliser **CAREER**.
- Lanceur : `~/WineGames/bin/play-nfs-hp` (verrou `run/nfs-hp.lock`).
- Sauvegardes/config : `~/WineGames/prefix/drive_c/users/nm69/Documents/Criterion Games/Need for Speed(TM) Hot Pursuit`.

### Metal Slug Complete PC

- Source : `~/Downloads/rld-mslc.iso` extraite dans `~/Quarantaine/MSLC/extracted`.
- Scan ClamAV : exécutables/DLL OK sauf `Crack/dvm.dll` détecté
  `Win.Trojan.Agent-610981` (loader du crack) — utilisé uniquement dans le
  bac à sable.
- Installation : copie de `files/*` vers
  `~/WineGames/prefix/drive_c/Games/MSLC`, puis remplacement de
  `MetalSlug.exe` et ajout de `dvm.dll` depuis `Crack/`.
- Options d'affichage (readme) : `-W1` (fenêtré), `-R640`, `-R800`, `-R1024`,
  `-R1280` (plein écran) ; par défaut plein écran.
- Lanceur : `~/WineGames/bin/play-metal-slug` (verrou `run/metal-slug.lock`),
  raccourcis `Metal Slug.desktop` et `metal-slug-isolated.desktop`.
- Testé : la fenêtre `SNK Metal Slug Complete PC` s'affiche, splash
  SNK Playmore visible.

### Lanceurs et raccourcis

Chaque lanceur :
1. prend un verrou `flock` exclusif dans `~/WineGames/run/` (empêche les
   instances multiples, prévient via `notify-send`) ;
2. appelle `wine-sandbox` puis `wine ./jeu.exe` depuis le dossier du jeu.

Fichiers `.desktop` installés :
- `~/Desktop/GTA San Andreas.desktop` et `~/.local/share/applications/gta-sa-isolated.desktop`
- `~/Desktop/NFS Hot Pursuit.desktop` et `~/.local/share/applications/nfs-hp-isolated.desktop`

---

## 3. Le bac à sable `wine-sandbox`

Usage :

```bash
wine-sandbox [options] -- <commande> [args...]
  -p, --prefix PATH     préfixe Wine (défaut ~/WineGames/prefix)
  -r, --ro SRC DEST     montage lecture seule supplémentaire
  -w, --rw SRC DEST     montage lecture/écriture supplémentaire
  -n, --net             autorise le réseau (désactivé par défaut)
```

### Isolation (bwrap)

- `--unshare-pid`, `--unshare-uts`, `--die-with-parent`, `--new-session`.
- `--tmpfs /tmp`, `/dev/shm`, `/run` et `$XDG_RUNTIME_DIR` : rien de l'hôte
  n'est visible en écriture hors montages explicites.
- `/usr`, `/bin`, `/lib`, `/lib64`, `/sbin`, `/etc`, `/sys` en lecture seule ;
  `/proc`, `/dev` neufs.
- Seul `~/WineGames` est monté en lecture/écriture (et le préfixe s'il est
  ailleurs). **Pas d'accès au vrai `$HOME`**, ni à `~/.ssh`, ni à Docker.
- Affichage : socket X11 (Xwayland) en ro, socket Wayland en bind, GPU
  (`/dev/dri`, `/dev/nvidia*`), audio (`/dev/snd`, sockets PipeWire/Pulse,
  config Pulse en ro).
- `env -i` : variables nettoyées, `HOME=~/WineGames/home`,
  `XDG_CONFIG_HOME`/`XDG_CACHE_HOME` redirigés, pas de `DBUS_SESSION_BUS_ADDRESS`.

### Manettes USB et branchement à chaud

Montages ajoutés :
- `/dev/input` (`--dev-bind`) : événements evdev ;
- `/dev/hidraw*` (`--dev-bind`) : accès HID brut ;
- `/run/udev` (`--ro-bind`) : base udev ;
- `/sys` (déjà en ro).

Les droits sur `/dev/input` sont accordés par les ACL udev/`systemd-logind`
(`uaccess`, tag `ID_INPUT_JOYSTICK`) ; elles se propagent dans le montage.
La manette identifiée est `hidraw1` (`USB_Gamepad`, vendor `0810`).

### Coupure réseau : filtre seccomp (et non `--unshare-net`)

**Pourquoi pas `--unshare-net`** : dans un namespace réseau séparé, les
événements netlink udev de l'hôte n'arrivent plus, donc le branchement à chaud
de la manette n'est pas détecté. On garde donc le namespace réseau de l'hôte
mais on intercepte l'appel système `socket()`.

**Filtre** (`~/WineGames/bin/gen-noinet-seccomp.py` → `noinet.seccomp`,
20 instructions BPF, 160 octets) :

- Vérifie `arch` (`seccomp_data.arch`) :
  - `AUDIT_ARCH_X86_64` et `AUDIT_ARCH_I386` sont gérés ;
  - toute autre architecture → `SECCOMP_RET_KILL_PROCESS`.
- `socket(domain, ...)` :
  - `domain == AF_UNIX (1)` → autorisé (affichage, audio, IPC locale) ;
  - `domain == AF_NETLINK (16)` → autorisé (udev, hotplug manette) ;
  - tout autre domaine (`AF_INET`, `AF_INET6`, `AF_PACKET`, ...) →
    `EAFNOSUPPORT (97)`.
- x86_64 : `SYS_socket = 41`, ABI x32 (`nr & 0x40000000`) refusée.
- i386 : `SYS_socket = 359` (avec contrôle du domaine) ; `SYS_socketcall = 102`
  refusé (`EPERM`) ; tout le reste autorisé.

Régénérer le filtre après modification :

```bash
python3 ~/WineGames/bin/gen-noinet-seccomp.py ~/WineGames/bin/noinet.seccomp
```

Tests de validation (dans le bac à sable) :

| Opération | Résultat attendu |
|---|---|
| `socket(AF_UNIX, SOCK_STREAM)` | OK |
| `socket(AF_NETLINK, SOCK_RAW)` (udev) | OK |
| `socket(AF_NETLINK, SOCK_STREAM)` | échoue (`EOPNOTSUPP/94`) |
| `socket(AF_INET/AF_INET6/AF_PACKET)` | échoue (`EAFNOSUPPORT/97`) |
| `curl` / accès Internet | échoue |
| `udevadm monitor` | démarre (timeout normal) |
| `wine cmd /c echo` (64 bits) | `SANDBOX_OK` |
| `wine C:\windows\syswow64\cmd.exe /c echo` (32 bits) | `WOW64_OK` |

### Piège important : seccomp et WoW64/i386

Première version du filtre : elle ne ciblait que `AUDIT_ARCH_X86_64` et
renvoyait `KILL_PROCESS` (ou erreur) pour toute autre architecture. Comme
Wine exécute le code 32 bits des jeux en mode compatibilité **i386** dans le
même processus, les appels système 32 bits étaient tués : tous les jeux 32 bits
échouaient immédiatement avec :

```
Application could not be started, or no application associated with the specified file.
ShellExecuteEx failed: 0024:err:start:fatal_error FormatMessage failed
```

La trace `+process` montrait `NtCreateUserProcess` puis plus rien. Un test
`syswow64\cmd.exe` échouait aussi, alors que `cmd.exe` 64 bits fonctionnait.
**Leçon** : un filtre seccomp sur un système avec Wine 32 bits/WoW64 doit
toujours gérer `AUDIT_ARCH_I386` (et `socketcall`).

Note : `--unshare-net` + filtre seccomp (même autorisant tout) échoue de la
même façon pour les jeux 32 bits car le filtre tue i386 — le problème venait
bien du filtre, pas du netns.

---

## 4. Commandes utiles

```bash
# Lancer les jeux
~/WineGames/bin/play-gta-sa
~/WineGames/bin/play-nfs-hp

# Test rapide du bac à sable
~/WineGames/bin/wine-sandbox -- wine cmd /c echo SANDBOX_OK
~/WineGames/bin/wine-sandbox -- wine 'C:\windows\syswow64\cmd.exe' /c echo WOW64_OK

# Vérifier la coupure réseau dans le bac à sable
~/WineGames/bin/wine-sandbox -- python3 - <<'PY'
import socket
for name, fam in [("UNIX",1),("NETLINK",16),("INET",2),("INET6",10),("PACKET",17)]:
    try:
        socket.socket(fam, socket.SOCK_STREAM); print(name, "OK")
    except OSError as e:
        print(name, "BLOQUE", e.errno)
PY

# Installer un jeu depuis un dossier/ISO extraite (lecture seule)
~/WineGames/bin/wine-sandbox --ro "$HOME/Downloads/MonJeu" /mnt/jeu -- \
  bash -c 'cd /mnt/jeu && exec wine ./setup.exe'

# Autoriser le réseau pour un cas précis (à éviter pour NFS)
~/WineGames/bin/wine-sandbox --net -- wine 'C:\Games\MonJeu\jeu.exe'
```

---

## 5. Dépannage

| Symptôme | Cause probable / solution |
|---|---|
| `Application could not be started` + `ShellExecuteEx failed` | Filtre seccomp qui tue l'architecture i386 — vérifier `gen-noinet-seccomp.py` et régénérer `noinet.seccomp`. |
| Jeu 32 bits ne démarre qu'avec `--net` | Même cause : filtre seccomp. |
| Le jeu démarre mais fenêtre invisible | Fenêtre envoyée sur le workspace 7 (choix utilisateur) : basculer sur le workspace 7. |
| Manette non détectée à chaud | Vérifier que `/dev/input`, `/dev/hidraw*`, `/run/udev` sont montés ; que le filtre autorise `AF_NETLINK` ; ACL udev (`udevadm info`). |
| `bwrap: Unable to set up system call filtering ... EINVAL` | Programme eBPF invalide (sauts hors limites, dernière instruction non-terminale) — vérifier avec le générateur. |
| Jeu déjà lancé | Un verrou `flock` est actif dans `~/WineGames/run/` ; attendre la fin ou supprimer le verrou si le processus est mort. |
| NFS : erreurs Autolog / connexion | Normal hors ligne ; ignorer et choisir **CAREER**. |

---

## 6. Sécurité, licences et limites

- Le bac à sable protège les fichiers personnels et le réseau ; **ce n'est pas
  une garantie d'innocuité** d'un exécutable non fiable. Les exécutables
  téléchargés sont analysés (ClamAV) et exécutés uniquement dans `bwrap`.
- Version d'essai de NFS Hot Pursuit : l'activateur tiers (`Win.Trojan.Black-5`
  selon ClamAV) a été exécuté uniquement confiné et hors ligne ; à ne pas
  exécuter hors bac à sable. Jeu utilisé strictement hors ligne.
- Ne pas télécharger de jeux depuis des sources non autorisées (The Pirate
  Bay, etc.) : privilégier Steam, GOG, Humble Bundle ou une copie déjà
  possédée.
- Les données de jeu/sauvegardes sont dans `~/WineGames/prefix` et
  `~/WineGames/home` ; supprimer ces dossiers efface tout.

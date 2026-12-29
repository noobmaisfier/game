#!/usr/bin/env python3
"""Génère le filtre seccomp utilisé par wine-sandbox pour bloquer le réseau
tout en laissant passer AF_UNIX (affichage, audio, IPC locale) et AF_NETLINK
(événements udev pour le branchement à chaud des manettes).

Gère les deux architectures x86_64 et i386 (Wine exécute du code 32 bits en
mode compatibilité i386 dans le même processus)."""
import struct
import sys

BPF_LD = 0x00
BPF_W = 0x00
BPF_ABS = 0x20
BPF_JMP = 0x05
BPF_JEQ = 0x10
BPF_JSET = 0x40
BPF_K = 0x00
BPF_RET = 0x06

ALLOW = 0x7FFF0000
ERRNO = 0x00050000
KILL_PROCESS = 0x80000000

AUDIT_ARCH_X86_64 = 0xC000003E
AUDIT_ARCH_I386 = 0x40000003
NR_SOCKET_X64 = 41
NR_SOCKET_I386 = 359
NR_SOCKETCALL_I386 = 102
AF_UNIX = 1
AF_NETLINK = 16
EAFNOSUPPORT = 97
EPERM = 1

ins = []
labels = {}
fixups = []


def label(name):
    labels[name] = len(ins)


def emit(code, jt=0, jf=0, k=0):
    ins.append([code, jt, jf, k])


def emit_jump(code, k, jt_label=None, jf_label=None):
    idx = len(ins)
    ins.append([code, 0, 0, k])
    if jt_label is not None:
        fixups.append((idx, "jt", jt_label))
    if jf_label is not None:
        fixups.append((idx, "jf", jf_label))


# --- dispatch architecture ---
emit(BPF_LD | BPF_W | BPF_ABS, k=4)                                   # arch
emit_jump(BPF_JMP | BPF_JEQ | BPF_K, AUDIT_ARCH_X86_64, "x64")
emit_jump(BPF_JMP | BPF_JEQ | BPF_K, AUDIT_ARCH_I386, "i386")
emit(BPF_RET | BPF_K, k=KILL_PROCESS)

# --- x86_64 ---
label("x64")
emit(BPF_LD | BPF_W | BPF_ABS, k=0)                                   # nr
emit_jump(BPF_JMP | BPF_JSET | BPF_K, 0x40000000, "deny")             # ABI x32
emit_jump(BPF_JMP | BPF_JEQ | BPF_K, NR_SOCKET_X64, None, "allow")
emit(BPF_LD | BPF_W | BPF_ABS, k=16)                                  # args[0] = domain
emit_jump(BPF_JMP | BPF_JEQ | BPF_K, AF_UNIX, "allow")
emit_jump(BPF_JMP | BPF_JEQ | BPF_K, AF_NETLINK, "allow")
emit(BPF_RET | BPF_K, k=ERRNO | EAFNOSUPPORT)

# --- i386 (compatibilité) ---
label("i386")
emit(BPF_LD | BPF_W | BPF_ABS, k=0)                                   # nr
emit_jump(BPF_JMP | BPF_JEQ | BPF_K, NR_SOCKET_I386, "i386_domain")
emit_jump(BPF_JMP | BPF_JEQ | BPF_K, NR_SOCKETCALL_I386, "deny", "allow")
label("i386_domain")
emit(BPF_LD | BPF_W | BPF_ABS, k=16)                                  # args[0] = domain
emit_jump(BPF_JMP | BPF_JEQ | BPF_K, AF_UNIX, "allow")
emit_jump(BPF_JMP | BPF_JEQ | BPF_K, AF_NETLINK, "allow")
emit(BPF_RET | BPF_K, k=ERRNO | EAFNOSUPPORT)

label("allow")
emit(BPF_RET | BPF_K, k=ALLOW)
label("deny")
emit(BPF_RET | BPF_K, k=ERRNO | EPERM)

# Résolution des sauts (uniquement vers l'avant dans ce programme).
for idx, field, target in fixups:
    off = labels[target] - (idx + 1)
    if not 0 <= off <= 255:
        raise SystemExit(f"saut invalide {idx} -> {target} ({off})")
    ins[idx][1 if field == "jt" else 2] = off

data = b"".join(struct.pack("<HBBI", *i) for i in ins)
out = sys.argv[1] if len(sys.argv) > 1 else "-"
if out == "-":
    sys.stdout.buffer.write(data)
else:
    with open(out, "wb") as f:
        f.write(data)
    print(f"Filtre seccomp écrit : {out} ({len(data)} octets, {len(ins)} instructions)")

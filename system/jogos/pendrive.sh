#!/usr/bin/env bash
# Pendrive de jogos. Instalado em /usr/local/lib/carvalhoos por scripts/instalar-pendrive.sh.
#   pendrive.sh abrir sdb1       (o sistema chama ao espetar um pendrive; sem a chave deste console, ignora)
#   pendrive.sh preparar [sdb1]  (cria as pastas e a chave; não formata nem apaga nada)
set -uo pipefail
LIB="$(dirname "$(readlink -f "$0")")"
CHAVE=/etc/carvalhoos/pendrive.chave
USUARIO="$(cat /etc/carvalhoos/usuario)"

erro() { echo "ERRO: $*" >&2; exit 1; }
[[ $EUID -eq 0 ]] || erro "rode com sudo"

montar() { # $1 = sdb1, $2 = ro ou rw
    local tipo opcoes
    [[ "$1" =~ ^[a-z0-9]+$ && -b "/dev/$1" ]] || erro "pendrive não encontrado: $1"
    tipo="$(blkid -p -o value -s TYPE "/dev/$1")"
    opcoes="$2,nosuid,nodev,noexec,uid=$(id -u "$USUARIO"),gid=$(id -g "$USUARIO"),umask=077"
    case "$tipo" in
        vfat) opcoes+=",utf8" ;;
        exfat) ;;
        *) erro "formato ${tipo:-desconhecido}: use um pendrive FAT32 ou exFAT" ;;
    esac
    M="/run/carvalho-pendrive/$1"
    mkdir -p "$M"
    mount -t "$tipo" -o "$opcoes" "/dev/$1" "$M" || erro "não consegui abrir o pendrive"
    trap 'umount "$M" 2>/dev/null; rmdir "$M" 2>/dev/null' EXIT
}
como_usuario() { runuser -u "$USUARIO" -- env HOME="$(getent passwd "$USUARIO" | cut -d: -f6)" python3 "$LIB/jogos.py" "$@"; }

case "${1:-}" in
    preparar)
        d="${2:-}"
        if [[ -z "$d" ]]; then
            mapfile -t achados < <(lsblk -rno NAME,TRAN,FSTYPE,PKNAME | awk '$2 == "usb" {usb[$1] = 1} (usb[$1] || usb[$NF]) && /vfat|exfat/ {print $1}')
            [[ ${#achados[@]} -eq 1 ]] || erro "encontrei ${#achados[@]} pendrives FAT32 ou exFAT; deixe só um, ou diga qual: preparar sdb1 (veja com lsblk)"
            d="${achados[0]}"
        fi
        # A partição do sistema nunca é aceita
        ! findmnt -rno TARGET "/dev/$d" >/dev/null || erro "$d está em uso pelo sistema"
        montar "$d" rw
        como_usuario preparar "$M/CarvalhoOS" || erro "não consegui gravar no pendrive"
        cat "$CHAVE" >"$M/CarvalhoOS/chave.txt" || erro "não consegui gravar no pendrive"
        umount "$M" && echo "Pronto: pendrive preparado. Coloque os jogos nele pelo computador."
        ;;
    abrir)
        montar "${2:-}" ro
        if [[ ! -f "$M/CarvalhoOS/chave.txt" ]] || [[ "$(head -c 200 "$M/CarvalhoOS/chave.txt" | tr -d '\r\n ')" != "$(cat "$CHAVE")" ]]; then
            echo "pendrive sem a chave deste console: ignorado"
            exit 0
        fi
        mount -o remount,rw "$M" || echo "pendrive protegido: o relatório fica só no console"
        como_usuario importar "$M/CarvalhoOS"
        r=$?
        sync
        umount "$M"
        [[ $r -eq 0 || $r -eq 10 ]] || erro "a cópia falhou"
        # Pendrive esquecido no console, sem novidade: ligar não precisa reabrir o menu
        if [[ $r -eq 0 && "$(cut -d. -f1 /proc/uptime)" -lt 120 ]]; then exit 0; fi
        while pgrep -f runcommand/runcommand.sh >/dev/null; do sleep 2; done
        runuser -u "$USUARIO" -- touch /tmp/es-restart
        pkill -f '^/opt/retropie/supplementary/emulationstation/emulationstation( |$)' || rm -f /tmp/es-restart
        ;;
    *) erro "use: preparar [sdb1] ou abrir sdb1" ;;
esac

#!/usr/bin/env bash
# Instala jogos e BIOS só de espetar um pendrive preparado.
#   sudo bash scripts/instalar-pendrive.sh               (uma vez)
#   sudo bash scripts/instalar-pendrive.sh --preparar    (com um pendrive FAT32 ou exFAT espetado)
#   sudo bash scripts/instalar-pendrive.sh --desfazer    (os jogos ficam)
set -Eeuo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RAIZ="${CARVALHO_RAIZ:-}" # só para testes: usa uma pasta no lugar de /

erro() { echo "ERRO: $*" >&2; exit 1; }

case "${1:-}" in
    "" | --desfazer | --preparar) ;;
    *) erro "opção desconhecida: $1" ;;
esac
if [[ -z "$RAIZ" && $EUID -ne 0 ]]; then erro "rode com sudo"; fi
USUARIO="${SUDO_USER:-}"
[[ -n "$USUARIO" && "$USUARIO" != root ]] || erro "rode com sudo a partir do usuário do console, não como root"
LIB="$RAIZ/usr/local/lib/carvalhoos"
REGRA="$RAIZ/etc/udev/rules.d/99-carvalho-pendrive.rules"
SERVICO="$RAIZ/etc/systemd/system/carvalho-pendrive@.service"

if [[ "${1:-}" == --desfazer ]]; then
    rm -f "$REGRA" "$SERVICO" "$LIB/pendrive.sh" "$LIB/scripts/conferir-jogos.sh" "$LIB/config/catalogo.txt"
    rm -f "$RAIZ/etc/carvalhoos/pendrive.chave" "$RAIZ/etc/carvalhoos/usuario"
    rmdir "$RAIZ/etc/carvalhoos" "$LIB/scripts" "$LIB/config" 2>/dev/null || true
    if [[ -z "$RAIZ" ]]; then systemctl daemon-reload; udevadm control --reload; fi
    echo "O console não aceita mais pendrives de jogos. Os jogos já copiados ficam."
    exit
fi

mkdir -p "$LIB/scripts" "$LIB/config" "$RAIZ/etc/carvalhoos" "$(dirname "$REGRA")" "$(dirname "$SERVICO")"
cp "$REPO/system/jogos/jogos.py" "$REPO/system/jogos/pendrive.sh" "$LIB/"
cp "$REPO/scripts/conferir-jogos.sh" "$LIB/scripts/"
cp "$REPO/config/catalogo.txt" "$LIB/config/"
chmod 755 "$LIB/pendrive.sh"
echo "$USUARIO" >"$RAIZ/etc/carvalhoos/usuario"
# Sem esta chave, o pendrive de um cliente não instala nada
if [[ ! -s "$RAIZ/etc/carvalhoos/pendrive.chave" ]]; then
    (umask 077; od -An -N16 -tx1 /dev/urandom | tr -d ' \n' >"$RAIZ/etc/carvalhoos/pendrive.chave")
fi
cat >"$REGRA" <<'FIM'
ACTION=="add", SUBSYSTEM=="block", ENV{ID_BUS}=="usb", ENV{ID_FS_TYPE}=="vfat|exfat", TAG+="systemd", ENV{SYSTEMD_WANTS}+="carvalho-pendrive@%k.service"
FIM
cat >"$SERVICO" <<'FIM'
[Unit]
Description=Jogos do pendrive (%i)

[Service]
Type=oneshot
ExecStart=/usr/local/lib/carvalhoos/pendrive.sh abrir %i
Nice=10
IOSchedulingClass=idle
FIM
if [[ -z "$RAIZ" ]]; then systemctl daemon-reload; udevadm control --reload; fi
if [[ "${1:-}" == --preparar ]]; then exec "$LIB/pendrive.sh" preparar; fi
echo "Pronto. Espete um pendrive FAT32 ou exFAT e rode de novo com --preparar (só na primeira vez)."

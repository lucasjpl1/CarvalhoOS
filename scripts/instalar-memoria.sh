#!/usr/bin/env bash
# Folga de memória para o Raspberry Pi de 1 GB: liga a memória comprimida (zram) no boot.
#   sudo bash scripts/instalar-memoria.sh
#   sudo bash scripts/instalar-memoria.sh --desfazer    (vale depois de reiniciar)
set -Eeuo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RAIZ="${CARVALHO_RAIZ:-}" # só para testes: usa uma pasta no lugar de /
SERVICO="$RAIZ/etc/systemd/system/carvalho-memoria.service"
PROGRAMA="$RAIZ/usr/local/lib/carvalhoos/memoria.sh"

erro() { echo "ERRO: $*" >&2; exit 1; }
if [[ -z "$RAIZ" && $EUID -ne 0 ]]; then erro "rode com sudo"; fi

case "${1:-}" in
    "") ;;
    --desfazer)
        [[ -n "$RAIZ" ]] || systemctl disable carvalho-memoria.service 2>/dev/null || true
        rm -f "$SERVICO" "$PROGRAMA"
        echo "Memória comprimida desligada. Reinicie o console."
        exit
        ;;
    *) erro "opção desconhecida: $1" ;;
esac
mkdir -p "$(dirname "$SERVICO")" "$(dirname "$PROGRAMA")"
cp "$REPO/system/memoria/memoria.sh" "$PROGRAMA"
chmod 755 "$PROGRAMA"
cat >"$SERVICO" <<'FIM'
[Unit]
Description=Memória comprimida do CarvalhoOS
After=systemd-modules-load.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/lib/carvalhoos/memoria.sh

[Install]
WantedBy=multi-user.target
FIM
if [[ -z "$RAIZ" ]]; then
    systemctl daemon-reload
    systemctl enable --now carvalho-memoria.service
fi
echo "Memória comprimida ligada."

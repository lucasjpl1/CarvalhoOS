#!/usr/bin/env bash
# Do sistema recém-gravado ao console pronto, em um comando. Guia: docs/GUIA.md
#   sudo bash scripts/instalar-tudo.sh
# Pode ser repetido: continua de onde parou e pula o que já está pronto.
set -Eeuo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
erro() { echo; echo "PAROU: $*" >&2; exit 1; }
[[ $# -eq 0 ]] || erro "opção desconhecida: $1"
[[ $EUID -eq 0 ]] || erro "rode com sudo"
USUARIO="${SUDO_USER:-}"
[[ -n "$USUARIO" && "$USUARIO" != root ]] || erro "rode com sudo a partir do usuário do console, não como root"
CASA="$(getent passwd "$USUARIO" | cut -d: -f6)"
SETUP="$CASA/RetroPie-Setup"
MENU=/opt/retropie/configs/all/emulationstation

. /etc/os-release
[[ "${VERSION_CODENAME:-}" == bookworm ]] || erro "este sistema é ${PRETTY_NAME:-desconhecido}. Grave o Raspberry Pi OS (Legacy, 64-bit) Lite, baseado no Debian 12"
[[ "$(df --output=avail -m / | tail -1)" -gt 4000 ]] || erro "faltam 4 GB livres no cartão"

PASSO=""
passo() { PASSO="$1"; printf '\n=== %s ===\n' "$1"; }
trap 'echo; echo "PAROU em: $PASSO. Confira a internet e rode o mesmo comando de novo." >&2' ERR

passo "1 de 8: memória"
bash "$REPO/scripts/instalar-memoria.sh"

passo "2 de 8: programas do sistema"
faltam=()
for p in git g++ libdrm-dev python3 curl; do dpkg -s "$p" 2>/dev/null | grep -q '^Status: install ok installed' || faltam+=("$p"); done
if [[ ${#faltam[@]} -gt 0 ]]; then apt-get update; apt-get install -y "${faltam[@]}"; else echo "já instalados"; fi

passo "3 de 8: RetroPie (a parte mais demorada)"
[[ -f "$SETUP/retropie_packages.sh" ]] || runuser -u "$USUARIO" -- git clone --depth=1 https://github.com/RetroPie/RetroPie-Setup.git "$SETUP"
if [[ -x /opt/retropie/supplementary/emulationstation/emulationstation && -x /opt/retropie/emulators/retroarch/bin/retroarch ]]; then
    echo "já instalado"
else
    (cd "$SETUP" && ./retropie_packages.sh setup basic_install) </dev/null
    [[ -x /opt/retropie/supplementary/emulationstation/emulationstation ]] || erro "o RetroPie não instalou o menu; veja os registros em $SETUP/logs"
fi
[[ -f /opt/retropie/configs/all/autostart.sh ]] || (cd "$SETUP" && ./retropie_packages.sh autostart enable) </dev/null

passo "4 de 8: abertura"
bash "$REPO/scripts/instalar-boot.sh"

passo "5 de 8: emuladores e jogos livres"
JOGOS=0
bash "$REPO/scripts/instalar-jogos.sh" --consoles || JOGOS=$? # um emulador que falha não impede o resto

passo "6 de 8: visual"
# Se o menu abriu antes de existir um console, ele criou uma lista de exemplo que esconde todos os outros
if grep -qs "Here's an example system to get you started" "$MENU/es_systems.cfg" && [[ -f /etc/emulationstation/es_systems.cfg ]]; then
    rm "$MENU/es_systems.cfg"
    echo "lista de exemplo do menu removida"
fi
bash "$REPO/scripts/instalar-tema.sh"

passo "7 de 8: pendrive de jogos"
bash "$REPO/scripts/instalar-pendrive.sh"

passo "8 de 8: modo quiosque"
if grep -qs "<inputConfig" "$MENU/es_input.cfg"; then # o arquivo existe vazio antes do controle
    bash "$REPO/scripts/instalar-quiosque.sh"
    PROXIMO="Tudo pronto. Reinicie: sudo reboot"
else
    echo "ainda não: falta configurar o controle"
    PROXIMO="Falta só o controle:
  1. sudo reboot
  2. Na TV, segure um botão do controle e siga as instruções na tela.
  3. Rode este mesmo comando de novo, para ligar o modo quiosque."
fi

echo
runuser -u "$USUARIO" -- bash "$REPO/scripts/conferir-console.sh" || true
[[ $JOGOS -eq 0 ]] || printf '\nATENÇÃO: algum emulador ou jogo não foi instalado (veja o ERRO no passo 5). Rode de novo para tentar outra vez.\n'
printf '\n%s\n' "$PROXIMO"

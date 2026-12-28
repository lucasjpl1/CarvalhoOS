#!/usr/bin/env bash
# Confere o console inteiro e diz o que falta. Só lê, não altera nada.
#   bash scripts/conferir-console.sh
# Sai com 1 se algo essencial faltar.
set -uo pipefail
[[ $EUID -ne 0 ]] || { echo "ERRO: rode sem sudo, com o usuário do console" >&2; exit 2; }
O=/opt/retropie; C=$O/configs/all; M=$C/emulationstation; LIB=/usr/local/lib/carvalhoos; FALTA=0
certo() { echo "  [ok]    $1"; }
falta() { echo "  [FALTA] $1"; FALTA=1; }
aviso() { echo "  [ver]   $1"; }
tem() { if eval "$2"; then certo "$1"; else falta "$1${3:+: $3}"; fi; }

echo "SISTEMA"
. /etc/os-release
tem "Debian 12 (Bookworm)" '[[ "${VERSION_CODENAME:-}" == bookworm ]]' "este é ${PRETTY_NAME:-desconhecido}"
read -r total livre < <(awk '/^MemTotal/{t=$2} /^MemAvailable/{a=$2} END{print int(t/1024), int(a/1024)}' /proc/meminfo)
certo "RAM: $total MB, $livre MB livres agora"
tem "memória comprimida" 'grep -q "^/dev/zram" /proc/swaps' "rode instalar-memoria.sh"
gb=$(($(df --output=avail -m / | tail -1) / 1024))
if [[ $gb -ge 2 ]]; then certo "cartão: $gb GB livres"; else falta "cartão quase cheio: $gb GB livres"; fi
if command -v vcgencmd >/dev/null; then
    t=$(vcgencmd measure_temp | grep -oE '[0-9]+' | head -1); f=$(vcgencmd get_throttled | cut -d= -f2)
    if [[ $t -lt 80 ]]; then certo "temperatura: $t °C"; else falta "temperatura: $t °C, melhore a ventilação"; fi
    if [[ "$f" == 0x0 ]]; then certo "fonte de energia"; else aviso "a fonte já ficou fraca ou o Pi esquentou desde que ligou (código $f)"; fi
fi
n=$(systemctl --failed --no-legend | wc -l)
if [[ $n -eq 0 ]]; then certo "nenhum serviço com falha"; else aviso "$n serviço(s) com falha: $(systemctl --failed --no-legend --plain | awk '{print $1}' | xargs)"; fi
n=$(journalctl -q --no-pager --since "-7 days" 2>/dev/null | grep -cE "CarvalhoOS: jogo encerrado, sem memória|Out of memory: Killed process")
[[ $n -eq 0 ]] || aviso "$n programa(s) fechado(s) por falta de memória nos últimos 7 dias"

echo "MENU"
tem "RetroPie" '[[ -x $O/supplementary/emulationstation/emulationstation ]]'
tem "abre sozinho ao ligar" '[[ -f $C/autostart.sh ]]'
tem "abertura da Carvalho" '[[ -f /etc/profile.d/04-carvalho-splash.sh ]]' "rode instalar-boot.sh"
tem "visual da Carvalho" 'grep -qs "name=\"ThemeSet\" value=\"carvalho\"" $M/es_settings.cfg' "rode instalar-tema.sh"
tem "controle configurado" 'grep -qs "<inputConfig" $M/es_input.cfg' "na TV, segure um botão do controle"
tem "modo quiosque" '[[ -f /etc/profile.d/09-carvalho-quiosque.sh ]]' "rode instalar-quiosque.sh, depois do controle"
tem "pendrive de jogos" '[[ -x $LIB/pendrive.sh ]]' "rode instalar-pendrive.sh"

echo "EMULADORES"
bons=0
for m in lr-fbneo lr-mame2003-plus lr-snes9x lr-fceumm lr-mupen64plus-next lr-gambatte lr-mgba lr-genesis-plus-gx lr-picodrive \
    lr-flycast lr-pcsx-rearmed ppsspp lr-beetle-pce-fast lr-stella2014 lr-beetle-ngp; do
    if compgen -G "$O/*/$m/*" >/dev/null; then bons=$((bons + 1)); else falta "$m"; fi
done
certo "$bons de 15 instalados"

if [[ -f $LIB/jogos.py ]]; then python3 $LIB/jogos.py bios; fi
echo "JOGOS DO CATÁLOGO"
bash "$(dirname "${BASH_SOURCE[0]}")/conferir-jogos.sh" | sed 's/^/  /'
echo
if [[ $FALTA -eq 0 ]]; then echo "Console completo."; else echo "Há itens marcados com FALTA acima."; fi
exit $FALTA

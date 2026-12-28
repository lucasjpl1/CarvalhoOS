#!/usr/bin/env bash
# Testa a cópia de jogos e BIOS do pendrive e a memória comprimida, sem tocar no sistema. Rodar no Linux:
#   bash tests/test-pendrive.sh
set -uo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
RUIM=0
ok() { if eval "$2"; then echo "ok    $1"; else echo "FALHA $1"; RUIM=1; fi; }
export CARVALHO_RAIZ="$T/raiz" SUDO_USER=pi HOME="$T/casa" CARVALHO_RESERVA=0
R="$HOME/RetroPie/roms"; B="$HOME/RetroPie/BIOS"; M="$CARVALHO_RAIZ/opt/retropie/configs/all/emulationstation"
P="$T/pendrive"; L="$CARVALHO_RAIZ/usr/local/lib/carvalhoos"
mkdir -p "$R"/{snes,psx,arcade,ports} "$B" "$M/themes/carvalho"/{snes,auto-allgames,retropie} "$CARVALHO_RAIZ/etc/emulationstation"
for c in snes auto-allgames retropie; do echo '<theme/>' >"$M/themes/carvalho/$c/theme.xml"; done
{
    echo '<systemList>'
    for s in "snes|.sfc .smc .zip .SFC" "psx|.cue .chd .img .m3u" "arcade|.zip" "ports|.sh"; do
        echo "<system><name>${s%|*}</name><path>/home/pi/RetroPie/roms/${s%|*}</path><extension>${s#*|}</extension><theme>${s%|*}</theme></system>"
    done
    echo '</systemList>'
} >"$CARVALHO_RAIZ/etc/emulationstation/es_systems.cfg"

ok "instala o pendrive" 'bash "$REPO/scripts/instalar-pendrive.sh" >/dev/null'
CH="$CARVALHO_RAIZ/etc/carvalhoos/pendrive.chave"; antes="$(cat "$CH")"
bash "$REPO/scripts/instalar-pendrive.sh" >/dev/null
ok "chave aleatória, mantida ao reinstalar" '[[ ${#antes} -eq 32 && "$(cat "$CH")" == "$antes" ]]'
J() { python3 "$L/jogos.py" "$@"; }
J preparar "$P"
ok "prepara as pastas" '[[ -d "$P/Jogos/Super Nintendo" && -d "$P/BIOS" && -s "$P/LEIA-ME.txt" ]]'
J importar "$P"; ok "pendrive vazio não é novidade" '[[ $? -eq 0 ]]'

sn="$P/Jogos/Super Nintendo"; ps="$P/Jogos/PlayStation"
echo jogo >"$sn/Jogo Um (USA).SFC"; echo x >"$sn/virus.exe"; echo x >"$sn/.oculto.sfc"; mkdir -p "$sn/Luta"; echo b >"$sn/Luta/Jogo Dois.smc"
printf '\x89PNG\r\n\x1a\n\0\0\0\rIHDR\0\0\2\0\0\0\1\x80' >"$sn/Jogo Um (USA).png"
printf '\x89PNG\r\n\x1a\n\0\0\0\rIHDR\0\0\x20\0\0\0\x20\0' >"$sn/Luta/Jogo Dois.png"
echo c >"$ps/Corrida.cue"; echo d >"$ps/Corrida.bin"; echo perdido >"$P/Jogos/solto.sfc"
mkdir -p "$P/Jogos/ports" "$P/Jogos/Xbox"; echo mal >"$P/Jogos/ports/mal.sh"; echo mal >"$sn/mal.sh"; ln -s /etc/passwd "$sn/link.sfc"
echo kof >"$P/Jogos/Fliperama/kof98.zip"; echo falsa >"$P/BIOS/SCPH1001.BIN"; echo ng >"$P/BIOS/neogeo.zip"; echo nada >"$P/BIOS/qualquer.bin"
J importar "$P"; r=$?
rel="$(cat "$P/RELATORIO.txt")"
ok "avisa que entrou coisa nova" '[[ $r -eq 10 ]]'
ok "copia para a pasta certa, com subpasta" '[[ -f "$R/snes/Jogo Um (USA).SFC" && -f "$R/snes/Luta/Jogo Dois.smc" && -f "$R/arcade/kof98.zip" ]]'
ok "disco leva o .bin junto do .cue" '[[ -f "$R/psx/Corrida.bin" && -f "$R/psx/Corrida.cue" ]]'
ok "programa, oculto e atalho ficam de fora" '[[ ! -e "$R/snes/virus.exe" && ! -e "$R/snes/.oculto.sfc" && ! -e "$R/snes/link.sfc" && ! -e "$R/snes/mal.sh" && ! -e "$R/ports/mal.sh" ]]'
ok "relatório explica o que ficou de fora" '[[ "$rel" == *virus.exe* && "$rel" == *solto.sfc* && "$rel" == *Xbox* && "$rel" == *qualquer.bin* ]]'
ok "BIOS com o nome certo; versão estranha é avisada" '[[ -f "$B/scph1001.bin" && -f "$R/arcade/neogeo.zip" && "$rel" == *"versão diferente"* && "$rel" == *"[x] scph1001.bin"* ]]'
ok "imagem ligada ao jogo, com nome limpo" 'grep -q "<name>Jogo Um</name><image>.*snes/Jogo Um (USA).png" "$M/gamelists/snes/gamelist.xml"'
ok "imagem grande demais recusada" '[[ "$rel" == *"até 1280 x 1280"* && ! -e "$M/carvalho/imagens/snes/Luta/Jogo Dois.png" ]]'
ok "relatório confere o catálogo" '[[ "$rel" == *TOTAL* && "$rel" == *falta:* ]]'
ok "nenhuma cópia pela metade" '[[ -z "$(find "$HOME" -name .copiando)" ]]'
largura() { sed -n 's/.*width="\([0-9]*\)".*/\1/p' "$M/themes/carvalho/$1/jogos.svg"; }
ok "conta os jogos: 2 no console, 4 no total, sem contar a BIOS" '[[ $(largura snes) -eq 160 && $(largura auto-allgames) -eq 160 && $(largura retropie) -eq 4 ]] && [[ "$(md5sum <"$M/themes/carvalho/snes/jogos.svg")" != "$(md5sum <"$M/themes/carvalho/auto-allgames/jogos.svg")" ]]'
J importar "$P"; ok "repetir não copia de novo" '[[ $? -eq 0 ]]'
echo "outro conteudo" >"$sn/Jogo Um (USA).SFC"; J importar "$P"
ok "não substitui jogo do console" '[[ "$(cat "$R/snes/Jogo Um (USA).SFC")" == jogo ]] && grep -q "mantido o que estava" "$P/RELATORIO.txt"'
echo novo >"$sn/Novo.sfc"; CARVALHO_RESERVA=$((1 << 60)) J importar "$P"
ok "cartão cheio: não copia e avisa" '[[ ! -e "$R/snes/Novo.sfc" ]] && grep -q "ESTÁ CHEIO" "$P/RELATORIO.txt"'
bash "$REPO/scripts/instalar-pendrive.sh" --desfazer >/dev/null
ok "desfazer tira a regra e a chave; jogos ficam" '[[ ! -e "$CH" && ! -e "$L/pendrive.sh" && -z "$(ls "$CARVALHO_RAIZ/etc/udev/rules.d")" && -f "$R/arcade/kof98.zip" ]]'
bash "$REPO/scripts/instalar-memoria.sh" >/dev/null
ok "memória comprimida: instala e desfaz" '[[ -x "$L/memoria.sh" && -s "$CARVALHO_RAIZ/etc/systemd/system/carvalho-memoria.service" ]] && bash "$REPO/scripts/instalar-memoria.sh" --desfazer >/dev/null && [[ ! -e "$L/memoria.sh" ]]'
exit "$RUIM"

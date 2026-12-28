#!/usr/bin/env bash
# Testa scripts/instalar-jogos.sh e scripts/conferir-jogos.sh em uma pasta falsa, sem RetroPie e sem rede.
#   bash tests/test-jogos.sh
set -u
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"; RUIM=0; T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
H="$T/home/ze"; R="$H/RetroPie/roms"; mkdir -p "$H/RetroPie-Setup" "$R/nes" "$T/bin" "$T/opt/retropie"
cat > "$H/RetroPie-Setup/retropie_packages.sh" <<'X'
#!/usr/bin/env bash
echo "$1" >>"$T/chamados"; [[ "$1" == "${QUEBRA:-}" ]] || mkdir -p "$T/opt/retropie/x/$1"
C="$T/opt/retropie/configs"; mkdir -p "$C/x" "$C/all"
if [[ "$1" == retroarch ]]; then : >"$C/all/retroarch.cfg"; else echo "$1 = \"/$1/\"" >>"$C/x/emulators.cfg"; fi
X
cat > "$T/bin/curl" <<'X'
#!/usr/bin/env bash
while [[ $# -gt 0 ]]; do [[ "$1" == -o ]] && o="$2"; shift; done
echo lixo >"$o"; exit "${CURL_RC:-0}"
X
chmod +x "$H/RetroPie-Setup/retropie_packages.sh" "$T/bin/curl"; export T
roda(){ env PATH="$T/bin:$PATH" CARVALHO_RAIZ="$T" SUDO_USER=ze "$@" 2>&1; }
ok(){ if eval "$2"; then echo "ok    $1"; else echo "FALHA $1"; RUIM=1; fi; }
echo meu >"$R/nes/Thwaite.nes"
s="$(roda bash "$REPO/scripts/instalar-jogos.sh")"; rc=$?
ok "download adulterado é recusado e o script falha" '[[ $rc -eq 1 && "$s" == *"Libbet and the Magic Floor.gb"* ]]'
ok "nada corrompido nem temporário fica na pasta" '[[ "$(find "$R" -type f)" == "$R/nes/Thwaite.nes" ]]'
ok "arquivo do usuário mantido" '[[ "$(cat "$R/nes/Thwaite.nes")" == meu && "$s" == *"foi mantido"* ]]'
ok "módulos copiados" '[[ -f "$H/RetroPie-Setup/ext/carvalhoos/scriptmodules/libretrocores/lr-2048.sh" ]]'
ok "7 módulos sem --consoles" '[[ $(wc -l <"$T/chamados") -eq 7 ]]'
: >"$T/chamados"; s="$(roda env QUEBRA=lr-flycast CURL_RC=22 bash "$REPO/scripts/instalar-jogos.sh" --consoles)"; rc=$?
ok "instalados são pulados, os 13 consoles tentados" '[[ $(wc -l <"$T/chamados") -eq 13 ]]'
ok "emulador que falha é citado e não para os outros" '[[ $rc -eq 1 && "$s" == *"não foi possível instalar: lr-flycast"* && -d "$T/opt/retropie/x/ppsspp" ]]'
rm "$T/opt/retropie/configs/all/retroarch.cfg"; : >"$T/chamados"; s="$(roda bash "$REPO/scripts/instalar-jogos.sh")"
ok "instalação interrompida: só termina de configurar" '[[ "$(cat "$T/chamados")" == retroarch && "$s" == *"terminando de configurar: retroarch"* ]]'
s="$(roda bash "$REPO/scripts/instalar-jogos.sh" --errado)"; rc=$?; ok "opção errada recusada" '[[ $rc -eq 1 && "$s" == *"opção desconhecida"* ]]'
s="$(roda env SUDO_USER=root bash "$REPO/scripts/instalar-jogos.sh")"; ok "root direto recusado" '[[ "$s" == *"não como root"* ]]'

C="$T/opt/retropie/configs"; mkdir -p "$C"/{arcade,psp,sega32x,all}
printf 'lr-fbneo = "a"\nlr-mame2003-plus = "b"\n' >"$C/arcade/emulators.cfg"
printf 'ppsspp = "a"\ndefault = "outro"\n' >"$C/psp/emulators.cfg"
printf 'lr-genesis = "a"\n' >"$C/sega32x/emulators.cfg"
printf 'use_art = "0"\ngovernor = ""\n' >"$C/all/runcommand.cfg"
roda bash "$REPO/scripts/instalar-jogos.sh" >/dev/null; roda bash "$REPO/scripts/instalar-jogos.sh" >/dev/null
ok "emulador padrão definido uma vez só" '[[ "$(grep -c "^default = \"lr-fbneo\"$" "$C/arcade/emulators.cfg")" == 1 ]]'
ok "emulador escolhido pelo usuário mantido" '[[ "$(grep ^default "$C/psp/emulators.cfg")" == "default = \"outro\"" ]]'
ok "emulador que não está instalado não vira padrão" '! grep -q ^default "$C/sega32x/emulators.cfg"'
ok "CPU em desempenho durante o jogo" 'grep -qx "governor = \"performance\"" "$C/all/runcommand.cfg"'
sed -i 's/^governor.*/governor = "ondemand"/' "$C/all/runcommand.cfg"; roda bash "$REPO/scripts/instalar-jogos.sh" >/dev/null
ok "ajuste de CPU do usuário mantido" 'grep -qx "governor = \"ondemand\"" "$C/all/runcommand.cfg"'

M="$C/all/emulationstation"; mkdir "$M"
roda bash "$REPO/scripts/instalar-jogos.sh" >/dev/null; roda bash "$REPO/scripts/instalar-jogos.sh" >/dev/null
ok "lista geral ligada uma vez só" '[[ "$(grep -c "CollectionSystemsAuto\" value=\"all\"" "$M/es_settings.cfg")" == 1 && "$(head -1 "$M/es_settings.cfg")" == "<?xml"* ]]'
sed -i "s/\"all\"/\"favorites\"/" "$M/es_settings.cfg"; roda bash "$REPO/scripts/instalar-jogos.sh" >/dev/null
ok "lista escolhida pelo usuário mantida" 'grep -q favorites "$M/es_settings.cfg" && ! grep -q "\"all\"" "$M/es_settings.cfg"'

J="$T/roms"; mkdir -p "$J"/{arcade,neogeo,snes,nes,psx,n64}
touch "$J/arcade/sf2ce.zip" "$J/neogeo/kof98.zip" "$J/snes/Legend of Zelda, The - A Link to the Past (USA).sfc" \
    "$J/snes/Super Ghouls 'n Ghosts (USA) [!].zip" "$J/snes/Super Mario World (USA).srm" \
    "$J/nes/Castlevania III - Dracula's Curse (USA).nes" "$J/psx/R4 - Ridge Racer Type 4 (USA).cue" "$J/n64/Cruis'n USA (USA).z64"
s="$(ROMS="$J" bash "$REPO/scripts/conferir-jogos.sh")"
ok "catálogo reconhece as variações de nome e ignora saves" '[[ "$s" =~ TOTAL\ +7\ de\ 355 && "$s" =~ snes\ +2\ de ]]'
s="$(ROMS="$J" bash "$REPO/scripts/conferir-jogos.sh" --faltando)"
ok "lista o que falta" '[[ "$(grep -c "falta: " <<<"$s")" == 348 && "$s" == *"falta: Super Mario World"* && "$s" != *"(kof98.zip)"* ]]'
ROMS="$T/nada" bash "$REPO/scripts/conferir-jogos.sh" >/dev/null 2>&1; rc=$?
ok "pasta inexistente é erro" '[[ $rc -eq 1 ]]'
exit "$RUIM"

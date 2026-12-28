#!/usr/bin/env bash
# Modo quiosque: o cliente escolhe e joga, mas não muda ajustes, não desliga e não sai do menu.
# Inclui a tela de descanso (menu parado por 2 min) e a volta ao menu (jogo parado por 10 min).
#   sudo bash scripts/instalar-quiosque.sh
#   sudo bash scripts/instalar-quiosque.sh --desfazer    (volta cada ajuste ao que era)
# Reinicie o console depois. Pode ser executado mais de uma vez.
set -Eeuo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RAIZ="${CARVALHO_RAIZ:-}" # só para testes: usa uma pasta no lugar de /

erro() { echo "ERRO: $*" >&2; exit 1; }

case "${1:-}" in
    "" | --desfazer) ;;
    *) erro "opção desconhecida: $1" ;;
esac
if [[ -z "$RAIZ" && $EUID -ne 0 ]]; then erro "rode com sudo"; fi
USUARIO="${SUDO_USER:-}"
[[ -n "$USUARIO" && "$USUARIO" != root ]] || erro "rode com sudo a partir do usuário do console, não como root"

CONF="$RAIZ/opt/retropie/configs/all"
MENU="$CONF/emulationstation/es_settings.cfg"
ESTADO="$CONF/carvalho-quiosque" # um arquivo por ajuste, com a linha de antes (vazio = não existia)
PERFIL="$RAIZ/etc/profile.d/09-carvalho-quiosque.sh"
CAD="$RAIZ/etc/systemd/system/ctrl-alt-del.target"

DESCANSO=/opt/retropie/configs/all/emulationstation/carvalho/descanso
VIGIA=/usr/local/lib/carvalhoos/abandono.py
AO_ABRIR="$CONF/runcommand-onlaunch.sh" # o RetroPie roda este arquivo ao abrir cada jogo
CHAMADA="setsid -f python3 $VIGIA 600 \"\$PPID\" </dev/null >/dev/null 2>&1 #carvalho-quiosque"

# Ajustes: arquivo, nome e linha nova.
# Menu: a versão do RetroPie só bloqueia o Start no modo "Kid". Com o filtro desligado, ele mostra
# todos os jogos. A senha padrão para destravar é pública; "-" não existe no controle.
AJUSTES=(
    "$MENU|UIMode|<string name=\"UIMode\" value=\"Kid\" />"
    "$MENU|UIMode_passkey|<string name=\"UIMode_passkey\" value=\"-\" />"
    "$MENU|DisableKidStartMenu|<bool name=\"DisableKidStartMenu\" value=\"true\" />"
    "$MENU|ForceDisableFilters|<bool name=\"ForceDisableFilters\" value=\"true\" />"
    "$MENU|ScreenSaverTime|<int name=\"ScreenSaverTime\" value=\"120000\" />"
    "$MENU|ScreenSaverBehavior|<string name=\"ScreenSaverBehavior\" value=\"slideshow\" />"
    "$MENU|ScreenSaverControls|<bool name=\"ScreenSaverControls\" value=\"false\" />"
    "$MENU|ScreenSaverSwapMediaTimeout|<int name=\"ScreenSaverSwapMediaTimeout\" value=\"3600000\" />"
    "$MENU|SlideshowScreenSaverCustomMediaSource|<bool name=\"SlideshowScreenSaverCustomMediaSource\" value=\"true\" />"
    "$MENU|SlideshowScreenSaverMediaDir|<string name=\"SlideshowScreenSaverMediaDir\" value=\"$DESCANSO\" />"
    "$CONF/runcommand.cfg|disable_menu|disable_menu = \"1\""
)
# Menu do jogo (RetroArch): ficam Continuar, Reiniciar e Sair. "Configurações" sempre aparece no
# 1.19.1, mesmo no quiosque dele, então cada seção lá dentro é fechada (settings_show_*). user_language 7 = português do Brasil.
for nome in kiosk_mode_enable=true user_language=7 quick_menu_show_close_content=true quit_on_close_content=1 menu_show_{load_core,load_content,information,configurations,help}=false \
    content_show_{settings,history,favorites,playlists,netplay,explore,images,music,video}=false \
    content_show_{add_entry,contentless_cores}=0 \
    settings_show_{accessibility,achievements,ai_service,audio,configuration,core,directory,\
drivers,file_browser,frame_throttle,input,latency,logging,network,onscreen_display,\
playlists,power_management,recording,saving,steam,user,user_interface,video}=false \
    quick_menu_show_{save_load_state,savestate_submenu,undo_save_load_state,take_screenshot,cheats,information}=false; do
    AJUSTES+=("$CONF/retroarch.cfg|${nome%=*}|${nome%=*} = \"${nome#*=}\"")
done

# Cores da Barbearia no menu do jogo (0 = tema próprio)
CORES=/opt/retropie/configs/all/retroarch/carvalho.cfg
AJUSTES+=("$CONF/retroarch.cfg|rgui_menu_color_theme|rgui_menu_color_theme = \"0\""
    "$CONF/retroarch.cfg|rgui_menu_theme_preset|rgui_menu_theme_preset = \"$CORES\"")

# O arquivo em uso fica na memória (LINHAS): uma leitura e uma gravação por arquivo
ABERTO=""; LINHAS=(); MUDOU=0
gravar() {
    [[ $MUDOU -eq 0 ]] || printf '%s\n' "${LINHAS[@]}" >"$ABERTO" # mantém dono e permissão
    MUDOU=0
}
abrir() {
    [[ "$1" != "$ABERTO" ]] || return 0
    gravar
    ABERTO="$1"; LINHAS=()
    [[ ! -f "$1" ]] || mapfile -t LINHAS <"$1"
}
# Guarda em ATUAL as linhas ativas do ajuste $1; com $2, troca todas por ele, no mesmo lugar (ou no fim)
ajuste() {
    local re l feito=0 saida=()
    if [[ "$ABERTO" == "$MENU" ]]; then re="name=\"$1\""; else re="^[[:space:]]*$1[[:space:]]*="; fi
    ATUAL=()
    for l in "${LINHAS[@]}"; do
        if [[ "$l" =~ $re ]]; then
            ATUAL+=("$l")
            if [[ $# -gt 1 && $feito -eq 0 ]]; then saida+=("${@:2}"); feito=1; fi
        else
            saida+=("$l")
        fi
    done
    [[ $# -gt 1 ]] || return 0
    [[ $feito -eq 1 ]] || saida+=("${@:2}")
    LINHAS=("${saida[@]}"); MUDOU=1
}
retirar() { # tira a linha exata $1
    local l saida=()
    for l in "${LINHAS[@]}"; do [[ "$l" == "$1" ]] || saida+=("$l"); done
    LINHAS=("${saida[@]}"); MUDOU=1
}

tirar_vigia() {
    [[ -f "$AO_ABRIR" ]] || return 0
    sed -i '/#carvalho-quiosque$/d' "$AO_ABRIR"
    [[ -s "$AO_ABRIR" ]] || rm -f "$AO_ABRIR"
}

if [[ "${1:-}" == --desfazer ]]; then
    APAGAR=()
    for a in "${AJUSTES[@]}"; do
        IFS='|' read -r arq nome linha <<<"$a"
        antes="$ESTADO/$nome"
        [[ -f "$antes" ]] || continue
        # Mudado depois por outra pessoa: a escolha dela fica
        abrir "$arq"; ajuste "$nome"
        if [[ "${#ATUAL[@]}" -eq 1 && "${ATUAL[0]}" == "$linha" ]]; then
            mapfile -t velhas <"$antes"
            if [[ "${#velhas[@]}" -gt 0 ]]; then ajuste "$nome" "${velhas[@]}"; else retirar "$linha"; fi
        fi
        APAGAR+=("$antes")
    done
    gravar
    tirar_vigia
    rm -rf "$RAIZ$DESCANSO"
    rm -f "${APAGAR[@]}" "$PERFIL" "$RAIZ$VIGIA" "$RAIZ$CORES"
    rmdir "$(dirname "$RAIZ$CORES")" 2>/dev/null || true
    if [[ -f "$ESTADO/ctrl-alt-del" ]]; then rm -f "$CAD" "$ESTADO/ctrl-alt-del"; fi
    rmdir "$ESTADO" 2>/dev/null || true
    [[ -n "$RAIZ" ]] || systemctl daemon-reload
    echo "Modo quiosque desligado. Reinicie o console."
    exit
fi

[[ -f "$CONF/autostart.sh" ]] || erro "ative antes o início automático do menu (retropie_packages.sh autostart enable)"
for arq in "$CONF/retroarch.cfg" "$CONF/runcommand.cfg"; do [[ -f "$arq" ]] || erro "não encontrei $arq; instale antes os jogos"; done
grep -qs "<inputConfig" "$CONF/emulationstation/es_input.cfg" || erro "configure antes o controle no menu: no quiosque isso fica bloqueado"
[[ -f "$MENU" ]] || { echo '<?xml version="1.0"?>' >"$MENU"; [[ -n "$RAIZ" ]] || chown "$USUARIO:" "$MENU"; }

mkdir -p "$ESTADO"
for a in "${AJUSTES[@]}"; do
    IFS='|' read -r arq nome linha <<<"$a"
    abrir "$arq"; ajuste "$nome"
    [[ "${#ATUAL[@]}" -ne 1 || "${ATUAL[0]}" != "$linha" ]] || continue
    if [[ "${#ATUAL[@]}" -gt 0 ]]; then printf '%s\n' "${ATUAL[@]}" >"$ESTADO/$nome"; else : >"$ESTADO/$nome"; fi
    ajuste "$nome" "$linha"
done
gravar
mkdir -p "$(dirname "$PERFIL")" "$(dirname "$CAD")" "$(dirname "$RAIZ$VIGIA")" "$RAIZ$DESCANSO"
cp "$REPO/system/descanso/descanso.mp4" "$RAIZ$DESCANSO/"
cp "$REPO/system/quiosque/abandono.py" "$RAIZ$VIGIA"
mkdir -p "$(dirname "$RAIZ$CORES")"
cp "$REPO/system/quiosque/menu-do-jogo.cfg" "$RAIZ$CORES"
# A chamada vai no começo, porque um arquivo do usuário pode terminar com "exit"
tirar_vigia
if [[ -f "$AO_ABRIR" ]]; then
    novo="$CHAMADA"$'\n'"$(cat "$AO_ABRIR")"
    printf '%s\n' "$novo" >"$AO_ABRIR"
else
    echo "$CHAMADA" >"$AO_ABRIR"
    [[ -n "$RAIZ" ]] || chown "$USUARIO:" "$AO_ABRIR"
fi
sed "s|@USUARIO@|$USUARIO|" "$REPO/system/quiosque/09-carvalho-quiosque.sh" >"$PERFIL"
chmod 644 "$PERFIL"
if [[ ! -e "$CAD" && ! -L "$CAD" ]]; then ln -s /dev/null "$CAD"; : >"$ESTADO/ctrl-alt-del"; fi
[[ -n "$RAIZ" ]] || systemctl daemon-reload
echo "Modo quiosque ligado. Reinicie o console."

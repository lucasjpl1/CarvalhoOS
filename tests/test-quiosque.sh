#!/usr/bin/env bash
# Testa scripts/instalar-quiosque.sh em uma pasta falsa. Não precisa de RetroPie.
#   bash tests/test-quiosque.sh
set -u
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"; RUIM=0
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
C="$T/opt/retropie/configs/all"; M="$C/emulationstation/es_settings.cfg"
CAD="$T/etc/systemd/system/ctrl-alt-del.target"; P="$T/etc/profile.d/09-carvalho-quiosque.sh"
ok() { if eval "$2"; then echo "ok    $1"; else echo "FALHA $1"; RUIM=1; fi; }
roda() { CARVALHO_RAIZ="$T" SUDO_USER=ze bash "$REPO/scripts/instalar-quiosque.sh" "$@" >/dev/null 2>&1; }

mkdir -p "$C/emulationstation"
roda; ok "sem menu automático é erro" '[[ $? -ne 0 ]]'
echo 'emulationstation #auto' >"$C/autostart.sh"
printf '# kiosk_mode_enable = "x"\nvideo_fullscreen = "true"\nmenu_show_help = "true"\nmenu_show_help = "false"\nkiosk_mode_enable_outro = "1"\n' >"$C/retroarch.cfg"
printf 'use_art = "0"\ndisable_menu = "0"\ngovernor = "performance"\n' >"$C/runcommand.cfg"
printf '<?xml version="1.0"?>\n<string name="ThemeSet" value="carvalho" />\n<string name="UIMode" value="Full" />\n' >"$M"
echo '<inputList><inputAction type="onfinish"/></inputList>' >"$C/emulationstation/es_input.cfg" # assim vem o RetroPie novo
roda; ok "sem controle configurado é erro, e nada muda" '[[ $? -ne 0 && ! -e "$P" ]] && grep -q "\"Full\"" "$M"'
echo '<inputList><inputConfig type="joystick"/></inputList>' >"$C/emulationstation/es_input.cfg"
cp -r "$C" "$T/antes"

roda; ok "instala" '[[ $? -eq 0 ]]'
cp -r "$C" "$T/uma"; roda
ok "instalar de novo não muda nada" 'diff -r "$C" "$T/uma" >/dev/null'
ok "Start travado, com todos os jogos à vista" 'grep -q "UIMode\" value=\"Kid" "$M" && grep -q "DisableKidStartMenu\" value=\"true" "$M" && grep -q "ForceDisableFilters\" value=\"true" "$M"'
ok "senha pública do menu trocada" 'grep -q "UIMode_passkey\" value=\"-\"" "$M"'
ok "cada ajuste aparece uma vez só" '[[ -z "$(grep -oE "name=\"[^\"]*\"" "$M" | sort | uniq -d)" && $(grep -c "^menu_show_help" "$C/retroarch.cfg") -eq 1 ]]'
ok "menu do jogo travado; comentário e nome parecido mantidos" 'grep -qx "kiosk_mode_enable = \"true\"" "$C/retroarch.cfg" && grep -q "^# kiosk" "$C/retroarch.cfg" && grep -q "_outro = \"1\"" "$C/retroarch.cfg"'
ok "ajustes e trapaças fora do menu do jogo" 'grep -qx "content_show_settings = \"false\"" "$C/retroarch.cfg" && grep -qx "quick_menu_show_cheats = \"false\"" "$C/retroarch.cfg"'
ok "menu de abertura do jogo travado" 'grep -qx "disable_menu = \"1\"" "$C/runcommand.cfg"'
ok "terminal protegido para o usuário certo" 'grep -q "= \"ze\"" "$P" && [[ -e "$CAD" || -L "$CAD" ]]'
ok "tela de descanso apontando para o vídeo" 'grep -q "ScreenSaverBehavior\" value=\"slideshow" "$M" && [[ -s "$T$(sed -n "s/.*MediaDir\" value=\"\([^\"]*\)\".*/\1/p" "$M")/descanso.mp4" ]]'
ok "vigia de jogo abandonado chamado uma vez" '[[ $(grep -c "abandono.py 600 \"\$PPID\"" "$C/runcommand-onlaunch.sh") -eq 1 && -s "$T/usr/local/lib/carvalhoos/abandono.py" ]]'
roda --desfazer
rmdir "$C/emulationstation/carvalho" 2>/dev/null
ok "desfazer devolve os arquivos exatamente como eram" 'diff -r "$C" "$T/antes" >/dev/null'
ok "desfazer libera o terminal e o Ctrl+Alt+Del" '[[ ! -e "$P" && ! -e "$CAD" && ! -L "$CAD" ]]'

printf 'echo oi\nexit 0\n' >"$C/runcommand-onlaunch.sh"; echo meu >"$CAD"; roda
ok "vigia entra antes do que o usuário já rodava" '[[ "$(head -1 "$C/runcommand-onlaunch.sh")" == *carvalho-quiosque && $(wc -l <"$C/runcommand-onlaunch.sh") -eq 3 ]]'
 sed -i 's/^disable_menu.*/disable_menu = "2"/' "$C/runcommand.cfg"; roda --desfazer
ok "o que o usuário mudou é mantido" '[[ "$(cat "$C/runcommand-onlaunch.sh")" == "echo oi"$'"'"'\n'"'"'"exit 0" ]] && grep -q "\"2\"" "$C/runcommand.cfg" && [[ "$(cat "$CAD")" == meu ]]'
rm "$M"; roda; ok "funciona sem ajustes do menu ainda criados" '[[ "$(head -1 "$M")" == "<?xml"* ]] && grep -q Kid "$M"'
roda --errado; ok "opção errada recusada" '[[ $? -ne 0 ]]'

# O menu volta quando fecha, inclusive com Ctrl+C
printf '#!/bin/bash\necho x >>"%s/voltas"\nkill -INT $$\n' "$T" >"$T/auto.sh"
sed -n "/exec bash -c '/,/done'/p" "$REPO/system/quiosque/09-carvalho-quiosque.sh" | sed "s|/opt/retropie/configs/all/autostart.sh|'$T/auto.sh'|; s/sleep 2/sleep 0.2/; s/exec bash/timeout 3 bash/" >"$T/laco.sh"
bash "$T/laco.sh" >/dev/null 2>&1
ok "o menu reabre sozinho" '[[ $(wc -l <"$T/voltas") -ge 2 ]]'

# Vigia de jogo abandonado: só no Linux, com um controle simulado por um FIFO
if [[ "$(uname -s)" == Linux ]]; then
    V="$REPO/system/quiosque/abandono.py"
    cat >"$T/vigia.py" <<PY
import importlib.util, os, struct, subprocess, sys, threading, time
open('$T/mem-' + sys.argv[1], 'w').write('MemAvailable: %d kB\nSwapTotal: 1000 kB\nSwapFree: 50 kB\n' % (50000 if sys.argv[1] == 'cheia' else 900000))
os.environ['CARVALHO_MEMINFO'] = '$T/mem-' + sys.argv[1]
os.environ['CARVALHO_ENTRADAS'] = '$T/controle-' + sys.argv[1] + '*'
s = importlib.util.spec_from_file_location('v', '$V'); v = importlib.util.module_from_spec(s); s.loader.exec_module(v)
v.Controle.folga = lambda self, eixo: 32
caso = sys.argv[1]
if caso == 'preso': v.Controle.preso = lambda self: True
if caso != 'sem':
    os.mkfifo('$T/controle-' + caso); w = os.open('$T/controle-' + caso, os.O_RDWR)
def manda(tipo, valor): os.write(w, struct.pack('llHHi', 0, 0, tipo, 0, valor))
# "runcommand" com um jogo teimoso dentro, que ignora o pedido de saída quando o caso é "teimoso"
jogo = 'trap "" TERM; while :; do sleep 0.1; done' if caso == 'teimoso' else 'sleep 60'
p = subprocess.Popen(['bash', '-c', "bash -c '" + jogo + "'; true"])
def mexe():
    for i in range(30):
        if caso in ('botao', 'cheia'): manda(1, i % 2)
        if caso == 'treme': manda(3, 128 + i % 3)
        if caso == 'analogico': manda(3, 255 * (i % 2))
        time.sleep(0.1)
if caso in ('botao', 'treme', 'analogico', 'cheia'): threading.Thread(target=mexe, daemon=True).start()
r = []
threading.Thread(target=lambda: r.append(v.vigiar(1.5, p.pid)), daemon=True).start()
time.sleep(14 if caso == 'teimoso' else 2.8)
sobrou = bool(v.filhos(p.pid)) and p.poll() is None
for q in v.filhos(p.pid): os.kill(q, 9)
p.kill()
print('aberto' if sobrou else 'fechado')
PY
    for caso in parado:fechado treme:fechado teimoso:fechado botao:aberto analogico:aberto preso:aberto sem:aberto cheia:fechado; do
        python3 "$T/vigia.py" "${caso%:*}" >"$T/r.${caso%:*}" 2>"$T/e.${caso%:*}" &
    done
    wait
    nome() { case $1 in parado) echo "ninguém toca: fecha" ;; treme) echo "analógico gasto tremendo: fecha" ;; teimoso) echo "jogo que não obedece: fecha" ;;
        botao) echo "botões apertados: não fecha" ;; analogico) echo "só o analógico: não fecha" ;; preso) echo "controle preso por outro programa: não fecha" ;; cheia) echo "memória no fim, mesmo jogando: fecha" ;; sem) echo "nenhum controle legível: não fecha" ;; esac; }
    for caso in parado:fechado treme:fechado teimoso:fechado botao:aberto analogico:aberto preso:aberto sem:aberto cheia:fechado; do
        ok "abandono, $(nome "${caso%:*}")" '[[ "$(cat "$T/r.${caso%:*}")" == "${caso#*:}" ]]'
    done
else
    echo "--    vigia de abandono: não testado aqui, só no Linux"
fi
exit "$RUIM"

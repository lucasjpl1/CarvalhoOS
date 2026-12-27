#!/usr/bin/env bash
# Testa scripts/instalar-boot.sh em uma pasta temporária, sem Raspberry Pi:
#   bash tests/test-boot.sh                 (todos)
#   bash tests/test-boot.sh grupo_hook ...  (só alguns grupos)
# Cada grupo monta suas próprias pastas e roda em paralelo com os outros.
set -uo pipefail
export LC_ALL=C
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TUDO="$(mktemp -d)"
trap 'rm -rf "$TUDO"' EXIT

# sync de verdade grava o disco inteiro e é lento; o falso anota, a cada chamada,
# quais arquivos de boot ainda estavam em temporários
mkdir "$TUDO/bin"
cat >"$TUDO/bin/sync" <<'FALSO'
#!/bin/sh
echo "sync" "$(cd "$CARVALHO_RAIZ" && find boot -type f -name '*.carvalhoos.*' -size +0 | sed 's|.*/||; s|\.carvalhoos\..*||')" >>"$CARVALHO_RAIZ.sync"
FALSO
# mv que falha quando o destino é $FALHA_MV: a execução para ali, com o temporário no disco
# com $PARA_DEPOIS, para logo depois da troca
cat >"$TUDO/bin/mv" <<FALSO
#!/bin/bash
[[ -z "\$FALHA_MV" || "\${!#}" != "\$FALHA_MV" ]] || exit 1
$(type -P mv) "\$@" && [[ -z "\$PARA_DEPOIS" || "\${!#}" != "\$PARA_DEPOIS" ]]
FALSO
# g++ falso: "compila" copiando os argumentos; falha com $FALHA_GCC
cat >"$TUDO/bin/g++" <<'FALSO'
#!/bin/sh
[ -z "$FALHA_GCC" ] || exit 1
for saida; do :; done
{ echo '#!/bin/sh'; echo "# arcade: $*" | sed 's| -o .*||'; } >"$saida"
FALSO
chmod +x "$TUDO/bin/"*
PATH="$TUDO/bin:$PATH"

# O sed do Git Bash remove CR (o do Raspberry Pi não); só nele o CR é ignorado
if [[ "$(printf 'a\r\n' | sed '' | wc -c)" -eq 3 ]]; then
    igual_cr() { cmp "$1" "$2"; }
else
    igual_cr() { cmp <(tr -d '\r' <"$1") <(tr -d '\r' <"$2"); }
fi

ok() { if "${@:2}"; then echo "ok    $1"; else echo "FALHA $1"; fi; }
nao() { ! "$@"; }
igual() { [[ "$1" == "$2" ]] || { printf '  esperado: %q\n  obtido:   %q\n' "$2" "$1"; return 1; }; }
rodar() { # $R = raiz falsa; saída em $T/saida e $T/avisos
    SUDO_USER="${QUEM-pi}" CARVALHO_RAIZ="$R" bash "${FONTE:-$REPO}/scripts/instalar-boot.sh" "$@" >"$T/saida" 2>"$T/avisos"
}
diz() { grep -q -- "$1" "$T/saida" "$T/avisos"; } # sem pipe: com pipefail, grep -q pode derrubar o cat e dar falso negativo
soma() { (cd "$R" && find . -type f -exec cksum {} + | sort -k3); }
arquivos() { (cd "$R" && find . -type f | sort); }
opcoes() { tr -s ' \r\n' '\n' <"$1" | sed '/^$/d' | sort; }
bloco() { printf '# >>> CarvalhoOS\n[all]\ndisable_splash=1\n# <<< CarvalhoOS\n'; }

NOSSAS="console=tty3 quiet loglevel=3 splash logo.nologo vt.global_cursor_default=0 plymouth.enable=0"
LINHA_MENU="printf '\\033[30m\\033[2J'; emulationstation; printf '\\033[0m' #auto"

preparar() { # $1 = pasta de boot
    R="$(mktemp -d "$T/raiz.XXXXXX")"; B="$R/${1:-boot/firmware}"
    E="$R/var/lib/carvalhoos"
    CMD="$B/cmdline.txt"; CFG="$B/config.txt"
    LISTA="$R/etc/splashscreen.list"
    HOOK="$R/etc/profile.d/04-carvalho-splash.sh"
    GETTY="$R/etc/systemd/system/getty@tty1.service.d/carvalho.conf"
    VIDEO="$R/home/pi/RetroPie/splashscreens/carvalho-boot.mp4"
    PROGRAMAS="$R/usr/local/lib/carvalhoos"
    UNIDADE="$R/etc/systemd/system/asplashscreen.service.d/carvalho.conf"
    HUSH="$R/home/pi/.hushlogin"
    MENU="$R/opt/retropie/configs/all/autostart.sh"
    MODULO="$R/opt/retropie/supplementary/splashscreen/asplashscreen.sh"
    mkdir -p "$B" "$R/etc/profile.d" "$R/home/pi" "$R/var/lib" "${MENU%/*}" "${MODULO%/*}"
    printf '#!/bin/bash\n/usr/bin/antes &\nemulationstation #auto\nkodi #auto\n' >"$MENU"
    : >"$MODULO"
    echo "console=serial0,115200 console=tty1 root=PARTUUID=abcd1234-02 rootfstype=ext4 fsck.repair=yes rootwait cfg80211.ieee80211_regdom=BR" >"$CMD"
    printf 'dtparam=audio=on\n[cm5]\ndtoverlay=dwc2\n' >"$CFG"
    echo /antigo.png >"$LISTA"
}
copiar() { rm -rf "$T/orig"; cp -r "$R" "$T/orig"; O="$T/orig${B#"$R"}"; }

recusa() { # $1 = nome; resto = argumentos do instalador
    local antes; antes="$(soma)"
    ok "$1: recusa" nao rodar "${@:2}"
    ok "$1: mostra ERRO" diz '^ERRO:'
    ok "$1: nao diz restaurado" nao diz restaurado
    ok "$1: nenhum arquivo muda" igual "$(soma)" "$antes"
}

ciclo() { # instala, repete e desfaz; $1 = pasta de boot
    local p="$1" um f
    preparar "$p"
    # No Bookworm, /boot/cmdline.txt é só um aviso e não pode ser tocado
    [[ "$p" == boot ]] || echo "mudou para /boot/firmware" >"$R/boot/cmdline.txt"
    copiar
    ok "$p: instala" rodar
    ok "$p: mensagem final" grep -q '^Pronto\. ' "$T/saida"
    ok "$p: sem AVISO no caso normal" nao diz '^AVISO:'
    ok "$p: cmdline correto" igual "$(cat "$CMD")" \
        "console=serial0,115200 root=PARTUUID=abcd1234-02 rootfstype=ext4 fsck.repair=yes rootwait cfg80211.ieee80211_regdom=BR $NOSSAS"
    ok "$p: cmdline em uma linha" igual "$(($(wc -l <"$CMD")))" 1
    ok "$p: config = original + bloco" cmp "$CFG" <(cat "$O/config.txt"; bloco)
    ok "$p: lista so com o nosso video" igual "$(cat "$LISTA")" /home/pi/RetroPie/splashscreens/carvalho-boot.mp4
    ok "$p: video copiado" cmp "$REPO/assets/brand/boot-splash.mp4" "$VIDEO"
    ok "$p: hook identico" cmp "$REPO/system/boot/04-carvalho-splash.sh" "$HOOK"
    ok "$p: arcade compilado" grep -q '^# arcade: .*arcade\.cpp -ldrm$' "$PROGRAMAS/arcade"
    ok "$p: arcade executavel" test -x "$PROGRAMAS/arcade"
    ok "$p: abertura identica" cmp "$REPO/system/boot/abertura.sh" "$PROGRAMAS/abertura.sh"
    ok "$p: unidade chama a abertura" cmp "$UNIDADE" <(printf '%s\n' '[Service]' 'ExecStart=' 'ExecStart=/usr/local/lib/carvalhoos/abertura.sh')
    ok "$p: login automatico" cmp "$GETTY" <(printf '%s\n' '[Service]' 'ExecStart=' \
        'ExecStart=-/sbin/agetty --skip-login --nonewline --noissue --autologin pi --noclear %I $TERM')
    ok "$p: hushlogin criado" test -f "$HUSH"
    ok "$p: menu exato, outras linhas intactas" cmp "$MENU" \
        <(printf '%s\n' '#!/bin/bash' '/usr/bin/antes &' "$LINHA_MENU" 'kodi #auto')
    ok "$p: estado so com o esperado" igual "$(ls -A "$E" | sort | xargs)" "cmdline.mudou cmdline.original cmdline.removidos criou-hushlogin splashscreen.list usuario"
    ok "$p: estado guarda o que saiu do cmdline" igual "$(cat "$E/cmdline.removidos")" console=tty1
    ok "$p: estado guarda a lista antiga" cmp "$E/splashscreen.list" "$T/orig/etc/splashscreen.list"
    ok "$p: sem sobras de temporarios" igual "$(arquivos | grep -E '\.(novo|bak)|carvalhoos\.')" ""

    ok "$p: sync com o config.txt novo pronto" grep -qx 'sync config.txt' "$R.sync"
    ok "$p: sync com o cmdline.txt novo pronto" grep -qx 'sync cmdline.txt' "$R.sync"
    ok "$p: sync depois da ultima troca" igual "$(tail -n 1 "$R.sync" | xargs)" sync

    um="$(soma)"
    ok "$p: instala de novo" rodar
    ok "$p: segunda vez nao muda nada" igual "$(soma)" "$um"

    ok "$p: desfaz" rodar --desfazer
    ok "$p: mensagem do desfazer" grep -q '^Boot original restaurado\. ' "$T/saida"
    ok "$p: cmdline volta byte a byte" cmp "$CMD" "$O/cmdline.txt"
    ok "$p: cmdline segue em uma linha" igual "$(($(wc -l <"$CMD")))" 1
    for f in "$LISTA" "$CFG" "$MENU"; do
        ok "$p: ${f##*/} restaurado" cmp "$f" "$T/orig${f#"$R"}"
    done
    for f in "$HOOK" "$GETTY" "$VIDEO" "$HUSH" "$E" "$PROGRAMAS" "${UNIDADE%/*}"; do
        ok "$p: ${f##*/} removido" test ! -e "$f"
    done
    ok "$p: mesmos arquivos de antes" igual "$(arquivos)" "$(cd "$T/orig" && find . -type f | sort)"
    ok "$p: /boot/cmdline.txt antigo intacto" cmp "$R/boot/cmdline.txt" "$T/orig/boot/cmdline.txt"

    um="$(soma)"
    ok "$p: desfaz duas vezes" rodar --desfazer
    ok "$p: segundo desfazer nao muda nada" igual "$(soma)" "$um"
}
grupo_firmware() { ciclo boot/firmware; }
grupo_boot() { ciclo boot; }

grupo_cmdline() {
    preparar
    echo "splash console=tty1 a=1 loglevel=7 console=tty2 root=/dev/mmcblk0p2 quiet logo.nologo vt.global_cursor_default=1 plymouth.enable=1 quietude=1" >"$CMD"
    copiar
    ok "opcoes repetidas: instala" rodar
    ok "opcoes repetidas: cmdline" igual "$(cat "$CMD")" "a=1 root=/dev/mmcblk0p2 quietude=1 $NOSSAS"
    ok "opcoes repetidas: estado em ordem" igual "$(cat "$E/cmdline.removidos")" \
        "splash console=tty1 loglevel=7 console=tty2 quiet logo.nologo vt.global_cursor_default=1 plymouth.enable=1"
    ok "opcoes repetidas: desfaz" rodar --desfazer
    ok "opcoes repetidas: opcoes voltam" cmp "$CMD" "$O/cmdline.txt"
    ok "opcoes repetidas: desfaz de novo" rodar --desfazer
    ok "opcoes repetidas: quiet do usuario fica" cmp "$CMD" "$O/cmdline.txt"

    preparar
    echo "root=/dev/mmcblk0p2 rootwait" >"$CMD"; copiar
    ok "nada a remover: instala" rodar
    ok "nada a remover: estado existe e vazio" test -f "$E/cmdline.removidos" -a -z "$(xargs <"$E/cmdline.removidos")"
    ok "nada a remover: desfaz" rodar --desfazer
    ok "nada a remover: opcoes voltam" cmp "$CMD" "$O/cmdline.txt"

    preparar
    printf 'console=tty1 quiet root=/dev/mmcblk0p2 rootwait\r\n' >"$CMD"
    printf 'arm_64bit=1\r\n[cm5]\r\n' >"$CFG"; copiar
    ok "CRLF: instala" rodar
    ok "CRLF: cmdline sem CR" cmp "$CMD" <(echo "root=/dev/mmcblk0p2 rootwait $NOSSAS")
    ok "CRLF: estado sem CR" igual "$(cat "$E/cmdline.removidos")" "console=tty1 quiet"
    ok "CRLF: config = original + bloco" igual_cr "$CFG" <(cat "$O/config.txt"; bloco)
    ok "CRLF: desfaz" rodar --desfazer
    ok "CRLF: opcoes voltam" cmp "$CMD" "$O/cmdline.txt"
    ok "CRLF: config volta" igual_cr "$CFG" "$O/config.txt"

    # O shell trocaria estes itens por nomes de arquivos
    preparar
    printf 'root=/dev/mmcblk0p2 * /* x=[a-z]* ?? console=tty1' >"$CMD"; copiar
    ok "curingas: instala" rodar
    ok "curingas: cmdline literal" igual "$(cat "$CMD")" "root=/dev/mmcblk0p2 * /* x=[a-z]* ?? $NOSSAS"
    ok "curingas: desfaz" rodar --desfazer
    ok "curingas: opcoes voltam" cmp "$CMD" "$O/cmdline.txt"
}

grupo_config() {
    local um
    preparar
    printf 'disable_splash=0\narm_64bit=1' >"$CFG"; copiar
    ok "sem quebra final: instala" rodar
    ok "sem quebra final: config exato" cmp "$CFG" <(printf 'disable_splash=0\narm_64bit=1\n'; bloco)
    um="$(cksum <"$CFG")"
    ok "sem quebra final: instala de novo" rodar
    ok "sem quebra final: config igual" igual "$(cksum <"$CFG")" "$um"
    ok "sem quebra final: desfaz" rodar --desfazer
    ok "sem quebra final: disable_splash do usuario fica" igual "$(cat "$CFG")" "$(cat "$O/config.txt")"

    preparar
    ok "mudancas depois: instala" rodar
    sed -i 's/abcd1234/ffff9999/; s/$/ usbhid.mousepoll=0/' "$CMD"
    sed -i '1i gpu_mem=128' "$CFG"
    echo 'hdmi_group=2' >>"$CFG"
    echo 'depois #auto' >>"$MENU"
    ok "mudancas depois: desfaz" rodar --desfazer
    ok "mudancas depois: PARTUUID e opcao novos ficam" igual "$(opcoes "$CMD" | xargs)" \
        "cfg80211.ieee80211_regdom=BR console=serial0,115200 console=tty1 fsck.repair=yes root=PARTUUID=ffff9999-02 rootfstype=ext4 rootwait usbhid.mousepoll=0"
    ok "mudancas depois: linhas novas do config ficam" cmp "$CFG" \
        <(printf 'gpu_mem=128\ndtparam=audio=on\n[cm5]\ndtoverlay=dwc2\n[all]\nhdmi_group=2\n')
    ok "mudancas depois: linha nova do menu fica" cmp "$MENU" \
        <(printf '%s\n' '#!/bin/bash' '/usr/bin/antes &' 'emulationstation #auto' 'kodi #auto' 'depois #auto')

    # O estado de uma instalação desfeita não pode valer para a próxima
    sed -i 's/console=tty1/console=tty2/' "$CMD"
    ok "instala depois de desfazer" rodar
    ok "instala depois de desfazer: estado novo" igual "$(cat "$E/cmdline.removidos")" console=tty2
}

grupo_estado() {
    local antes
    preparar; rm "$LISTA"
    ok "sem lista: instala" rodar
    ok "sem lista: lista criada" test -s "$LISTA"
    ok "sem lista: marca sem-lista" test -e "$E/sem-lista" -a ! -e "$E/splashscreen.list"
    ok "sem lista: instala de novo" rodar
    ok "sem lista: marca nao muda" test -e "$E/sem-lista" -a ! -e "$E/splashscreen.list"
    ok "sem lista: desfaz" rodar --desfazer
    ok "sem lista: lista removida" test ! -e "$LISTA"

    preparar; echo do-usuario >"$HUSH"
    ok "hushlogin existente: instala" rodar
    ok "hushlogin existente: nao marca" test -d "$E" -a ! -e "$E/criou-hushlogin"
    ok "hushlogin existente: instala de novo" rodar
    ok "hushlogin existente: segue sem marca" test -d "$E" -a ! -e "$E/criou-hushlogin"
    ok "hushlogin existente: desfaz" rodar --desfazer
    ok "hushlogin existente: mantido" igual "$(cat "$HUSH")" do-usuario

    preparar
    ok "hushlogin preenchido depois: instala" rodar
    ok "hushlogin preenchido depois: era nosso" test -e "$E/criou-hushlogin" -a -e "$HUSH"
    echo do-usuario >"$HUSH"
    ok "hushlogin preenchido depois: instala de novo" rodar
    ok "hushlogin preenchido depois: desfaz" rodar --desfazer
    ok "hushlogin preenchido depois: mantido" igual "$(cat "$HUSH")" do-usuario

    preparar
    echo "console=tty1 quiet splash root=/dev/mmcblk0p2" >"$CMD"
    antes="$(soma)"
    ok "desfaz sem instalar" rodar --desfazer
    ok "desfaz sem instalar: nada muda" igual "$(soma)" "$antes"
}

# O que o usuário mudou depois de instalar tem de sobreviver a tudo
grupo_preservar_cmdline() {
    local base="a=1 root=/dev/x" antes
    por() { preparar; echo "$1" >"$CMD"; } # $1 = cmdline original
    volta() { # $1 = nome; $2 = cmdline esperado, na ordem
        ok "$1: desfaz" rodar --desfazer
        ok "$1: cmdline" igual "$(cat "$CMD")" "$2"
        antes="$(soma)"
        ok "$1: desfaz de novo" rodar --desfazer
        ok "$1: segundo desfazer nao muda nada" igual "$(soma)" "$antes"
    }

    por "$base console=tty1"
    ok "valores do usuario: instala" rodar
    sed -i 's/$/ loglevel=7 console=tty2 plymouth.enable=1 b=2/' "$CMD"
    volta "valores do usuario" "$base b=2 console=tty1 loglevel=7 console=tty2 plymouth.enable=1"

    por "$base console=tty1"
    ok "valor trocado no lugar: instala" rodar
    sed -i 's/loglevel=3/loglevel=7/; s/ splash / /' "$CMD"
    volta "valor trocado no lugar" "$base console=tty1 loglevel=7"

    por "$base console=tty1"
    ok "exemplar a mais: instala" rodar
    sed -i 's/$/ quiet loglevel=3/' "$CMD"
    volta "exemplar a mais" "$base console=tty1 quiet loglevel=3"

    por "$base quiet loglevel=3 splash console=tty3"
    ok "originais iguais aos nossos: instala" rodar
    ok "originais iguais aos nossos: sem repetir" igual "$(cat "$CMD")" "$base $NOSSAS"
    ok "originais iguais aos nossos: instala de novo" rodar
    volta "originais iguais aos nossos" "$base quiet loglevel=3 splash console=tty3"

    por "$base console=tty1 loglevel=4"
    ok "original recolocado: instala" rodar
    sed -i 's/$/ console=tty1/' "$CMD"
    volta "original recolocado" "$base loglevel=4 console=tty1"

    por "$base console=tty1"
    ok "reinstala no meio: instala" rodar
    sed -i 's/$/ loglevel=7 b=2/' "$CMD"
    ok "reinstala no meio: instala de novo" rodar
    ok "reinstala no meio: cmdline" igual "$(cat "$CMD")" "$base b=2 $NOSSAS"
    ok "reinstala no meio: estado soma o novo" igual "$(cat "$E/cmdline.removidos")" "console=tty1 loglevel=7"
    sed -i 's/$/ console=tty2/' "$CMD"
    ok "reinstala no meio: terceira vez" rodar
    ok "reinstala no meio: quarta vez" rodar
    ok "reinstala no meio: estado sem repetir" igual "$(cat "$E/cmdline.removidos")" "console=tty1 loglevel=7 console=tty2"
    volta "reinstala no meio" "$base b=2 console=tty1 loglevel=7 console=tty2"

    # Desfazer interrompido logo depois do cmdline.txt (a lista não pode ser gravada)
    por "$base quiet console=tty1"
    ok "desfazer interrompido: instala" rodar
    export FALHA_MV="$LISTA"
    ok "desfazer interrompido: falha" nao rodar --desfazer
    ok "desfazer interrompido: cmdline ja voltou" igual "$(cat "$CMD")" "$base quiet console=tty1"
    ok "desfazer interrompido: registro do cmdline ja apagado" test -d "$E" -a ! -e "$E/cmdline.removidos"
    unset FALHA_MV
    sed -i 's/$/ loglevel=3/' "$CMD"
    volta "desfazer interrompido" "$base quiet console=tty1 loglevel=3"
    ok "desfazer interrompido: lista volta" igual "$(cat "$LISTA")" /antigo.png

    por "$base loglevel=7"
    ok "ultimo valor vence: instala" rodar
    sed -i 's/$/ loglevel=5/' "$CMD"
    ok "ultimo valor vence: instala com 5" rodar
    sed -i 's/$/ loglevel=7/' "$CMD"
    ok "ultimo valor vence: instala com 7" rodar
    ok "ultimo valor vence: estado termina em 7" igual "$(cat "$E/cmdline.removidos")" "loglevel=5 loglevel=7"
    volta "ultimo valor vence" "$base loglevel=5 loglevel=7"

    # O último vale: a ordem dos loglevel não pode mudar se a instalação parou antes
    local acao
    for acao in desfaz instala; do
        por "$base loglevel=7 loglevel=3 console=tty2"; export FALHA_MV="$CMD"
        ok "dois loglevel ($acao): instalacao falha" nao rodar
        unset FALHA_MV
        [[ $acao == desfaz ]] || ok "dois loglevel ($acao): instala" rodar
        volta "dois loglevel ($acao)" "$base loglevel=7 loglevel=3 console=tty2"
    done
}

grupo_preservar_config() {
    local antes
    por() { preparar; printf 'a=1\n[cm5]\nb=2\n' >"$CFG"; ok "$1: instala" rodar; }
    volta() { # $1 = nome; $2 = config esperado depois de desfazer (formato do printf)
        ok "$1: instala de novo" rodar
        antes="$(cksum <"$CFG")"
        ok "$1: um bloco so, no fim" cmp <(tail -n 4 "$CFG"; grep -c CarvalhoOS "$CFG") <(bloco; echo 2)
        ok "$1: terceira vez" rodar
        ok "$1: instalar e estavel" igual "$(cksum <"$CFG")" "$antes"
        ok "$1: desfaz" rodar --desfazer
        ok "$1: config" cmp "$CFG" <(printf "$2")
    }
    direto() { ok "$1: desfaz sem reinstalar" rodar --desfazer; ok "$1: config sem reinstalar" cmp "$CFG" <(printf "$2"); }
    local n nome txt
    for n in volta direto; do
        nome="linha depois do bloco"; txt='a=1\n[cm5]\nb=2\n[all]\nc=3\n'
        por "$nome ($n)"; echo c=3 >>"$CFG"; $n "$nome ($n)" "$txt"
        nome="secao propria depois"; txt='a=1\n[cm5]\nb=2\n# nota\n[pi4]\nc=3\n'
        por "$nome ($n)"; printf '# nota\n[pi4]\nc=3\n' >>"$CFG"; $n "$nome ($n)" "$txt"
        nome="linha dentro do bloco"; txt='a=1\n[cm5]\nb=2\n[all]\nc=3\n'
        por "$nome ($n)"; sed -i 's/^disable_splash=1$/&\nc=3/' "$CFG"; $n "$nome ($n)" "$txt"
        nome="secao dentro do bloco"; txt='a=1\n[cm5]\nb=2\n[pi4]\nc=3\nd=4\n'
        por "$nome ($n)"; sed -i 's/^disable_splash=1$/&\n[pi4]\nc=3/' "$CFG"; echo d=4 >>"$CFG"; $n "$nome ($n)" "$txt"
        nome="dentro e depois"; txt='a=1\n[cm5]\nb=2\n[all]\nc=3\nd=4\n'
        por "$nome ($n)"; sed -i 's/^disable_splash=1$/&\nc=3/' "$CFG"; echo d=4 >>"$CFG"; $n "$nome ($n)" "$txt"
        nome="linha antes do bloco"; txt='a=1\nc=3\n[cm5]\nb=2\n'
        por "$nome ($n)"; sed -i 's/^a=1$/&\nc=3/' "$CFG"; $n "$nome ($n)" "$txt"
    done
    # O [pi4] do usuário ficou antes do nosso [all]; y=1, depois do bloco, vale para [all]
    por "secao antes do nosso [all]"
    sed -i 's/^# >>> CarvalhoOS$/&\n[pi4]\nx=1/' "$CFG"; echo y=1 >>"$CFG"
    direto "secao antes do nosso [all]" 'a=1\n[cm5]\nb=2\n[pi4]\nx=1\n[all]\ny=1\n'
    por "linha antes do nosso [all]"
    sed -i 's/^# >>> CarvalhoOS$/&\nx=1/' "$CFG"
    volta "linha antes do nosso [all]" 'a=1\n[cm5]\nb=2\nx=1\n'

    # Só o nosso bloco sobrou: desfazer deixa o arquivo vazio e ainda termina
    por "so o bloco"; bloco >"$CFG"
    ok "so o bloco: desfaz" rodar --desfazer
    ok "so o bloco: config vazio" test -f "$CFG" -a ! -s "$CFG"
    ok "so o bloco: cmdline voltou" grep -q console=tty1 "$CMD"
    ok "so o bloco: desfaz de novo" rodar --desfazer
    por "so o bloco, interrompido"; bloco >"$CFG"; export FALHA_MV="$CMD"
    ok "so o bloco, interrompido: falha" nao rodar --desfazer
    unset FALHA_MV
    ok "so o bloco, interrompido: desfaz de novo" rodar --desfazer
    ok "so o bloco, interrompido: cmdline voltou" grep -q console=tty1 "$CMD"
}

grupo_preservar_lista() {
    preparar
    ok "lista trocada: instala" rodar
    echo /minha.png >"$LISTA"
    ok "lista trocada: desfaz" rodar --desfazer
    ok "lista trocada: fica a do usuario" igual "$(cat "$LISTA")" /minha.png

    preparar
    ok "lista trocada e reinstala: instala" rodar
    echo /minha.png >"$LISTA"
    ok "lista trocada e reinstala: instala de novo" rodar
    ok "lista trocada e reinstala: nosso video na lista" grep -q carvalho-boot.mp4 "$LISTA"
    ok "lista trocada e reinstala: estado novo" igual "$(cat "$E/splashscreen.list")" /minha.png
    ok "lista trocada e reinstala: desfaz" rodar --desfazer
    ok "lista trocada e reinstala: volta a do usuario" igual "$(cat "$LISTA")" /minha.png

    preparar; rm "$LISTA"
    ok "lista criada depois: instala" rodar
    echo /minha.png >"$LISTA"
    ok "lista criada depois: instala de novo" rodar
    ok "lista criada depois: desfaz" rodar --desfazer
    ok "lista criada depois: volta a do usuario" igual "$(cat "$LISTA")" /minha.png

    preparar
    ok "lista apagada depois: instala" rodar
    rm "$LISTA"
    ok "lista apagada depois: desfaz" rodar --desfazer
    ok "lista apagada depois: segue sem lista" test ! -e "$LISTA"

    # Linhas somadas à nossa também são do usuário: só a nossa é trocada, no lugar
    local caso
    for caso in 'desfaz' 'reinstala' 'reinstala duas vezes'; do
        preparar
        ok "linhas somadas ($caso): instala" rodar
        sed -i '1i /antes.png' "$LISTA"; echo /depois.png >>"$LISTA"
        [[ $caso == desfaz ]] || ok "linhas somadas ($caso): instala de novo" rodar
        [[ $caso != *duas* ]] || ok "linhas somadas ($caso): terceira vez" rodar
        ok "linhas somadas ($caso): desfaz" rodar --desfazer
        ok "linhas somadas ($caso): todas na ordem" cmp "$LISTA" <(printf '/antes.png\n/antigo.png\n/depois.png\n')
    done

    preparar; rm "$LISTA"
    ok "sem lista e linha somada: instala" rodar
    echo /minha.png >>"$LISTA"
    ok "sem lista e linha somada: desfaz" rodar --desfazer
    ok "sem lista e linha somada: so a do usuario" igual "$(cat "$LISTA")" /minha.png

    local alvo
    for alvo in etc/splashscreen.list var/lib/carvalhoos/splashscreen.list; do
        preparar
        ok "reinstalar interrompido em $alvo: instala" rodar
        echo /minha.png >>"$LISTA"; export FALHA_MV="$R/$alvo"
        ok "reinstalar interrompido em $alvo: falha" nao rodar
        ok "reinstalar interrompido em $alvo: linha do usuario na lista" grep -qx /minha.png "$LISTA"
        unset FALHA_MV
        ok "reinstalar interrompido em $alvo: desfaz" rodar --desfazer
        ok "reinstalar interrompido em $alvo: lista sem repetir nem perder" cmp "$LISTA" <(printf '/antigo.png\n/minha.png\n')
    done

    preparar
    ok "lista esvaziada e reinstala: instala" rodar
    : >"$LISTA"
    ok "lista esvaziada e reinstala: instala de novo" rodar
    ok "lista esvaziada e reinstala: nosso video na lista" test -s "$LISTA"
    ok "lista esvaziada e reinstala: desfaz" rodar --desfazer
    ok "lista esvaziada e reinstala: fica vazia" test -f "$LISTA" -a ! -s "$LISTA"

    preparar
    ok "lista apagada e reinstala: instala" rodar
    rm "${LISTA:?}"
    ok "lista apagada e reinstala: instala de novo" rodar
    ok "lista apagada e reinstala: nosso video na lista" test -s "$LISTA"
    ok "lista apagada e reinstala: desfaz" rodar --desfazer
    ok "lista apagada e reinstala: segue sem lista" test ! -e "$LISTA"
}

grupo_registro_perdido() {
    local s c base="a=1 console=serial0,115200 root=/dev/x"
    for c in "$base" "$base console=tty2"; do
        preparar; echo "$c" >"$CMD"
        ok "registro perdido ($c): instala" rodar
        ok "registro perdido ($c): havia registro" test -e "$E/usuario" -a -e "$E/cmdline.removidos"
        rm -rf "${R:?}/var/lib/carvalhoos"
        recusa "registro perdido ($c): instalar"
        recusa "registro perdido ($c): desfazer" --desfazer
    done

    # Um sinal de cada vez, sem registro nenhum
    for s in bloco lista hook getty menu; do
        preparar; mkdir -p "${GETTY%/*}"; echo "$base console=tty2" >"$CMD"
        case $s in
            bloco) bloco >>"$CFG" ;;
            lista) echo /home/pi/RetroPie/splashscreens/carvalho-boot.mp4 >>"$LISTA" ;;
            hook) cp "$REPO/system/boot/04-carvalho-splash.sh" "$HOOK" ;;
            getty) echo '[Service]' >"$GETTY" ;;
            menu) echo "$LINHA_MENU" >"$MENU" ;;
        esac
        recusa "so o sinal $s: instalar"
        recusa "so o sinal $s: desfazer" --desfazer
    done

    # Parte do registro se perdeu
    for s in usuario cmdline.removidos splashscreen.list; do
        preparar; echo "$base console=tty2" >"$CMD"
        ok "sem $s: instala" rodar
        ok "sem $s: existia" test -f "$E/$s"
        rm "${E:?}/${s:?}"
        recusa "sem $s: instalar"
        recusa "sem $s: desfazer" --desfazer
    done

    # Sem "usuario" não há registro: depois da recuperação à mão descrita em
    # docs/INSTALACAO.md, um resto antigo não pode virar o "original"
    preparar; echo "$base console=tty1" >"$CMD"; copiar
    ok "resto de registro: instala" rodar
    rm "${E:?}/usuario"
    echo "$base console=tty2" >"$CMD"; cp "$O/config.txt" "$CFG"; echo /antigo.png >"$LISTA"
    rm "${HOOK:?}" "${GETTY:?}" "${UNIDADE:?}"; cp "$T/orig/${MENU#"$R/"}" "$MENU"
    ok "resto de registro: instala depois de recuperar a mao" rodar
    ok "resto de registro: desfaz" rodar --desfazer
    ok "resto de registro: so o console atual volta" igual "$(cat "$CMD")" "$base console=tty2"

    # Nada instalado
    for c in "$base console=tty2 quiet" "$base $NOSSAS"; do
        preparar; echo "$c" >"$CMD"; s="$(soma)"
        ok "nada instalado ($c): desfazer sai com 0" rodar --desfazer
        ok "nada instalado ($c): diz que nao ha instalacao" diz '^Não há instalação registrada'
        ok "nada instalado ($c): nao diz restaurado" nao diz restaurado
        ok "nada instalado ($c): nada muda" igual "$(soma)" "$s"
        case "$c" in
            *tty3*) ok "nada instalado ($c): AVISO" diz '^AVISO:' ;;
            *) ok "nada instalado ($c): sem AVISO" nao diz '^AVISO:' ;;
        esac
    done
    ok "opcoes ja iguais: instala" rodar # $CMD já tem as nossas opções
    ok "opcoes ja iguais: AVISO no stderr" grep -q '^AVISO:' "$T/avisos"
    ok "opcoes ja iguais: desfaz" rodar --desfazer
    ok "opcoes ja iguais: ficam" igual "$(cat "$CMD")" "$base $NOSSAS"
}

grupo_registro_atual() {
    local acao alvo f base="a=1 root=/dev/x"
    # Instalação parada antes do cmdline.txt: o que está nele ainda é tudo do usuário
    for acao in desfaz instala; do
        preparar; echo "$base loglevel=7 loglevel=3" >"$CMD"
        export FALHA_MV="$CFG"
        ok "opcao posta apos parar ($acao): instalacao falha" nao rodar
        unset FALHA_MV
        ok "opcao posta apos parar ($acao): sem cmdline.mudou" test -e "$E/cmdline.removidos" -a ! -e "$E/cmdline.mudou"
        sed -i 's/$/ splash/' "$CMD"
        if [[ $acao == instala ]]; then
            ok "opcao posta apos parar: instala" rodar
            ok "opcao posta apos parar: registro refeito" igual "$(cat "$E/cmdline.removidos")" "loglevel=7 loglevel=3 splash"
            ok "opcao posta apos parar: com cmdline.mudou" test -e "$E/cmdline.mudou"
        fi
        ok "opcao posta apos parar ($acao): desfaz" rodar --desfazer
        ok "opcao posta apos parar ($acao): cmdline" igual "$(cat "$CMD")" "$base loglevel=7 loglevel=3 splash"
    done

    # cmdline.mudando é anotado antes de o cmdline.txt mudar; ao desfazer, sai com o registro dele
    preparar; copiar; export FALHA_MV="$CMD"
    ok "parou no cmdline: falha" nao rodar
    unset FALHA_MV
    ok "parou no cmdline: gravacao anotada" test -e "$E/cmdline.mudando" -a ! -e "$E/cmdline.mudou"
    ok "parou no cmdline: ainda nao mudou" cmp "$CMD" "$O/cmdline.txt"
    preparar; ok "desfazer parou na lista: instala" rodar
    export FALHA_MV="$LISTA"; ok "desfazer parou na lista: falha" nao rodar --desfazer; unset FALHA_MV
    ok "desfazer parou na lista: registro do cmdline ja saiu" test -e "$E/usuario" -a ! -e "$E/cmdline.mudou" -a ! -e "$E/cmdline.mudando" -a ! -e "$E/cmdline.removidos"

    # Desfazer parado logo depois de trocar o cmdline.txt: repetir não muda a ordem
    preparar; echo "$base loglevel=7 loglevel=3" >"$CMD"
    ok "parou depois do cmdline: instala" rodar
    sed -i 's/$/ console=tty1/' "$CMD"
    export PARA_DEPOIS="$CMD"
    ok "parou depois do cmdline: falha" nao rodar --desfazer
    unset PARA_DEPOIS
    ok "parou depois do cmdline: ja trocado" igual "$(cat "$CMD")" "$base loglevel=7 loglevel=3 console=tty1"
    ok "parou depois do cmdline: desfaz de novo" rodar --desfazer
    ok "parou depois do cmdline: ordem mantida" igual "$(cat "$CMD")" "$base loglevel=7 loglevel=3 console=tty1"

    # Parou ao gravar o cmdline.txt e o usuário mexeu nele: a mudança e a ordem ficam
    for acao in desfaz instala; do
        preparar; echo "$base loglevel=7 loglevel=3" >"$CMD"
        export FALHA_MV="$CMD"
        ok "parou no cmdline e usuario mudou ($acao): falha" nao rodar
        unset FALHA_MV
        sed -i 's/$/ splash/' "$CMD"
        [[ $acao == desfaz ]] || ok "parou no cmdline e usuario mudou: instala" rodar
        ok "parou no cmdline e usuario mudou ($acao): desfaz" rodar --desfazer
        ok "parou no cmdline e usuario mudou ($acao): cmdline" igual "$(cat "$CMD")" "$base loglevel=7 loglevel=3 splash"
    done
    # console=tty3 já era do usuário: instalação parada não é registro perdido
    preparar; echo "$base console=tty3" >"$CMD"; export FALHA_MV="$CFG"
    ok "tty3 do usuario e parou: falha" nao rodar
    unset FALHA_MV
    sed -i 's/$/ loglevel=7/' "$CMD"
    ok "tty3 do usuario e parou: desfaz" rodar --desfazer
    ok "tty3 do usuario e parou: cmdline fica" igual "$(cat "$CMD")" "$base console=tty3 loglevel=7"
    ok "tty3 do usuario e parou: config volta" nao grep -q CarvalhoOS "$CFG"
    ok "tty3 do usuario e parou: hook sai" test ! -e "$HOOK"
    # Parou logo depois de gravar: já são as nossas opções
    preparar; echo "$base loglevel=7 loglevel=3" >"$CMD"; export PARA_DEPOIS="$CMD"
    ok "instalar parou depois do cmdline: falha" nao rodar
    unset PARA_DEPOIS
    ok "instalar parou depois do cmdline: ja trocado" igual "$(cat "$CMD")" "$base $NOSSAS"
    ok "instalar parou depois do cmdline: desfaz" rodar --desfazer
    ok "instalar parou depois do cmdline: volta" igual "$(cat "$CMD")" "$base loglevel=7 loglevel=3"

    if [[ "$(uname -s)" == Linux ]]; then
        for acao in "" --desfazer; do
            preparar
            [[ -z "$acao" ]] || ok "lista com link quebrado: instala antes" rodar
            ln -sf "$R/nao-existe" "$LISTA"
            recusa "lista com link quebrado ($acao)" $acao
            ok "lista com link quebrado ($acao): link fica" igual "$(readlink "$LISTA")" "$R/nao-existe"
        done
    fi

    preparar; ok "sem cmdline.mudou: instala" rodar
    ok "sem cmdline.mudou: existia" test -e "$E/cmdline.mudou"
    rm "${E:?}/cmdline.mudou"
    recusa "sem cmdline.mudou: instalar"
    recusa "sem cmdline.mudou: desfazer" --desfazer

    # Resto de registro: sai só o que tem nome nosso, e nada dele é usado
    for acao in desfaz instala; do
        preparar; mkdir -p "$E/pasta"; echo "$base console=tty2" >"$CMD"; copiar
        echo console=tty9 >"$E/cmdline.removidos"; echo /velha.png >"$E/splashscreen.list"; echo meu >"$E/temporarios"
        for f in cmdline.mudou cmdline.mudando criou-hushlogin splash-desativado sem-lista; do : >"$E/$f"; done
        echo meu >"$E/notas.txt"; echo meu >"$E/pasta/x"; echo meu >"$HUSH"; : >"$HUSH"
        if [[ $acao == instala ]]; then
            ok "resto com notas: instala" rodar
            ok "resto com notas: registro novo" igual "$(cat "$E/cmdline.removidos" "$E/splashscreen.list" | xargs)" "console=tty2 /antigo.png"
            ok "resto com notas: hushlogin do usuario nao e marcado" test ! -e "$E/criou-hushlogin"
        fi
        ok "resto com notas ($acao): desfaz" rodar --desfazer
        ok "resto com notas ($acao): so o do usuario fica" igual "$(cd "$E" && find . -type f | sort | xargs)" "./notas.txt ./pasta/x"
        ok "resto com notas ($acao): cmdline" cmp "$CMD" "$O/cmdline.txt"
        ok "resto com notas ($acao): lista" igual "$(cat "$LISTA")" /antigo.png
        ok "resto com notas ($acao): hushlogin fica" test -e "$HUSH"
    done
    preparar; echo meu >"$E"
    ok "arquivo no lugar da pasta: desfazer sai com 0" rodar --desfazer
    ok "arquivo no lugar da pasta: fica" igual "$(cat "$E")" meu

    # Links simbólicos continuam links; muda o arquivo de destino
    if [[ "$(uname -s)" == Linux ]]; then
        preparar; mkdir "$R/real"
        for f in "$CMD" "$CFG" "$LISTA"; do mv "$f" "$R/real/"; ln -s "$R/real/${f##*/}" "$f"; done
        copiar
        for acao in "" "" --desfazer; do
            ok "links: roda ($acao)" rodar $acao
            for f in "$CMD" "$CFG" "$LISTA"; do
                ok "links: ${f##*/} segue link ($acao)" igual "$(readlink "$f")" "$R/real/${f##*/}"
            done
            [[ -n "$acao" ]] || ok "links: destino mudou" grep -q "$NOSSAS" "$R/real/cmdline.txt"
        done
        ok "links: cmdline volta" cmp "$CMD" "$T/orig/real/cmdline.txt"
        ok "links: config volta" cmp "$CFG" "$T/orig/real/config.txt"
        ok "links: lista volta" igual "$(cat "$LISTA")" /antigo.png
        ok "links: sem sobras" igual "$(arquivos)" "$(cd "$T/orig" && find . -type f | sort)"
    fi
}

# Originais que se confundem com as nossas opções: nada pode se perder nem trocar de ordem
grupo_originais_parecidos() {
    local o onde base="a=1 root=/dev/x"
    for o in "loglevel=7 console=tty3 loglevel=3" "$NOSSAS" "loglevel=7 $NOSSAS loglevel=5" "console=tty2 quiet loglevel=7 loglevel=3 loglevel=7 quiet"; do
        preparar; echo "$base $o" >"$CMD"
        ok "original '$o': instala" rodar
        ok "original '$o': registro e copia exata" igual "$(cat "$E/cmdline.removidos")" "$o"
        ok "original '$o': cmdline" igual "$(cat "$CMD")" "$base $NOSSAS"
        ok "original '$o': instala de novo" rodar
        ok "original '$o': registro nao muda" igual "$(cat "$E/cmdline.removidos")" "$o"
        ok "original '$o': desfaz" rodar --desfazer
        ok "original '$o': volta igual" igual "$(cat "$CMD")" "$base $o"

        # Instalar para antes do cmdline.txt, ao gravar e logo depois; o usuário soma uma opção
        for onde in config gravando depois; do
            preparar; echo "$base $o" >"$CMD"
            case $onde in
                config) export FALHA_MV="$CFG" ;;
                gravando) export FALHA_MV="$CMD" ;;
                depois) export PARA_DEPOIS="$CMD" ;;
            esac
            ok "original '$o', instalar para ($onde): falha" nao rodar
            unset FALHA_MV PARA_DEPOIS
            sed -i 's/$/ loglevel=6/' "$CMD"
            ok "original '$o', instalar para ($onde): desfaz" rodar --desfazer
            ok "original '$o', instalar para ($onde): cmdline" igual "$(cat "$CMD")" "$base $o loglevel=6"
        done
        # Desfazer para ao gravar e logo depois
        for onde in gravando depois; do
            preparar; echo "$base $o" >"$CMD"
            ok "original '$o', desfazer para ($onde): instala" rodar
            sed -i 's/$/ loglevel=6/' "$CMD"
            if [[ $onde == gravando ]]; then export FALHA_MV="$CMD"; else export PARA_DEPOIS="$CMD"; fi
            ok "original '$o', desfazer para ($onde): falha" nao rodar --desfazer
            unset FALHA_MV PARA_DEPOIS
            ok "original '$o', desfazer para ($onde): desfaz de novo" rodar --desfazer
            ok "original '$o', desfazer para ($onde): cmdline" igual "$(cat "$CMD")" "$base $o loglevel=6"
        done
    done
}

# Sem edição do usuário, o cmdline.txt volta byte a byte (o último console= é o principal);
# com edição, valem as opções, com um AVISO sobre a ordem
aviso_ordem() { grep -q '^AVISO:.*ordem' "$T/avisos"; }
por() { preparar; printf "$1" >"$CMD"; copiar; } # $1 = cmdline original, no formato do printf
exato() { # $1 = nome: desfaz sem AVISO e com o original idêntico
    ok "$1: desfaz" rodar --desfazer
    ok "$1: byte a byte" cmp "$CMD" "$O/cmdline.txt"
    ok "$1: sem AVISO de ordem" nao aviso_ordem
    ok "$1: desfaz de novo" rodar --desfazer
    ok "$1: segue igual" cmp "$CMD" "$O/cmdline.txt"
}
editado() { # $1 = nome; $2 = cmdline esperado
    ok "$1: desfaz" rodar --desfazer
    ok "$1: cmdline" igual "$(cat "$CMD")" "$2"
    ok "$1: AVISO de ordem" aviso_ordem
    ok "$1: registro sai" test ! -e "$E"
}
grupo_ordem_original() {
    local o caso onde c
    for o in 'console=tty1 console=serial0,115200 root=/dev/x a=1\n' \
        'console=serial0,115200 console=tty1 root=/dev/x quiet a=1\n' \
        '  console=tty1   root=/dev/x  quiet a=1  \n' \
        'console=tty1 root=/dev/x quiet a=1\r\n' \
        'console=tty1 root=/dev/x quiet a=1' \
        '\nconsole=tty1 root=/dev/x a=1\n\n' \
        'console=tty1\troot=/dev/x\tquiet a=1\n' \
        'quiet console=tty3 root=/dev/x console=serial0,115200\n' \
        "$NOSSAS root=/dev/x console=serial0,115200\\n"; do
        por "$o"
        ok "original [$o]: instala" rodar
        ok "original [$o]: copia guardada" cmp "$E/cmdline.original" "$O/cmdline.txt"
        exato "original [$o]"
        por "$o"
        ok "original [$o]: instala" rodar
        ok "original [$o]: reinstala" rodar
        ok "original [$o]: copia nao muda ao reinstalar" cmp "$E/cmdline.original" "$O/cmdline.txt"
        exato "original [$o], reinstalado"
        # Parou logo depois de gravar o cmdline.txt, sem edição do usuário
        for caso in desfaz instala; do
            por "$o"; export PARA_DEPOIS="$CMD"
            ok "original [$o], parou depois de gravar ($caso): falha" nao rodar
            unset PARA_DEPOIS
            [[ $caso == desfaz ]] || ok "original [$o], parou depois de gravar: instala" rodar
            exato "original [$o], parou depois de gravar ($caso)"
        done
        # Desfazer que parou antes e depois da troca
        for onde in FALHA_MV PARA_DEPOIS; do
            por "$o"; ok "original [$o], desfazer para ($onde): instala" rodar
            export "$onde=$CMD"
            ok "original [$o], desfazer para ($onde): falha" nao rodar --desfazer
            unset "$onde"
            exato "original [$o], desfazer para ($onde)"
        done
    done

    # Cada instalação guarda o original dela
    por 'console=tty1 console=serial0,115200 root=/dev/x\n'
    ok "outro original: instala" rodar
    ok "outro original: desfaz" rodar --desfazer
    printf 'root=/dev/y  console=tty2 console=serial0,9600' >"$CMD"; copiar
    ok "outro original: instala de novo" rodar
    exato "outro original"
    # A instalação ou o desfazer parou e o usuário trocou só a ordem e os espaços
    por 'console=tty1 console=serial0,115200 root=/dev/x\n'; export FALHA_MV="$CFG"
    ok "ordem nova apos parar: falha" nao rodar
    unset FALHA_MV
    printf 'console=serial0,115200  root=/dev/x console=tty1\n' >"$CMD"; copiar
    ok "ordem nova apos parar: instala" rodar
    exato "ordem nova apos parar"
    por 'console=tty1 console=serial0,115200 root=/dev/x\n'
    ok "ordem nova apos desfazer parar: instala" rodar
    export FALHA_MV="$LISTA"; ok "ordem nova apos desfazer parar: falha" nao rodar --desfazer; unset FALHA_MV
    ok "ordem nova apos desfazer parar: ja voltou" cmp "$CMD" "$O/cmdline.txt"
    printf 'console=serial0,115200  root=/dev/x console=tty1\n' >"$CMD"; copiar
    ok "ordem nova apos desfazer parar: instala de novo" rodar
    exato "ordem nova apos desfazer parar"

    # Edição do usuário: valem as opções, e o AVISO
    o='console=tty1 console=serial0,115200 root=/dev/x\n'
    por "$o"; ok "editado depois: instala" rodar
    sed -i 's/$/ b=2/' "$CMD"
    editado "editado depois" "console=serial0,115200 root=/dev/x b=2 console=tty1"
    for caso in b=2 loglevel=7; do
        por "$o"; ok "editado e reinstalado ($caso): instala" rodar
        sed -i "s/\$/ $caso/" "$CMD"
        ok "editado e reinstalado ($caso): reinstala" rodar
        [[ $caso == b=2 ]] && c="b=2 console=tty1" || c="console=tty1 loglevel=7"
        editado "editado e reinstalado ($caso)" "console=serial0,115200 root=/dev/x $c"
    done
    por "$o"; ok "opcao tirada: instala" rodar
    sed -i 's/ splash / /' "$CMD"
    editado "opcao tirada" "console=serial0,115200 root=/dev/x console=tty1"
    por "$o"; ok "root trocado: instala" rodar
    sed -i 's|/dev/x|/dev/y|' "$CMD"
    editado "root trocado" "console=serial0,115200 root=/dev/y console=tty1"
    # Registro de uma versão que ainda não guardava a cópia
    for caso in desfaz reinstala; do
        por "$o"; ok "sem cmdline.original ($caso): instala" rodar
        rm "${E:?}/cmdline.original"
        [[ $caso == desfaz ]] || ok "sem cmdline.original: reinstala" rodar
        editado "sem cmdline.original ($caso)" "console=serial0,115200 root=/dev/x console=tty1"
    done
}

# Instalação ou desfazer que parou na gravação: cmdline.mudando diz qual linha era a nossa
grupo_linha_anotada() {
    local base="a=1 root=/dev/x" o onde fim novo c
    # A escolha feita depois de instalar vale mais que o arquivo original
    por 'console=tty1 console=serial0,115200 root=/dev/x\n'
    ok "console recolocado: instala" rodar
    sed -i 's/$/ console=tty1/' "$CMD"
    ok "console recolocado: reinstala" rodar
    ok "console recolocado: copia do original sai" test ! -e "$E/cmdline.original"
    ok "console recolocado: reinstala outra vez" rodar
    ok "console recolocado: copia nao volta" test ! -e "$E/cmdline.original"
    editado "console recolocado" "console=serial0,115200 root=/dev/x console=tty1"

    # A linha é anotada antes da troca, em toda instalação, e vira cmdline.mudou
    por "$base console=tty1\\n"; export FALHA_MV="$CMD"
    ok "linha anotada: falha" nao rodar
    ok "linha anotada: conteudo" igual "$(cat "$E/cmdline.mudando")" "$base $NOSSAS"
    unset FALHA_MV
    ok "linha anotada: instala" rodar
    ok "linha anotada: vira cmdline.mudou" igual "$(cat "$E/cmdline.mudou")" "$base $NOSSAS"
    ok "linha anotada: sem cmdline.mudando" test ! -e "$E/cmdline.mudando"
    sed -i 's/$/ b=2/' "$CMD"; export FALHA_MV="$CMD"
    ok "linha anotada ao reinstalar: falha" nao rodar
    ok "linha anotada ao reinstalar: conteudo" igual "$(cat "$E/cmdline.mudando")" "$base b=2 $NOSSAS"
    unset FALHA_MV
    ok "linha anotada ao reinstalar: instala" rodar
    ok "linha anotada ao reinstalar: cmdline.mudou novo" igual "$(cat "$E/cmdline.mudou")" "$base b=2 $NOSSAS"
    editado "linha anotada ao reinstalar" "$base b=2 console=tty1"

    # Um começa pelo outro: vale o mais longo. Iguais: é do usuário
    for o in "$base" "$base console=tty3 quiet" "$base $NOSSAS" "$base $NOSSAS loglevel=5" "$NOSSAS $base" "$base console=tty1"; do
        for onde in FALHA_MV PARA_DEPOIS; do
            for fim in "" " loglevel=7" " b=2"; do
                for novo in "" z=1; do
                    # Só a linha da vez; com z=1 na frente nenhuma das duas serve de começo
                    [[ -z "$novo" || "$o" != *"$NOSSAS"* ]] || continue
                    por "$o\\n"; export "$onde=$CMD"
                    ok "comeco [$o] ($onde$fim $novo): falha" nao rodar
                    unset "$onde"
                    sed -i "s/\$/$fim/; s/^/${novo:+$novo }/" "$CMD"
                    ok "comeco [$o] ($onde$fim $novo): desfaz" rodar --desfazer
                    c="${novo:+$novo }$o$fim"
                    # Editado depois da troca: as que não controlamos vêm antes das que voltam
                    if [[ $onde == PARA_DEPOIS && -n "$fim" && "$o" != "$base $NOSSAS" ]]; then
                        c="$(sed "s|$base||; s|^ *||; s| *$||" <<<"$o")"; c="${c:+ $c}"
                        if [[ "$fim" == " b=2" ]]; then c="$fim$c"; else c+="$fim"; fi
                        c="${novo:+$novo }$base$c"
                    fi
                    ok "comeco [$o] ($onde$fim $novo): cmdline" igual "$(cat "$CMD")" "$c"
                done
            done
        done
    done

    # Desfazer que parou depois de o usuário mudar e reinstalar: vale a linha mais nova
    o="loglevel=7 $NOSSAS loglevel=5"
    por "$base $o\\n"; ok "linha mais nova: instala" rodar
    sed -i 's/$/ b=2/' "$CMD"
    ok "linha mais nova: reinstala" rodar
    export FALHA_MV="$CMD"; ok "linha mais nova: desfazer falha" nao rodar --desfazer; unset FALHA_MV
    editado "linha mais nova" "$base b=2 $o"
}

# Queda de energia: a anotação e o temporário ficam em partições diferentes, então o
# sync vem entre anotar e criar, e entre apagar o temporário e apagar a anotação
grupo_desfazer_interrompido() {
    local base="a=1 root=/dev/x" o edicao onde certo caso
    # Parar o desfazer e repetir tem de dar no mesmo que desfazer de uma vez
    for o in "loglevel=7 $NOSSAS loglevel=5" "$NOSSAS" "$NOSSAS loglevel=5" "console=tty3 quiet" "console=tty1"; do
        for edicao in "s/x/y/" "s/^/z=1 /" "s/ splash / /" "s/$/ loglevel=6/" "s/x/y/; s/$/ loglevel=6/"; do
            caso="original '$o', edicao '$edicao'"
            por "$base $o\\n"; rodar; sed -i "$edicao" "$CMD"
            ok "$caso: desfaz de uma vez" rodar --desfazer
            certo="$(cat "$CMD")"
            [[ "$o$edicao" != "loglevel=7 $NOSSAS loglevel=5s/x/y/" ]] ||
                ok "$caso: as opcoes do usuario voltam" igual "$certo" "a=1 root=/dev/y $o"
            for onde in FALHA_MV PARA_DEPOIS; do
                por "$base $o\\n"; rodar; sed -i "$edicao" "$CMD"
                export "$onde=$CMD"; ok "$caso ($onde): falha" nao rodar --desfazer; unset "$onde"
                ok "$caso ($onde): desfaz" rodar --desfazer
                ok "$caso ($onde): cmdline" igual "$(cat "$CMD")" "$certo"
                # Só avisa se o resultado não é idêntico ao original
                if [[ "$certo" == "$base $o" ]]; then ok "$caso ($onde): sem AVISO" nao aviso_ordem
                else ok "$caso ($onde): avisa da ordem" aviso_ordem; fi
                ok "$caso ($onde): registro sai" test ! -e "$E"

                # Parou, instalou de novo (parando ou nao) e desfez
                por "$base $o\\n"; rodar; sed -i "$edicao" "$CMD"
                export "$onde=$CMD"; rodar --desfazer
                ok "$caso ($onde), reinstala: falha" nao rodar; unset "$onde"
                ok "$caso ($onde), reinstala: instala" rodar
                ok "$caso ($onde), reinstala: sem linha de volta" test ! -e "$E/cmdline.voltando"
                ok "$caso ($onde), reinstala: desfaz" rodar --desfazer
                ok "$caso ($onde), reinstala: mesmas opcoes" igual "$(opcoes "$CMD" | sort -u)" "$(sort -u <(opcoes <(echo "$certo")) <([[ "$edicao" != *splash* ]] || opcoes <(echo "$o")))"
            done
        done
    done

    # Parou e o usuario editou o meio: sem como saber, recusa e nao diz que restaurou
    for o in "loglevel=7 $NOSSAS loglevel=5" "$NOSSAS loglevel=5" "console=tty1"; do
        for onde in FALHA_MV PARA_DEPOIS; do
            caso="incerto '$o' ($onde)"
            por "$base $o\\n"; rodar
            export "$onde=$CMD"; ok "$caso: falha" nao rodar --desfazer; unset "$onde"
            if [[ "$o" == console=tty1 ]]; then
                echo "a=1 root=/dev/y quiet loglevel=3 splash" >"$CMD"
            else
                echo "a=1 root=/dev/y $NOSSAS" >"$CMD"
            fi
            recusa "$caso, desfazer" --desfazer
            recusa "$caso, instalar"
            # O que o guia manda fazer
            cp "$E/cmdline.voltando" "$CMD"
            ok "$caso: desfaz depois do guia" rodar --desfazer
            ok "$caso: original" igual "$(cat "$CMD")" "$base $o"
            ok "$caso: registro sai" test ! -e "$E"
        done
    done
}

grupo_ordem_do_sync() {
    local caso
    mkdir "$T/bin"
    cat >"$T/bin/sync" <<'FALSO'
#!/bin/bash
: >"$CARVALHO_RAIZ.ultimo"
notas="$CARVALHO_RAIZ/var/lib/carvalhoos/temporarios"
[[ ! -f "$notas" ]] || while IFS= read -r a; do [[ -e "$a" ]] || echo "$a"; done <"$notas" >"$CARVALHO_RAIZ.ultimo"
cat "$CARVALHO_RAIZ.ultimo" >>"$CARVALHO_RAIZ.vistos"
FALSO
    cat >"$T/bin/mv" <<FALSO
#!/bin/bash
case "\$1" in *.carvalhoos.*)
    if grep -qxF -- "\$1" "\$CARVALHO_RAIZ.vistos"; then echo "criado certo"; else echo "criado antes do sync: \$1"; fi >>"\$CARVALHO_RAIZ.ordem" ;;
esac
exec "$TUDO/bin/mv" "\$@"
FALSO
    cat >"$T/bin/rm" <<FALSO
#!/bin/bash
if [[ "\${!#}" == */temporarios && -f "\${!#}" ]]; then
    while IFS= read -r a; do
        if grep -qxF -- "\$a" "\$CARVALHO_RAIZ.ultimo"; then echo "anotacao certa"; else echo "anotacao apagada antes do sync: \$a"; fi
    done <"\${!#}" >>"\$CARVALHO_RAIZ.ordem"
fi
exec $(type -P rm) "\$@"
FALSO
    chmod +x "$T/bin/"*
    ordem() { # $1 = nome: houve criação e remoção, todas na ordem certa
        ok "$1: ordem certa" igual "$(sort -u "$R.ordem" | xargs)" "anotacao certa criado certo"
        ok "$1: sem temporarios nem anotacao" igual "$(find "$R" -name '*.carvalhoos.*' -o -name temporarios)" ""
    }
    for caso in instala reinstala desfaz; do
        preparar; : >"$R.vistos"; : >"$R.ultimo"
        PATH="$T/bin:$PATH"
        [[ $caso == instala ]] || { ok "sync ($caso): instala antes" rodar; : >"$R.ordem"; }
        case $caso in desfaz) ok "sync ($caso): roda" rodar --desfazer ;; *) ok "sync ($caso): roda" rodar ;; esac
        ordem "sync ($caso)"
        # Sobra de uma execução que parou com o temporário no disco
        preparar; : >"$R.vistos"; : >"$R.ultimo"
        [[ $caso == instala ]] || ok "sync, sobra ($caso): instala antes" rodar
        export FALHA_MV="$CMD"
        case $caso in desfaz) ok "sync, sobra ($caso): para" nao rodar --desfazer ;; *) ok "sync, sobra ($caso): para" nao rodar ;; esac
        unset FALHA_MV
        ok "sync, sobra ($caso): temporario ficou" test -n "$(find "$B" -name 'cmdline.txt.carvalhoos.*')"
        : >"$R.ordem"
        ok "sync, sobra ($caso): roda" rodar --desfazer
        ordem "sync, sobra ($caso)"
    done
}

nossos_tmp() { find "$R" -type f -name '*.carvalhoos.*' ! -name '*.do-usuario' ! -name '*.carvalhoos.12345678' ! -name '*.carvalhoos.ABC*'; }
grupo_temporarios() {
    local f alvo acao antes alheio
    # Arquivos do usuário com nomes parecidos, ao lado de cada arquivo que mudamos
    vizinhos() {
        for f in "$CMD" "$CFG" "$LISTA" "$MENU" "$HOOK" "$GETTY" "$HUSH" "$VIDEO"; do
            mkdir -p "${f%/*}"
            for alheio in novo bak carvalhoos.12345678 carvalhoos.ABCDEFGH carvalhoos.ABC carvalhoos.do-usuario; do
                echo "do usuario: ${f##*/} $alheio" >"$f.$alheio"
            done
        done
    }
    soma_vizinhos() { (cd "$R" && find . -type f \( -name '*.novo' -o -name '*.bak' -o -name '*.carvalhoos.12345678' -o -name '*.carvalhoos.ABC*' -o -name '*.do-usuario' \) -exec cksum {} + | sort -k3); }
    limpo() { ok "$1: nenhum temporario nosso" igual "$(nossos_tmp)" ""; ok "$1: vizinhos intactos" igual "$(soma_vizinhos)" "$antes"; }

    preparar; vizinhos; antes="$(soma_vizinhos)"
    ok "vizinhos: sao 48" igual "$(($(wc -l <<<"$antes")))" 48
    ok "vizinhos: instala" rodar; limpo "vizinhos: instala"
    ok "vizinhos: instala de novo" rodar; limpo "vizinhos: instala de novo"
    ok "vizinhos: desfaz" rodar --desfazer; limpo "vizinhos: desfaz"

    # Parar em cada gravação da instalação
    for alvo in var/lib/carvalhoos/usuario var/lib/carvalhoos/cmdline.removidos var/lib/carvalhoos/splashscreen.list \
        var/lib/carvalhoos/criou-hushlogin etc/splashscreen.list boot/firmware/config.txt boot/firmware/cmdline.txt; do
        for acao in desfaz instala; do
            preparar; vizinhos; antes="$(soma_vizinhos)"; copiar
            export FALHA_MV="$R/$alvo"
            ok "para em $alvo: falha" nao rodar
            unset FALHA_MV
            ok "para em $alvo: havia um temporario, anotado" grep -qxF "$(nossos_tmp)" "$E/temporarios"
            ok "para em $alvo: vizinhos intactos" igual "$(soma_vizinhos)" "$antes"
            if [[ $acao == instala ]]; then
                ok "para em $alvo: instala" rodar
                limpo "para em $alvo e instala"
                ok "para em $alvo e instala: sem lista de temporarios" test -d "$E" -a ! -e "$E/temporarios"
            fi
            ok "para em $alvo ($acao): desfaz" rodar --desfazer
            limpo "para em $alvo ($acao) e desfaz"
            ok "para em $alvo ($acao): cmdline" cmp "$CMD" "$O/cmdline.txt"
            ok "para em $alvo ($acao): config" cmp "$CFG" "$O/config.txt"
            ok "para em $alvo ($acao): lista" igual "$(cat "$LISTA")" /antigo.png
        done
    done
    # Parar em cada gravação de desfazer
    for alvo in boot/firmware/config.txt boot/firmware/cmdline.txt etc/splashscreen.list; do
        preparar; vizinhos; antes="$(soma_vizinhos)"; copiar
        ok "desfazer para em $alvo: instala" rodar
        export FALHA_MV="$R/$alvo"
        ok "desfazer para em $alvo: falha" nao rodar --desfazer
        ok "desfazer para em $alvo: nao diz restaurado" nao diz restaurado
        unset FALHA_MV
        ok "desfazer para em $alvo: havia temporario" test -n "$(nossos_tmp)"
        ok "desfazer para em $alvo: desfaz de novo" rodar --desfazer
        limpo "desfazer para em $alvo"
        ok "desfazer para em $alvo: cmdline" cmp "$CMD" "$O/cmdline.txt"
        ok "desfazer para em $alvo: lista" igual "$(cat "$LISTA")" /antigo.png
    done

    # Se o nome sorteado já existir, o arquivo do usuário não é sobrescrito
    preparar; vizinhos; antes="$(soma_vizinhos)"
    mkdir "$T/bin"
    printf '#!/bin/sh\n[ "$1" = -u ] || exec "%s" "$@"\necho "%s"\n' "$(type -P mktemp)" "$CFG.carvalhoos.12345678" >"$T/bin/mktemp"; chmod +x "$T/bin/mktemp"
    PATH="$T/bin:$PATH" ok "nome ja existente: recusa gravar" nao rodar
    ok "nome ja existente: parou ao gravar" diz 'não foi possível criar'
    ok "nome ja existente: vizinhos intactos" igual "$(soma_vizinhos)" "$antes"
    ok "nome ja existente: desfaz" rodar --desfazer
    ok "nome ja existente: vizinhos intactos depois de desfazer" igual "$(soma_vizinhos)" "$antes"

    # Lista de temporários adulterada ou cortada: só sai o que tem o nosso formato inteiro
    for acao in '' --desfazer; do
        preparar; vizinhos; echo foto >"$R/home/pi/foto.png"; antes="$(soma_vizinhos)"
        ok "temporarios adulterado ($acao): instala antes" rodar
        echo nosso >"$CMD.carvalhoos.x1Y2z3W4"
        printf '%s\n' "$CMD" "$CFG" "$R/home/pi/foto.png" "" "$B/*" "$CMD.carvalhoos.????????" "$CMD.carvalhoos." \
            "$CMD.carvalhoos.do-usuario" "$CMD.novo" "$CMD.carvalhoos.x1Y2z3W4" >"$E/temporarios"
        printf '%s' "$CMD.carvalhoos.ABC" >>"$E/temporarios"
        ok "temporarios adulterado ($acao): roda" rodar $acao
        ok "temporarios adulterado ($acao): anotado e no formato sai" test ! -e "$CMD.carvalhoos.x1Y2z3W4"
        ok "temporarios adulterado ($acao): cmdline e config ficam" test -s "$CMD" -a -s "$CFG"
        ok "temporarios adulterado ($acao): foto fica" test -s "$R/home/pi/foto.png"
        limpo "temporarios adulterado ($acao)"
    done
}

grupo_menu() {
    local linha
    for linha in 'emulationstation --debug #auto' 'attract #auto' 'emulationstation #automatico'; do
        preparar; echo "$linha" >"$MENU"
        ok "menu '$linha': instala" rodar
        ok "menu '$linha': AVISO no stderr" grep -q '^AVISO:' "$T/avisos"
        ok "menu '$linha': nao muda" igual "$(cat "$MENU")" "$linha"
        ok "menu '$linha': resto instalado" grep -q "$NOSSAS\$" "$CMD"
    done
    # A linha precisa funcionar e deixar visível o que o menu escreve
    preparar; mkdir "$T/es"
    printf '#!/bin/sh\necho saida; echo erro >&2\n' >"$T/es/emulationstation"; chmod +x "$T/es/emulationstation"
    echo 'emulationstation #auto' >"$MENU"
    ok "menu executa: instala" rodar
    ok "menu executa: tela limpa, saida visivel, cor restaurada" igual \
        "$(PATH="$T/es:$PATH" bash "$MENU" 2>&1)" "$(printf '\033[30m\033[2Jsaida\nerro\n\033[0m')"
}

grupo_recusas() {
    preparar; recusa "opcao desconhecida" --nada
    preparar; QUEM="" recusa "SUDO_USER vazio"
    preparar; mkdir "$R/home/root"; QUEM=root recusa "SUDO_USER root"
    preparar; rm "$CMD"; recusa "sem cmdline.txt"
    preparar; rm "$CFG"; recusa "sem config.txt"
    preparar; : >"$CFG"; recusa "config.txt vazio"
    preparar; echo "console=tty1 quiet" >"$CMD"; recusa "sem root="
    preparar; echo "console=tty1 root= rootwait" >"$CMD"; recusa "root= sem valor"
    preparar; echo "console=tty1 nfsroot=10.0.0.1:/pi" >"$CMD"; recusa "so nfsroot="
    preparar; : >"$CMD"; recusa "cmdline.txt vazio"
    preparar; rm "$MODULO"; recusa "sem modulo splashscreen"
    preparar; rm "$MENU"; recusa "sem autostart.sh"
    preparar; echo '# >>> CarvalhoOS' >>"$CFG"; recusa "so marcador inicial"
    preparar; echo '# <<< CarvalhoOS' >>"$CFG"; recusa "so marcador final"
}

grupo_recusas_video_e_desfazer() {
    FONTE="$T/repo"
    mkdir -p "$FONTE/scripts" "$FONTE/system" "$FONTE/assets/brand"
    cp "$REPO/scripts/instalar-boot.sh" "$FONTE/scripts/"; cp -r "$REPO/system/boot" "$FONTE/system/"
    preparar; recusa "sem video"
    : >"$FONTE/assets/brand/boot-splash.mp4"
    preparar; recusa "video vazio"
    echo video >"$FONTE/assets/brand/boot-splash.mp4"
    preparar; ok "copia do repositorio com video instala" rodar
    FONTE=""

    preparar; ok "desfazer sem root=: instala antes" rodar
    sed -i 's/ root=[^ ]*//' "$CMD"; recusa "desfazer sem root=" --desfazer
    preparar; ok "desfazer sem marcador final: instala antes" rodar
    sed -i '/^# <<< CarvalhoOS/d' "$CFG"; recusa "desfazer sem marcador final" --desfazer
    preparar; ok "desfazer sem marcador inicial: instala antes" rodar
    sed -i '/^# >>> CarvalhoOS/d' "$CFG"; recusa "desfazer sem marcador inicial" --desfazer
}

grupo_recusas_novas() {
    local caso
    preparar; mkdir "$R/home/ana"
    ok "outro usuario: instala" rodar
    ok "outro usuario: estado guarda quem instalou" igual "$(cat "$E/usuario")" pi
    QUEM=ana recusa "outro usuario instala"
    QUEM=ana recusa "outro usuario desfaz" --desfazer
    ok "outro usuario: o dono desfaz" rodar --desfazer
    QUEM=ana ok "outro usuario: depois de desfeito pode instalar" rodar

    for caso in 'root=/dev/x a=1\n#root=/dev/velho\n' 'a=1\n\nroot=/dev/x\n' 'root=/dev/x b="c  quiet d"\n' 'root="/dev/x"\n'; do
        preparar; printf "$caso" >"$CMD"; recusa "cmdline '$caso'"
        preparar; ok "cmdline '$caso': instala antes" rodar
        printf "$caso" >"$CMD"; recusa "desfazer com cmdline '$caso'" --desfazer
    done
    preparar; printf '\nroot=/dev/x a=1\n \n\n' >"$CMD"
    ok "linhas em branco no cmdline: instala" rodar
    ok "linhas em branco no cmdline: uma linha" cmp "$CMD" <(echo "root=/dev/x a=1 $NOSSAS")
}

falha_no_meio() { # $1 = nome; $2 = caminho que atrapalha a instalação (ou FALHA_MV)
    ok "$1: instalacao falha" nao rodar
    ok "$1: sugere --desfazer" diz --desfazer
    ok "$1: cmdline intacto" cmp "$CMD" "$O/cmdline.txt"
    [[ "$1" == *cmdline* ]] || ok "$1: config intacto" cmp "$CFG" "$O/config.txt"
    ok "$1: estado ja gravado" test -f "$E/cmdline.removidos"
    unset FALHA_MV; [[ -z "${2:-}" ]] || rm -rf "${2:?}" "${T:?}/orig/${2#"$R/"}"
    ok "$1: desfaz" rodar --desfazer
    ok "$1: opcoes originais" cmp "$CMD" "$O/cmdline.txt"
    ok "$1: config original" cmp "$CFG" "$O/config.txt"
    ok "$1: mesmos arquivos de antes" igual "$(arquivos)" "$(cd "$T/orig" && find . -type f | sort)"
}
grupo_falhas() {
    local antes
    preparar; echo arquivo >"$R/home/pi/RetroPie"; copiar
    falha_no_meio "RetroPie e um arquivo" "$R/home/pi/RetroPie"
    preparar; mkdir -p "${GETTY%/*/*}"; echo arquivo >"${GETTY%/*}"; copiar
    falha_no_meio "getty bloqueado" "${GETTY%/*}"
    preparar; copiar; export FALHA_MV="$CFG"
    falha_no_meio "escrita do config falha"
    preparar; copiar; export FALHA_MV="$CMD"
    falha_no_meio "escrita do cmdline falha"
    # Sem conseguir guardar o estado, nada pode mudar
    preparar; echo arquivo >"$E"; antes="$(soma)"
    ok "estado bloqueado: instalacao falha" nao rodar
    ok "estado bloqueado: nada muda" igual "$(soma)" "$antes"
}

# Trocar entre arcade e vídeo, e falta de compilador
grupo_arcade() {
    local antes
    preparar; export FALHA_GCC=1; recusa "sem compilador"
    ok "sem compilador: diz o que instalar" diz 'apt install -y g++ libdrm-dev'
    copiar
    ok "video sem compilador: instala" rodar --video
    ok "video: lista com o video" grep -q carvalho-boot.mp4 "$LISTA"
    ok "video: sem unidade do arcade" test ! -e "${UNIDADE%/*}"
    ok "video: sem programas do arcade" test ! -e "$PROGRAMAS"
    ok "sem compilador: desfaz mesmo assim" rodar --desfazer
    ok "video: mesmos arquivos de antes" igual "$(arquivos)" "$(cd "$T/orig" && find . -type f | sort)"
    unset FALHA_GCC

    preparar; copiar
    ok "troca: instala com video" rodar --video; antes="$(soma)"
    ok "troca: passa para o arcade" rodar
    ok "troca: arcade ativo" test -s "$UNIDADE"
    ok "troca: volta para o video" rodar --video
    ok "troca: igual a so ter instalado o video" igual "$(soma)" "$antes"
    ok "troca: arcade de novo" rodar
    echo meu >"$PROGRAMAS/do-usuario"; echo '[Unit]' >"${UNIDADE%/*}/do-usuario.conf"
    export FALHA_GCC=1; antes="$(soma)"
    ok "reinstala sem compilador: recusa" nao rodar
    ok "reinstala sem compilador: nada muda" igual "$(soma)" "$antes"
    unset FALHA_GCC
    ok "arquivos do usuario: desfaz" rodar --desfazer
    ok "arquivos do usuario: ficam" test -e "$PROGRAMAS/do-usuario" -a -e "${UNIDADE%/*}/do-usuario.conf"
    ok "arquivos do usuario: os nossos saem" test ! -e "$UNIDADE" -a ! -e "$PROGRAMAS/arcade" -a ! -e "$PROGRAMAS/abertura.sh"
    ok "troca: cmdline volta byte a byte" cmp "$CMD" "$O/cmdline.txt"

    preparar; mkdir -p "${UNIDADE%/*}"; echo '[Service]' >"$UNIDADE"
    recusa "so a unidade do arcade, sem registro"
    recusa "so a unidade do arcade, sem registro: desfazer" --desfazer
}

# A cópia testada só troca os caminhos fixos. O RetroPie falso anota que foi chamado e "toca" um vídeo
abrir() { # espera o que foi chamado, até 5 s
    : >"$T/chamadas"; rm -f "$T/pid"
    CHAMADAS="$T/chamadas" sh "$T/abertura.sh"
    for _ in $(seq 50); do ! grep -q "$1" "$T/chamadas" || break; sleep 0.1; done
    xargs <"$T/chamadas"
}
acabou() { for _ in $(seq 60); do kill -0 "$1" 2>/dev/null || return 0; sleep 0.1; done; return 1; }
grupo_abertura() {
    local p v
    sed "s|^ARCADE=.*|ARCADE=$T/arcade|; s|^RETROPIE=.*|RETROPIE=$T/retropie|; s|^CONFIG=.*|CONFIG=$T/cfg|; s|^LISTA=.*|LISTA=$T/lista|; s|^PID=[^ ]*|PID=$T/pid|; s|\"\$0\" --tocar|sh \"\$0\" --tocar|" \
        "$REPO/system/boot/abertura.sh" >"$T/abertura.sh"
    ok "abertura: usa o pid do RetroPie" grep -q '^PID=/dev/shm/rp-splashscreen.pid' "$REPO/system/boot/abertura.sh"
    printf '#!/bin/sh\necho retropie >>"$CHAMADAS"\nsleep 2 >/dev/null 2>&1 &\necho $! >"%s"\n' "$T/pid" >"$T/retropie"
    printf '#!/bin/sh\necho arcade >>"$CHAMADAS"\nexit 0\n' >"$T/arcade"; chmod +x "$T/retropie" "$T/arcade"
    echo /home/pi/RetroPie/splashscreens/carvalho-boot.mp4 >"$T/lista"
    ok "abertura: toca o arcade" igual "$(abrir arcade)" arcade
    echo 'RANDOMIZE="disabled"' >"$T/cfg"
    ok "abertura: toca o arcade com a configuracao padrao" igual "$(abrir arcade)" arcade
    echo 'RANDOMIZE="custom"' >"$T/cfg"
    ok "abertura: aleatoria e escolha do usuario" igual "$(abrir retropie)" retropie
    rm "$T/cfg"
    echo /outra.png >"$T/lista"
    ok "abertura: outra imagem e escolha do usuario" igual "$(abrir retropie)" retropie
    printf '/a/carvalho-boot.mp4\n/outra.png\n' >"$T/lista"
    ok "abertura: lista com mais itens e escolha do usuario" igual "$(abrir retropie)" retropie
    rm "$T/lista"
    ok "abertura: sem lista usa o RetroPie" igual "$(abrir retropie 2>/dev/null)" retropie
    echo /a/carvalho-boot.mp4 >"$T/lista"
    mv "$T/arcade" "$T/guardado"
    ok "abertura: sem arcade usa o RetroPie" igual "$(abrir retropie)" retropie

    printf '#!/bin/sh\necho arcade >>"$CHAMADAS"\nsleep 1\nexit 1\n' >"$T/arcade"; chmod +x "$T/arcade"
    : >"$T/chamadas"; rm -f "$T/pid"
    CHAMADAS="$T/chamadas" sh "$T/abertura.sh" 2>/dev/null
    for _ in $(seq 30); do [ -s "$T/pid" ] && break; sleep 0.1; done
    p="$(cat "$T/pid")"
    for _ in $(seq 60); do grep -q retropie "$T/chamadas" && break; sleep 0.1; done; sleep 0.3
    v="$(cat "$T/pid")"
    ok "abertura: falha do arcade toca o video" igual "$(xargs <"$T/chamadas")" "arcade retropie"
    ok "abertura: o login espera o video de reserva" kill -0 "$p"
    ok "abertura: o RetroPie pode encerrar o video" test "$v" != "$p"
    ok "abertura: termina com o video" acabou "$p"

    printf '#!/bin/sh\ntrap "echo parou >>\\"$CHAMADAS\\"; exit 0" TERM\necho arcade >>"$CHAMADAS"\nfor i in 1 2 3 4 5 6 7 8; do sleep 0.5; done\necho inteiro >>"$CHAMADAS"\n' >"$T/arcade"
    : >"$T/chamadas"; rm -f "$T/pid"
    CHAMADAS="$T/chamadas" sh "$T/abertura.sh"
    for _ in $(seq 50); do grep -q arcade "$T/chamadas" && break; sleep 0.1; done
    p="$(cat "$T/pid")"; kill "$p"
    ok "abertura: encerrada pelo RetroPie, termina" acabou "$p"
    ok "abertura: encerrada, para o arcade e nao toca o video" igual "$(xargs <"$T/chamadas")" "arcade parou"
}

# Carrega o hook como o shell de login faria, com comandos falsos no PATH.
# /dev/shm é fixo no hook; a cópia testada só troca esse caminho.
hook() { # $1 = tty; $2 = pid do vlc ("" = nenhum); $3 = saída do timeout; $4 = shell
    : >"$T/chamadas"
    env -u DISPLAY PATH="$T/bin:$PATH" FTTY="$1" FVLC="$2" FSAI="${3:-0}" CHAMADAS="$T/chamadas" \
        "${4:-bash}" -c '. "$1"; echo "status $?"' - "$T/hook.sh" >"$T/saida" 2>"$T/avisos"
    cat "$T/chamadas" "$T/saida" "$T/avisos"
}
grupo_hook() {
    local origem="$REPO/system/boot/04-carvalho-splash.sh" pid="$T/pid" p vivo="status 0" c
    ok "hook: usa o pid do RetroPie" grep -q /dev/shm/rp-splashscreen.pid "$origem"
    ok "hook: nunca chama exit" nao grep -Eq '^[^#]*\bexit\b' "$origem"
    sed "s|/dev/shm/rp-splashscreen.pid|$pid|g" "$origem" >"$T/hook.sh"
    mkdir "$T/bin"
    printf '#!/bin/sh\necho "$FTTY"\n' >"$T/bin/tty"
    printf '#!/bin/sh\n[ "$*" = "-o -x vlc" ] || echo "pgrep $*" >>"$CHAMADAS"\n[ -n "$FVLC" ] && echo "$FVLC"\n' >"$T/bin/pgrep"
    printf '#!/bin/sh\necho "timeout $1 $2 $3" >>"$CHAMADAS"\nexit $FSAI\n' >"$T/bin/timeout"
    chmod +x "$T/bin/"*

    ok "hook: sem arquivo de pid nao espera" igual "$(hook /dev/tty1 456)" "$vivo"
    printf ' 123 \r\n' >"$pid"
    for c in bash sh; do
        ok "hook ($c): espera o pid, limite de 12 s" igual "$(hook /dev/tty1 456 0 $c)" "timeout 12 tail --pid=123"$'\n'"$vivo"
    done
    ok "hook: fora do tty1 nao espera" igual "$(hook /dev/tty2 456)" "$vivo"
    ok "hook: ssh nao espera" igual "$(hook /dev/pts/0 456)" "$vivo"
    ok "hook: limite estourado nao e erro" igual "$(hook /dev/tty1 456 124)" "timeout 12 tail --pid=123"$'\n'"$vivo"
    for c in '' abc '12x'; do
        printf '%s\n' "$c" >"$pid"
        ok "hook: pid '$c' usa o vlc" igual "$(hook /dev/tty1 456)" "timeout 12 tail --pid=456"$'\n'"$vivo"
        ok "hook: pid '$c' sem vlc nao espera" igual "$(hook /dev/tty1 "")" "$vivo"
    done
    : >"$pid"
    ok "hook: arquivo de pid sem nenhum byte usa o vlc" igual "$(hook /dev/tty1 456)" "timeout 12 tail --pid=456"$'\n'"$vivo"

    echo 123 >"$pid"
    ok "hook: nao deixa variaveis" igual "$(env -u DISPLAY PATH="$T/bin:$PATH" FTTY=/dev/tty1 FVLC=1 FSAI=0 CHAMADAS="$T/chamadas" \
        bash -c 'v() { compgen -v | grep -vE "^(_|PIPESTATUS|BASH.*)$"; compgen -A function; }; v >"$2.1"; . "$1"; v >"$2.2"; diff "$2.1" "$2.2"' - "$T/hook.sh" "$T/vars" 2>&1)" ""

    # Com timeout e tail de verdade: volta quando o vídeo termina (saída 0),
    # não porque o limite estourou (saída 124)
    rm "$T/bin/timeout"
    printf '#!/bin/sh\n%s "$@"\necho "saida $?" >>"$CHAMADAS"\n' "$(type -P timeout)" >"$T/bin/timeout.tmp"
    mv "$T/bin/timeout.tmp" "$T/bin/timeout"; chmod +x "$T/bin/timeout"
    sleep 2 & p=$!
    echo "$p" >"$pid"
    ok "hook real: volta quando o video acaba" igual "$(hook /dev/tty1 "")" "saida 0"$'\n'"$vivo"
    ok "hook real: esperou o processo acabar" nao kill -0 "$p" 2>/dev/null
}

for g in ${*:-$(compgen -A function grupo_)}; do
    mkdir "$TUDO/$g"
    (T="$TUDO/$g"; "$g"; echo "fim") >"$TUDO/$g.txt" 2>&1 &
done
wait
for r in "$TUDO"/*.txt; do
    [[ "$(tail -n 1 "$r")" == fim ]] || echo "FALHA $(basename "$r" .txt) interrompido" >>"$r"
    sed '/^fim$/d' "$r"
done
total="$(cat "$TUDO"/*.txt | grep -cE '^(ok    |FALHA )')"
falhas="$(cat "$TUDO"/*.txt | grep -c '^FALHA ')"
echo
if [[ $falhas -eq 0 ]]; then echo "Todos os $total testes passaram"; else echo "$falhas falha(s) em $total testes"; exit 1; fi

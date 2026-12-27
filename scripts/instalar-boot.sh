#!/usr/bin/env bash
# Boot limpo do CarvalhoOS: esconde os textos do Linux e toca a abertura arcade.
# Rodar no Raspberry Pi, depois de instalar o RetroPie:
#   sudo bash scripts/instalar-boot.sh
#   sudo bash scripts/instalar-boot.sh --video      (vídeo do logo 3D, sem o arcade)
#   sudo bash scripts/instalar-boot.sh --desfazer
# Pode ser executado mais de uma vez.
set -Eeuo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OBRA=
RAIZ="${CARVALHO_RAIZ:-}" # só para testes: usa uma pasta no lugar de /

erro() { echo "ERRO: $*" >&2; exit 1; }

case "${1:-}" in
    "" | --video | --desfazer) ;;
    *) erro "opção desconhecida: $1" ;;
esac
if [[ -z "$RAIZ" && $EUID -ne 0 ]]; then erro "rode com sudo"; fi
USUARIO="${SUDO_USER:-}"
[[ -n "$USUARIO" && "$USUARIO" != root ]] || erro "rode com sudo a partir do usuário do console, não como root"
if [[ -n "$RAIZ" ]]; then CASA="$RAIZ/home/$USUARIO"; else CASA="$(getent passwd "$USUARIO" | cut -d: -f6 || true)"; fi
[[ -n "$CASA" && -d "$CASA" ]] || erro "pasta pessoal de $USUARIO não encontrada"

# Bookworm em diante usa /boot/firmware; antes era /boot
BOOT="$RAIZ/boot/firmware"
[[ -f "$BOOT/cmdline.txt" ]] || BOOT="$RAIZ/boot"
CMDLINE="$BOOT/cmdline.txt"
CONFIG="$BOOT/config.txt"
ESTADO="$RAIZ/var/lib/carvalhoos" # o que --desfazer precisa saber do sistema original
LISTA="$RAIZ/etc/splashscreen.list"
ESPERA="$RAIZ/etc/profile.d/04-carvalho-splash.sh"
GETTY="$RAIZ/etc/systemd/system/getty@tty1.service.d/carvalho.conf"
AUTOSTART="$RAIZ/opt/retropie/configs/all/autostart.sh"
VIDEO="$CASA/RetroPie/splashscreens/carvalho-boot.mp4"
VIDEO_LISTA="${VIDEO#"$RAIZ"}"
PROGRAMAS="$RAIZ/usr/local/lib/carvalhoos" # arcade e abertura.sh
UNIDADE="$RAIZ/etc/systemd/system/asplashscreen.service.d/carvalho.conf"

# quiet redefine o loglevel para 4, por isso loglevel=3 precisa vir depois
NOSSOS="console=tty3 quiet loglevel=3 splash logo.nologo vt.global_cursor_default=0 plymouth.enable=0"
# [all] garante que a opção valha mesmo se o arquivo terminar em outra seção
BLOCO=$'# >>> CarvalhoOS\n[all]\ndisable_splash=1\n# <<< CarvalhoOS'
MENU_ORIGINAL='emulationstation #auto'
# Os avisos de abertura saem em preto no preto; a saída não é redirecionada
# porque as ferramentas abertas pelo menu (raspi-config) precisam do terminal
MENU_NOSSO="printf '\\033[30m\\033[2J'; emulationstation; printf '\\033[0m' #auto"

# gravar ARQUIVO REGEX COMANDO...: grava a saída do comando em um temporário e só
# troca o original se o comando deu certo e o resultado contém REGEX ("" = não confere).
# O nome do temporário é anotado antes de existir: só apagamos o que é nosso. O sync
# garante essa ordem no cartão, porque a anotação e o arquivo ficam em partições diferentes
gravar() {
    local arquivo="$1" regex="$2" novo
    shift 2
    [[ ! -L "$arquivo" ]] || arquivo="$(readlink -f "$arquivo")" # mantém o link do usuário
    novo="$(mktemp -u "$arquivo.carvalhoos.XXXXXXXX")"
    printf '%s\n' "$novo" >>"$ESTADO/temporarios"
    sync
    if ! (set -o noclobber && : >"$novo"); then
        sed -i '$d' "$ESTADO/temporarios" # o arquivo com esse nome não é nosso
        echo "ERRO: não foi possível criar $novo; $arquivo não foi alterado" >&2
        return 1
    fi
    if "$@" >"$novo" && { [[ -z "$regex" ]] || grep -qE "$regex" "$novo"; } && sync; then
        mv "$novo" "$arquivo"
        sync
    else
        rm -f "$novo"
        echo "ERRO: não foi possível gravar $arquivo; o arquivo não foi alterado" >&2
        return 1
    fi
}
# Registro sem "usuario" e sem sinais de instalação: resto de uma execução que parou
# no primeiro passo, ou de um conserto manual. Não vale como original
# "usuario" sai por último: sem ele, o resto não seria reconhecido
descartar_registro() {
    local nome
    [[ -d "$ESTADO" ]] || return 0
    limpar_temporarios
    for nome in cmdline.original cmdline.removidos cmdline.mudou cmdline.mudando cmdline.voltando splashscreen.list sem-lista criou-hushlogin splash-desativado usuario; do
        rm -f "$ESTADO/$nome"
    done
    rmdir "$ESTADO" 2>/dev/null || true # fica, se alguém guardou algo ali
}
# Sobras de uma execução interrompida
limpar_temporarios() {
    local novo
    [[ -f "$ESTADO/temporarios" ]] || return 0
    while IFS= read -r novo; do
        [[ "$novo" != *.carvalhoos.???????? ]] || rm -f "$novo"
    done <"$ESTADO/temporarios"
    sync # a anotação só sai depois que a remoção estiver no cartão
    rm -f "$ESTADO/temporarios"
}
gravar_cmdline() { gravar "$CMDLINE" '(^|[[:space:]])root=[^[:space:]]' "$@"; }

ler_itens() { read -r -d '' -a ITENS < <(tr -d '\r' <"$1") || true; } # read não expande curingas
# Separa o cmdline.txt atual (ou o arquivo $1): MANTIDOS e REMOVIDOS (os que o instalador controla)
ler_cmdline() {
    local item
    MANTIDOS=() REMOVIDOS=()
    ler_itens "${1:-$CMDLINE}"
    for item in "${ITENS[@]}"; do
        case "$item" in
            console=tty[0-9]* | loglevel=* | quiet | splash | logo.nologo | vt.global_cursor_default=* | plymouth.enable=*) REMOVIDOS+=("$item") ;;
            *) MANTIDOS+=("$item") ;;
        esac
    done
}

# Tira da lista REMOVIDOS um exemplar de cada item nosso; o que sobra em ALHEIOS é do usuário
separar_alheios() {
    local item nosso achou faltam=($NOSSOS)
    ALHEIOS=()
    for item in "${REMOVIDOS[@]}"; do
        achou=
        for nosso in "${!faltam[@]}"; do
            if [[ "${faltam[nosso]}" == "$item" ]]; then achou=1; unset "faltam[nosso]"; break; fi
        done
        [[ -n "$achou" ]] || ALHEIOS+=("$item")
    done
}

validar_boot() {
    local marcas
    [[ -f "$CMDLINE" && -f "$CONFIG" ]] || erro "cmdline.txt ou config.txt não encontrado em $BOOT"
    # Ao desfazer, vazio é normal: o arquivo podia ter só o nosso bloco
    [[ "${1:-}" == --desfazer || -s "$CONFIG" ]] || erro "$CONFIG está vazio; nada foi alterado"
    # Só a primeira linha vale; juntar as outras poderia trocar o root=
    [[ "$(grep -c '[^[:space:]]' "$CMDLINE" || true)" -le 1 ]] || erro "$CMDLINE tem mais de uma linha; corrija à mão. Nada foi alterado"
    ! grep -q '"' "$CMDLINE" || erro "$CMDLINE tem valores entre aspas, que este script não sabe preservar. Nada foi alterado"
    ler_cmdline
    # Um cmdline.txt sem root= impede o Pi de iniciar
    [[ " ${MANTIDOS[*]}" =~ \ root=[^\ ] ]] || erro "$CMDLINE não tem root=; nada foi alterado"
    marcas="$(grep -oE '^# (>>>|<<<) CarvalhoOS' "$CONFIG" || true)"
    [[ -z "$marcas" || "$marcas" == $'# >>> CarvalhoOS\n# <<< CarvalhoOS' ]] ||
        erro "bloco CarvalhoOS incompleto ou repetido em $CONFIG; corrija à mão. Nada foi alterado"
    [[ ! -L "$LISTA" || -e "$LISTA" ]] || erro "$LISTA é um link quebrado; corrija à mão. Nada foi alterado"
    if [[ -f "$ESTADO/usuario" && "$(<"$ESTADO/usuario")" != "$USUARIO" ]]; then
        erro "instalado pelo usuário $(<"$ESTADO/usuario"); rode com sudo a partir dele. Nada foi alterado"
    fi
}

lista_nossa() { [[ -f "$LISTA" ]] && grep -qxF "$VIDEO_LISTA" "$LISTA"; }
tem_bloco() { grep -q '^# >>> CarvalhoOS' "$CONFIG"; }
lista_guardada() { [[ -e "$ESTADO/splashscreen.list" || -e "$ESTADO/sem-lista" ]]; }
tem_sinais() {
    tem_bloco || lista_nossa || [[ -e "$ESPERA" || -e "$GETTY" || -e "$UNIDADE" ]] ||
        { [[ -f "$AUTOSTART" ]] && grep -qxF "$MENU_NOSSO" "$AUTOSTART"; }
}
# Itens de um arquivo, separados por um espaço, com espaço no fim
itens_de() ( ler_itens "$1"; printf '%s ' "${ITENS[@]}" )
# O cmdline.txt começa pela linha com as nossas opções ou pela original? Vale a mais longa,
# porque o usuário pode ter posto algo no fim. Se não começa por nenhuma, foi editado no
# meio: decide pelas opções que só nós pusemos. Sai com 2 quando não há como saber
tem_nossas_opcoes() (
    atual="$(itens_de "$CMDLINE")" original='' nossa='' de_antes='' tem=0 faltam=0
    removidos=" $(<"$ESTADO/cmdline.removidos") "
    controlados=" ${REMOVIDOS[*]} "
    if [[ -s "$ESTADO/cmdline.original" ]]; then
        original="$(itens_de "$ESTADO/cmdline.original")"
        ler_cmdline "$ESTADO/cmdline.original"
        nossa="${MANTIDOS[*]} $NOSSOS "
    fi
    if [[ -s "$ESTADO/cmdline.voltando" ]]; then
        original="$(itens_de "$ESTADO/cmdline.voltando")"
        ler_cmdline "$ESTADO/cmdline.voltando"
    fi
    [[ -z "$original" ]] || de_antes=" ${REMOVIDOS[*]} "
    [[ ! -s "$ESTADO/cmdline.mudando" ]] || nossa="$(itens_de "$ESTADO/cmdline.mudando")"
    [[ -n "$original" && "$atual" == "$original"* ]] || original=''
    [[ -n "$nossa" && "$atual" == "$nossa"* ]] || nossa=''
    if [[ -n "$original$nossa" ]]; then
        ((${#nossa} > ${#original}))
        exit
    fi
    [[ "$controlados" != "$de_antes" ]] || exit 1
    for item in $NOSSOS; do
        if [[ "$removidos" == *" $item "* ]]; then continue; fi
        if [[ "$controlados" == *" $item "* ]]; then tem=$((tem + 1)); else faltam=$((faltam + 1)); fi
    done
    if ((faltam && !tem)); then exit 1; fi
    if ((tem && !faltam)); then exit 0; fi
    [[ "$removidos" == *" console=tty3 "* || "$controlados" != *" console=tty3 "* ]] || exit 0
    [[ "$removidos" == *" $NOSSOS "* || "$controlados" != *" $NOSSOS "* ]] || exit 0
    exit 2
)
# O cmdline.txt está com as nossas opções? "cmdline.mudou" responde que sim. Já
# "cmdline.mudando" existe durante a gravação, ao instalar e ao desfazer: se a execução
# parou ali, só o conteúdo diz se a gravação aconteceu. Ao desfazer, ele é a linha que
# estava no arquivo, e "cmdline.voltando" é a que vai para lá
cmdline_nosso() {
    [[ -e "$ESTADO/cmdline.removidos" ]] || return 1
    [[ -e "$ESTADO/cmdline.mudou" ]] || { [[ -e "$ESTADO/cmdline.mudando" ]] && tem_nossas_opcoes; }
}
# Parou durante a gravação e o usuário editou o arquivo depois, de um jeito que não deixa
# saber de que lado ela parou
cmdline_incerto() {
    local r=0
    [[ -e "$ESTADO/cmdline.removidos" && -e "$ESTADO/cmdline.mudando" && ! -e "$ESTADO/cmdline.mudou" ]] || return 1
    tem_nossas_opcoes || r=$?
    [[ $r -eq 2 ]]
}
# O cmdline.txt ainda é exatamente o que gravamos sobre o original guardado? Então
# ele pode voltar idêntico, inclusive na ordem (o último console= é o principal)
cmdline_sem_edicao() (
    [[ -e "$ESTADO/cmdline.original" ]] || exit 1
    ler_cmdline "$ESTADO/cmdline.original"
    [[ "$(<"$CMDLINE")" == "${MANTIDOS[*]} $NOSSOS" && "$(<"$ESTADO/cmdline.removidos")" == "${REMOVIDOS[*]}" ]]
)
# Instalado, mas sem o registro do original. O registro é o primeiro a ser criado e
# o último a sair, então uma execução interrompida não cai aqui
registro_perdido() {
    if [[ ! -e "$ESTADO/usuario" ]]; then tem_sinais; return; fi
    if [[ -e "$ESTADO/cmdline.removidos" && ! -e "$ESTADO/cmdline.mudou" && ! -e "$ESTADO/cmdline.mudando" ]] &&
        tem_nossas_opcoes; then return 0; fi
    { tem_bloco && [[ ! -e "$ESTADO/cmdline.removidos" ]]; } || { lista_nossa && ! lista_guardada; }
}

# A lista atual com a nossa linha trocada pelo que havia no lugar dela
lista_original() {
    local linha
    while IFS= read -r linha || [[ -n "$linha" ]]; do
        if [[ "$linha" != "$VIDEO_LISTA" ]]; then
            printf '%s\n' "$linha"
        elif [[ -f "$ESTADO/splashscreen.list" ]]; then
            cat "$ESTADO/splashscreen.list"
        fi
    done <"$LISTA"
}

# sem_item ITEM LISTA...: a lista sem o item, para ele voltar no fim (vale o último)
sem_item() {
    local tirar="$1" item
    shift
    for item in "$@"; do [[ "$item" == "$tirar" ]] || printf '%s\n' "$item"; done
}

# Registra o que era do usuário antes de mudar. Reinstalar acrescenta o que ele
# tiver mudado desde então, sem perder o registro original
guardar_estado() {
    local item antes=() lista=
    [[ -e "$ESTADO/usuario" ]] || descartar_registro
    mkdir -p "$ESTADO"
    limpar_temporarios
    [[ -e "$ESTADO/usuario" ]] || gravar "$ESTADO/usuario" . printf '%s\n' "$USUARIO"
    if cmdline_nosso; then
        # Resolvido aqui: a próxima gravação troca o "cmdline.mudando"
        [[ -e "$ESTADO/cmdline.mudou" ]] || mv "$ESTADO/cmdline.mudando" "$ESTADO/cmdline.mudou"
        read -r -a antes <"$ESTADO/cmdline.removidos" || true
        separar_alheios
        # O usuário mudou opções nossas depois da instalação: a escolha dele prevalece,
        # então o arquivo original já não pode voltar idêntico
        [[ ${#ALHEIOS[@]} -eq 0 ]] || rm -f "$ESTADO/cmdline.original"
    else
        [[ "${REMOVIDOS[*]}" != "$NOSSOS" ]] ||
            echo "AVISO: $CMDLINE já tinha as opções do boot silencioso; --desfazer vai mantê-las" >&2
        antes=("${REMOVIDOS[@]}") ALHEIOS=()
        gravar "$ESTADO/cmdline.original" '' cat "$CMDLINE"
    fi
    for item in "${ALHEIOS[@]}"; do
        mapfile -t antes < <(sem_item "$item" "${antes[@]}")
        antes+=("$item")
    done
    if [[ ! -e "$ESTADO/cmdline.removidos" || "${antes[*]}" != "$(<"$ESTADO/cmdline.removidos")" ]]; then
        gravar "$ESTADO/cmdline.removidos" '' printf '%s\n' "${antes[*]}"
    fi
    rm -f "$ESTADO/cmdline.voltando" # de um desfazer que parou; o registro acima já vale
    if [[ ! -f "$LISTA" ]]; then
        rm -f "$ESTADO/splashscreen.list"
        gravar "$ESTADO/sem-lista" '' true
    elif ! lista_nossa; then
        gravar "$ESTADO/splashscreen.list" '' cat "$LISTA" # mesmo vazia: é escolha do usuário
        rm -f "$ESTADO/sem-lista"
    elif [[ -n "$(grep -vxF "$VIDEO_LISTA" "$LISTA" || true)" ]]; then
        # A lista em uso perde antes a nossa linha: se parar entre as duas gravações,
        # o que foi guardado não é somado outra vez às linhas que ainda estão nela
        lista="$(lista_original)"
        gravar "$LISTA" '' printf '%s\n' "$lista"
        gravar "$ESTADO/splashscreen.list" '' printf '%s\n' "$lista"
        rm -f "$ESTADO/sem-lista"
    fi
    [[ -e "$CASA/.hushlogin" || -e "$ESTADO/criou-hushlogin" ]] || gravar "$ESTADO/criou-hushlogin" '' true
    if [[ -z "$RAIZ" && ! -e "$ESTADO/splash-desativado" ]] && ! systemctl is-enabled --quiet asplashscreen; then
        gravar "$ESTADO/splash-desativado" '' true
    fi
}

instalar_video() {
    mkdir -p "$(dirname "$VIDEO")"
    cp "$REPO/assets/brand/boot-splash.mp4" "$VIDEO"
    [[ -n "$RAIZ" ]] || chown "$USUARIO:" "$(dirname "$VIDEO")" "$VIDEO"
    install -D -m 644 "$REPO/system/boot/04-carvalho-splash.sh" "$ESPERA"
    gravar "$LISTA" '' printf '%s\n' "$VIDEO_LISTA"
    [[ -n "$RAIZ" ]] || systemctl enable asplashscreen
}

# Compila antes de qualquer alteração: sem compilador, nada muda
compilar_arcade() {
    OBRA="$(mktemp -d)"
    trap 'rm -f "$OBRA/arcade"; rmdir "$OBRA"' EXIT
    echo "Compilando a abertura..."
    g++ -std=c++17 -O2 -I/usr/include/libdrm "$REPO/system/boot/arcade/arcade.cpp" -ldrm -o "$OBRA/arcade" && [[ -s "$OBRA/arcade" ]] ||
        erro "não foi possível compilar a abertura; nada foi alterado. Instale o que falta com: sudo apt install -y g++ libdrm-dev. Ou use --video para ficar com o vídeo do logo"
}

# O vídeo continua instalado, como reserva. A unidade entra por último ao instalar e
# sai primeiro ao remover: ela nunca aponta para um arquivo que não existe
instalar_arcade() {
    install -D -m 755 "$OBRA/arcade" "$PROGRAMAS/arcade"
    install -m 755 "$REPO/system/boot/abertura.sh" "$PROGRAMAS/abertura.sh"
    sync
    mkdir -p "$(dirname "$UNIDADE")"
    printf '%s\n' '[Service]' 'ExecStart=' "ExecStart=${PROGRAMAS#"$RAIZ"}/abertura.sh" >"$UNIDADE"
}
remover_arcade() {
    rm -f "$UNIDADE"
    sync
    rm -f "$PROGRAMAS/arcade" "$PROGRAMAS/abertura.sh"
    rmdir "$PROGRAMAS" "$(dirname "$UNIDADE")" 2>/dev/null || true # ficam, se houver algo do usuário
}

login_silencioso() {
    if [[ ! -e "$CASA/.hushlogin" ]]; then
        touch "$CASA/.hushlogin"
        [[ -n "$RAIZ" ]] || chown "$USUARIO:" "$CASA/.hushlogin"
    fi
    mkdir -p "$(dirname "$GETTY")"
    cat >"$GETTY" <<UNIT
[Service]
ExecStart=
ExecStart=-/sbin/agetty --skip-login --nonewline --noissue --autologin $USUARIO --noclear %I \$TERM
UNIT
    recarregar
}

recarregar() { [[ -n "$RAIZ" ]] || systemctl daemon-reload; }

# Troca a linha exata $1 por $2 no autostart.sh
trocar_menu() {
    local de para
    de="$(sed 's/[][\.*^$|]/\\&/g' <<<"$1")"
    para="$(sed 's/[\&|]/\\&/g' <<<"$2")"
    sed -i "s|^$de\$|$para|" "$AUTOSTART"
}

# Tira só as nossas linhas. Se houver linhas do usuário depois delas, deixa o
# [all]: sem ele, passariam a valer para a seção anterior (por exemplo, [cm5])
config_sem_bloco() {
    awk '
        { l = $0; sub(/\r$/, "", l) }
        l ~ /^# >>> CarvalhoOS/ { dentro = 1; next }
        l ~ /^# <<< CarvalhoOS/ { dentro = 0; next }
        dentro && l == "[all]" && !all++ { falta_all = 1; next }
        dentro && l == "disable_splash=1" && !splash++ { next }
        falta_all && l ~ /^[ \t]*[^# \t]/ { if (l !~ /^[ \t]*\[/) print "[all]"; falta_all = 0 }
        { print }' "$CONFIG"
}
config_com_bloco() { config_sem_bloco && printf '%s\n' "$BLOCO"; }

instalar() {
    guardar_estado
    instalar_video
    if [[ -n "$OBRA" ]]; then instalar_arcade; else remover_arcade; fi
    login_silencioso
    trocar_menu "$MENU_ORIGINAL" "$MENU_NOSSO"
    grep -qxF "$MENU_NOSSO" "$AUTOSTART" ||
        echo "AVISO: linha '$MENU_ORIGINAL' não encontrada em $AUTOSTART; os avisos do menu podem aparecer" >&2
    gravar "$CONFIG" . config_com_bloco
    # Por último: é o arquivo que pode impedir o Pi de iniciar
    gravar "$ESTADO/cmdline.mudando" '' printf '%s\n' "${MANTIDOS[*]} $NOSSOS"
    gravar_cmdline cat "$ESTADO/cmdline.mudando"
    mv "$ESTADO/cmdline.mudando" "$ESTADO/cmdline.mudou"
    sync
    limpar_temporarios
    echo "Pronto. Reinicie para ver o resultado: sudo reboot"
}

desfazer() {
    local item antes=() volta=()
    if [[ ! -e "$ESTADO/usuario" ]]; then
        descartar_registro
        echo "Não há instalação registrada; nada foi alterado."
        [[ " ${REMOVIDOS[*]} " != *" console=tty3 "* ]] ||
            echo "AVISO: $CMDLINE tem console=tty3, mas não há como saber se veio deste script" >&2
        return
    fi
    limpar_temporarios
    gravar "$CONFIG" '' config_sem_bloco
    if cmdline_nosso; then
        read -r -a antes <"$ESTADO/cmdline.removidos" || true
        separar_alheios
        for item in "${antes[@]}"; do
            [[ " ${ALHEIOS[*]} " == *" $item "* ]] || volta+=("$item")
        done
        if cmdline_sem_edicao; then
            gravar "$ESTADO/cmdline.voltando" '' cat "$ESTADO/cmdline.original"
        else
            # O que o usuário pôs depois fica no fim, porque no kernel vale o último
            volta=("${MANTIDOS[@]}" "${volta[@]}" "${ALHEIOS[@]}")
            gravar "$ESTADO/cmdline.voltando" '' printf '%s\n' "${volta[*]}"
        fi
        gravar "$ESTADO/cmdline.mudando" '' cat "$CMDLINE"
        rm -f "$ESTADO/cmdline.mudou"
        sync
        gravar_cmdline cat "$ESTADO/cmdline.voltando"
    fi
    if [[ -e "$ESTADO/cmdline.voltando" ]] && ! cmp -s "$ESTADO/cmdline.voltando" "$ESTADO/cmdline.original"; then
        echo "AVISO: $CMDLINE foi editado depois da instalação. As opções originais voltaram, mas a ordem pode ser outra: confira, principalmente a de console=" >&2
    fi
    # Apagado já aqui: repetir --desfazer não pode mexer de novo no cmdline.txt
    rm -f "$ESTADO/cmdline.mudou" "$ESTADO/cmdline.mudando" "$ESTADO/cmdline.voltando"
    rm -f "$ESTADO/cmdline.removidos"
    sync
    remover_arcade
    # Se o usuário escolheu outra abertura depois, a lista dele fica
    if lista_nossa; then
        # Um passo só: parar no meio não pode deixar uma lista vazia para trás
        if [[ -e "$ESTADO/splashscreen.list" || -n "$(lista_original)" ]]; then
            gravar "$LISTA" '' lista_original
        else
            rm -f "$LISTA"
        fi
    fi
    rm -f "$ESPERA" "$GETTY" "$VIDEO"
    [[ ! -e "$ESTADO/criou-hushlogin" ]] || [[ -s "$CASA/.hushlogin" ]] || rm -f "$CASA/.hushlogin"
    [[ ! -f "$AUTOSTART" ]] || trocar_menu "$MENU_NOSSO" "$MENU_ORIGINAL"
    if [[ -z "$RAIZ" && -e "$ESTADO/splash-desativado" ]]; then systemctl disable asplashscreen; fi
    recarregar
    descartar_registro
    echo "Boot original restaurado. Reinicie para aplicar."
}

# Tudo é conferido antes da primeira alteração
validar_boot "$@"
if registro_perdido; then
    erro "o registro da instalação ($ESTADO) se perdeu e não há como saber qual era o boot original. Nada foi alterado. Ver \"Registro perdido\" em docs/INSTALACAO.md"
fi
if cmdline_incerto; then
    erro "uma execução anterior parou no meio e $CMDLINE foi editado depois; não há como saber se ele já voltou ao original. Nada foi alterado. Ver \"Execução interrompida\" em docs/INSTALACAO.md"
fi
if [[ "${1:-}" != --desfazer ]]; then
    [[ -f "$RAIZ/opt/retropie/supplementary/splashscreen/asplashscreen.sh" ]] || erro "instale o RetroPie antes (módulo splashscreen ausente)"
    [[ -f "$AUTOSTART" ]] || erro "ative antes o início automático do menu (retropie_packages.sh autostart enable)"
    [[ -s "$REPO/assets/brand/boot-splash.mp4" ]] || erro "assets/brand/boot-splash.mp4 não encontrado"
    [[ "${1:-}" == --video ]] || compilar_arcade
fi

trap 'echo "Algo falhou no meio do caminho. Para voltar ao boot original: sudo bash scripts/instalar-boot.sh --desfazer" >&2' ERR
if [[ "${1:-}" == --desfazer ]]; then desfazer; else instalar; fi

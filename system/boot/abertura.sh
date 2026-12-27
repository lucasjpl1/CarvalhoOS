#!/bin/sh
# Instalado em /usr/local/lib/carvalhoos/ por scripts/instalar-boot.sh.
# O asplashscreen.service chama este arquivo no lugar do script do RetroPie: toca a
# abertura arcade e, se ela falhar, o vídeo do logo pelo próprio RetroPie.
ARCADE=/usr/local/lib/carvalhoos/arcade
RETROPIE=/opt/retropie/supplementary/splashscreen/asplashscreen.sh
CONFIG=/opt/retropie/configs/all/splashscreen.cfg
LISTA=/etc/splashscreen.list
PID=/dev/shm/rp-splashscreen.pid # o login espera este processo e depois o encerra

# Se o usuário escolheu outra abertura no menu do RetroPie, vale a escolha dele
nossa_abertura() (
    RANDOMIZE=disabled
    [ ! -r "$CONFIG" ] || . "$CONFIG"
    [ "$RANDOMIZE" = disabled ] && [ "$(grep -c . "$LISTA")" = 1 ] && grep -q '/carvalho-boot\.mp4$' "$LISTA"
)

if [ "$1" = --tocar ]; then
    arcade=
    trap '[ -z "$arcade" ] || { kill "$arcade"; wait "$arcade"; } 2>/dev/null; exit 0' TERM
    echo $$ >"$PID"
    "$ARCADE" &
    arcade=$!
    wait "$arcade" && exit 0
    arcade=
    echo "a abertura arcade falhou; tocando o vídeo" >&2
    "$RETROPIE"
    video="$(tr -d '[:space:]' <"$PID")"
    # Continua vivo até o vídeo acabar, porque o login pode já estar esperando este processo
    case "$video" in '' | "$$" | *[!0-9]*) ;; *) tail --pid="$video" -f /dev/null ;; esac
    exit 0
fi

if [ -x "$ARCADE" ] && nossa_abertura; then
    "$0" --tocar &
else
    exec "$RETROPIE"
fi

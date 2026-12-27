# Instalado em /etc/profile.d/ por scripts/instalar-boot.sh.
# O RetroPie (05-splash.sh) encerra o vídeo de abertura assim que o login
# automático acontece. Este arquivo roda antes e espera o vídeo terminar.
# Limite de 12 s para nunca travar o boot (o vídeo tem 10 s).
# É carregado pelo shell de login: não usar exit nem deixar variáveis.
if [ "$(tty)" = "/dev/tty1" ] && [ -e /dev/shm/rp-splashscreen.pid ]; then
    _carvalho_pid="$(tr -d '[:space:]' 2>/dev/null </dev/shm/rp-splashscreen.pid || true)"
    case "$_carvalho_pid" in
        '' | *[!0-9]*) _carvalho_pid="$(pgrep -o -x vlc || true)" ;;
    esac
    if [ -n "$_carvalho_pid" ]; then
        timeout 12 tail --pid="$_carvalho_pid" -f /dev/null >/dev/null 2>&1 || true
    fi
    unset _carvalho_pid
fi

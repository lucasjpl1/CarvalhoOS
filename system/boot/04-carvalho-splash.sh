# Instalado em /etc/profile.d/ por scripts/instalar-boot.sh.
# O RetroPie (05-splash.sh) encerra o vídeo de abertura assim que o login
# automático acontece. Este arquivo roda antes e espera o vídeo terminar.
# Limite de 12 s para nunca travar o boot (o vídeo tem 10 s).
if [ "$(tty)" = "/dev/tty1" ] && [ -z "$DISPLAY" ] && [ -s /dev/shm/rp-splashscreen.pid ]; then
    timeout 12 tail --pid="$(cat /dev/shm/rp-splashscreen.pid)" -f /dev/null >/dev/null 2>&1 || true
fi

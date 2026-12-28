# Instalado em /etc/profile.d/ por scripts/instalar-quiosque.sh.
# Roda antes do 10-retropie.sh e abre o menu no lugar dele. Se o menu
# fechar (F4 no teclado, falha), ele volta em 2 s, sem cair no terminal.
# Só vale na tela do console: SSH e os outros terminais seguem normais.
if [ "$(tty)" = "/dev/tty1" ] && [ -z "$DISPLAY" ] && [ "$(id -un)" = "@USUARIO@" ] \
    && [ -f /opt/retropie/configs/all/autostart.sh ]; then
    exec bash -c 'trap "" TSTP; trap : INT QUIT
        while :; do python3 /usr/local/lib/carvalhoos/jogos.py contar 2>/dev/null; bash /opt/retropie/configs/all/autostart.sh; sleep 2; done'
fi

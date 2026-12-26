#!/usr/bin/env bash
# Testa scripts/instalar-boot.sh em uma pasta temporária, sem Raspberry Pi:
#   bash tests/test-boot.sh
set -uo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
falhas=0
ok() { if "${@:2}"; then echo "ok    $1"; else echo "FALHA $1"; falhas=$((falhas + 1)); fi; }
nao() { ! "$@"; }
rodar() { SUDO_USER=pi CARVALHO_RAIZ="$R" bash "$REPO/scripts/instalar-boot.sh" "$@" >"$T/saida" 2>&1; }
preparar() { # $1 = pasta de boot
    R="$T/$RANDOM"; B="$R/$1"
    mkdir -p "$B" "$R/etc/profile.d" "$R/home/pi" "$R/opt/retropie/supplementary/splashscreen"
    touch "$R/opt/retropie/supplementary/splashscreen/asplashscreen.sh"
    echo "console=serial0,115200 console=tty1 root=PARTUUID=abcd1234-02 rootfstype=ext4 fsck.repair=yes rootwait cfg80211.ieee80211_regdom=BR" >"$B/cmdline.txt"
    printf 'dtparam=audio=on\n[cm5]\ndtoverlay=dwc2\n' >"$B/config.txt"
    echo /antigo.png >"$R/etc/splashscreen.list"
    cp "$B/cmdline.txt" "$T/cmd.orig"; cp "$B/config.txt" "$T/cfg.orig"
}
ESPERADO="console=serial0,115200 root=PARTUUID=abcd1234-02 rootfstype=ext4 fsck.repair=yes rootwait cfg80211.ieee80211_regdom=BR console=tty3 loglevel=3 quiet splash logo.nologo vt.global_cursor_default=0 plymouth.enable=0"

for pasta in boot/firmware boot; do
    preparar "$pasta"
    ok "$pasta: instala" rodar
    ok "$pasta: cmdline correto" test "$(cat "$B/cmdline.txt")" = "$ESPERADO"
    ok "$pasta: cmdline em uma linha" test "$(wc -l <"$B/cmdline.txt")" -eq 1
    ok "$pasta: disable_splash dentro de [all]" test "$(grep -B1 '^disable_splash=1' "$B/config.txt" | head -1)" = "[all]"
    ok "$pasta: config original preservado" grep -q '^dtoverlay=dwc2' "$B/config.txt"
    ok "$pasta: video na lista" test "$(cat "$R/etc/splashscreen.list")" = /home/pi/RetroPie/splashscreens/carvalho-boot.mp4
    ok "$pasta: video copiado" cmp -s "$REPO/assets/brand/boot-splash.mp4" "$R/home/pi/RetroPie/splashscreens/carvalho-boot.mp4"
    ok "$pasta: login automatico" grep -q -- '--autologin pi --noclear %I \$TERM' "$R/etc/systemd/system/getty@tty1.service.d/carvalho.conf"
    cp "$B/config.txt" "$T/cfg.1"
    ok "$pasta: instala de novo" rodar
    ok "$pasta: segunda vez nao muda nada" test "$(cat "$B/cmdline.txt")" = "$ESPERADO" -a -z "$(diff "$T/cfg.1" "$B/config.txt")"
    ok "$pasta: desfaz" rodar --desfazer
    ok "$pasta: cmdline restaurado" cmp -s "$T/cmd.orig" "$B/cmdline.txt"
    ok "$pasta: config restaurado" cmp -s "$T/cfg.orig" "$B/config.txt"
    ok "$pasta: lista restaurada" grep -qx /antigo.png "$R/etc/splashscreen.list"
    ok "$pasta: extras removidos" test ! -e "$R/etc/profile.d/04-carvalho-splash.sh" -a ! -e "$R/home/pi/.hushlogin"
done

preparar boot/firmware
echo "console=tty1 quiet" >"$B/cmdline.txt"
ok "sem root=: recusa" nao rodar
ok "sem root=: nao altera" test "$(cat "$B/cmdline.txt")" = "console=tty1 quiet"
preparar boot/firmware
rm -r "$R/opt/retropie"
ok "sem RetroPie: recusa" nao rodar
ok "sem RetroPie: nao altera" cmp -s "$T/cmd.orig" "$B/cmdline.txt"

echo
if [[ $falhas -eq 0 ]]; then echo "Todos os testes passaram"; else echo "$falhas falha(s)"; exit 1; fi

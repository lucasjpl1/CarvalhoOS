#!/usr/bin/env bash
# Boot limpo do CarvalhoOS: esconde os textos do Linux e toca o vídeo do logo.
# Rodar no Raspberry Pi, depois de instalar o RetroPie:
#   sudo bash scripts/instalar-boot.sh
#   sudo bash scripts/instalar-boot.sh --desfazer
# Pode ser executado mais de uma vez.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RAIZ="${CARVALHO_RAIZ:-}" # só para testes: usa uma pasta no lugar de /

erro() { echo "ERRO: $*" >&2; exit 1; }

if [[ -z "$RAIZ" && $EUID -ne 0 ]]; then erro "rode com sudo"; fi
USUARIO="${SUDO_USER:-}"
[[ -n "$USUARIO" && "$USUARIO" != root ]] || erro "rode com sudo a partir do usuário do console, não como root"
if [[ -n "$RAIZ" ]]; then CASA="$RAIZ/home/$USUARIO"; else CASA="$(getent passwd "$USUARIO" | cut -d: -f6)"; fi

# Bookworm em diante usa /boot/firmware; antes era /boot
BOOT="$RAIZ/boot/firmware"
[[ -f "$BOOT/cmdline.txt" ]] || BOOT="$RAIZ/boot"
CMDLINE="$BOOT/cmdline.txt"
CONFIG="$BOOT/config.txt"
LISTA="$RAIZ/etc/splashscreen.list"
ESPERA="$RAIZ/etc/profile.d/04-carvalho-splash.sh"
GETTY="$RAIZ/etc/systemd/system/getty@tty1.service.d/carvalho.conf"

recarregar() { [[ -n "$RAIZ" ]] || systemctl daemon-reload; }

desfazer() {
    local f
    for f in "$CMDLINE" "$CONFIG" "$LISTA"; do
        if [[ -f "$f.carvalho.bak" ]]; then
            cp "$f.carvalho.bak" "$f.novo"
            mv "$f.novo" "$f"
            rm "$f.carvalho.bak"
            echo "restaurado: $f"
        fi
    done
    rm -f "$ESPERA" "$GETTY" "$CASA/.hushlogin"
    recarregar
    echo "Boot original restaurado. Reinicie para aplicar."
}

# Guarda o original uma única vez, para --desfazer sempre voltar a ele
guardar() { [[ -f "$1.carvalho.bak" ]] || cp "$1" "$1.carvalho.bak"; }

ajustar_cmdline() {
    local item novo=()
    for item in $(tr -d '\r' <"$CMDLINE"); do
        case "$item" in
            console=tty[0-9]* | loglevel=* | quiet | splash | logo.nologo | vt.global_cursor_default=* | plymouth.enable=*) ;;
            *) novo+=("$item") ;;
        esac
    done
    # Um cmdline.txt sem root= impede o Pi de iniciar
    [[ " ${novo[*]} " == *" root="* ]] || erro "$CMDLINE não tem root=; nada foi alterado"
    novo+=(console=tty3 loglevel=3 quiet splash logo.nologo vt.global_cursor_default=0 plymouth.enable=0)
    guardar "$CMDLINE"
    echo "${novo[*]}" >"$CMDLINE.novo"
    mv "$CMDLINE.novo" "$CMDLINE"
}

ajustar_config() {
    guardar "$CONFIG"
    # [all] garante que a opção valha mesmo se o arquivo terminar em outra seção
    sed -e '/^# >>> CarvalhoOS/,/^# <<< CarvalhoOS/d' -e '/^[[:space:]]*disable_splash=/d' "$CONFIG" >"$CONFIG.novo"
    printf '# >>> CarvalhoOS\n[all]\ndisable_splash=1\n# <<< CarvalhoOS\n' >>"$CONFIG.novo"
    mv "$CONFIG.novo" "$CONFIG"
}

instalar_video() {
    local pasta="$CASA/RetroPie/splashscreens"
    mkdir -p "$pasta"
    cp "$REPO/assets/brand/boot-splash.mp4" "$pasta/carvalho-boot.mp4"
    [[ -n "$RAIZ" ]] || chown "$USUARIO:" "$pasta" "$pasta/carvalho-boot.mp4"
    [[ ! -f "$LISTA" ]] || guardar "$LISTA"
    echo "${pasta#"$RAIZ"}/carvalho-boot.mp4" >"$LISTA"
    install -D -m 644 "$REPO/system/boot/04-carvalho-splash.sh" "$ESPERA"
    [[ -n "$RAIZ" ]] || systemctl enable asplashscreen
}

login_silencioso() {
    touch "$CASA/.hushlogin"
    [[ -n "$RAIZ" ]] || chown "$USUARIO:" "$CASA/.hushlogin"
    mkdir -p "$(dirname "$GETTY")"
    cat >"$GETTY" <<UNIT
[Service]
ExecStart=
ExecStart=-/sbin/agetty --skip-login --nonewline --noissue --autologin $USUARIO --noclear %I \$TERM
UNIT
}

case "${1:-}" in
    --desfazer) desfazer; exit 0 ;;
    "") ;;
    *) erro "opção desconhecida: $1" ;;
esac

[[ -f "$CMDLINE" && -f "$CONFIG" ]] || erro "cmdline.txt ou config.txt não encontrado em $BOOT"
[[ -f "$RAIZ/opt/retropie/supplementary/splashscreen/asplashscreen.sh" ]] || erro "instale o RetroPie antes (módulo splashscreen ausente)"
[[ -s "$REPO/assets/brand/boot-splash.mp4" ]] || erro "assets/brand/boot-splash.mp4 não encontrado"

ajustar_cmdline
ajustar_config
instalar_video
login_silencioso
recarregar
echo "Pronto. Reinicie para ver o resultado: sudo reboot"

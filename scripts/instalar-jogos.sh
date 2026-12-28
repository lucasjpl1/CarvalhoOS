#!/usr/bin/env bash
# Instala os jogos livres do CarvalhoOS e, com --consoles, os emuladores do catálogo.
# Rodar no Raspberry Pi, depois de instalar o RetroPie:
#   sudo bash scripts/instalar-jogos.sh               (jogos livres)
#   sudo bash scripts/instalar-jogos.sh --consoles    (e os emuladores de config/catalogo.txt)
# Pode ser executado mais de uma vez: o que já está instalado é pulado.
set -Eeuo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RAIZ="${CARVALHO_RAIZ:-}" # só para testes: usa uma pasta no lugar de /

erro() { echo "ERRO: $*" >&2; exit 1; }

case "${1:-}" in
    "" | --consoles) ;;
    *) erro "opção desconhecida: $1" ;;
esac
if [[ -z "$RAIZ" && $EUID -ne 0 ]]; then erro "rode com sudo"; fi
USUARIO="${SUDO_USER:-}"
[[ -n "$USUARIO" && "$USUARIO" != root ]] || erro "rode com sudo a partir do usuário do console, não como root"
if [[ -n "$RAIZ" ]]; then CASA="$RAIZ/home/$USUARIO"; else CASA="$(getent passwd "$USUARIO" | cut -d: -f6 || true)"; fi
SETUP="$CASA/RetroPie-Setup"
ROMS="$CASA/RetroPie/roms"
RETROPIE="$RAIZ/opt/retropie"
[[ -f "$SETUP/retropie_packages.sh" ]] || erro "RetroPie-Setup não encontrado em $SETUP"
[[ -d "$ROMS" ]] || erro "pasta de jogos não encontrada em $ROMS"

# PASTA ARQUIVO SHA256 ENDEREÇO: só jogos com licença que permite uso em comércio
LIVRES="
gb|Libbet and the Magic Floor.gb|3607412031c8287cf878299ce96e581e85b852dde703806343b95576fa3ff1a9|https://github.com/pinobatch/libbet/releases/download/v0.08/libbet.gb
gbc|uCity.gbc|9422ee2ca7b7ea1d46b58b2a429fff3f354dfd3e732dee1e7ae6220f148ce6e0|https://github.com/AntonioND/ucity/releases/download/v1.3/ucity.gbc
nes|Concentration Room.nes|2ce17df1ad66a8a0533c0a8739f5b5ebe275c264924bbe350c42c5ac0394f20e|https://github.com/pinobatch/croom-nes/releases/download/v0.02a/croom.nes
nes|Thwaite.nes|a2df24d9c9f72e56c2fdc4c703becc47a5700ad0158da8208247635ebeb3779c|https://github.com/pinobatch/thwaite-nes/releases/download/v0.04/thwaite.nes
"
# Emuladores e jogos para Linux de que os jogos livres precisam
MODULOS=(runcommand retroarch lr-gambatte lr-fceumm lr-2048 supertux supertuxkart)
# Os outros consoles do catálogo. Os três últimos não vêm na instalação básica do RetroPie
CONSOLES=(lr-fbneo lr-snes9x lr-genesis-plus-gx lr-picodrive lr-pcsx-rearmed lr-mupen64plus-next
    lr-stella2014 lr-mgba lr-beetle-pce-fast lr-beetle-ngp lr-mame2003-plus lr-flycast ppsspp)

FALHAS=()
instalado() { compgen -G "$RETROPIE/*/$1" >/dev/null; }
# Uma instalação interrompida pode deixar o programa copiado, mas sem configuração
configurado() {
    case "$1" in
        retroarch) [[ -f "$RETROPIE/configs/all/retroarch.cfg" ]] ;;
        lr-*) grep -rqs --include=emulators.cfg "/$1/" "$RETROPIE/configs" ;;
    esac
}
instalar_modulo() {
    if instalado "$1"; then
        if configurado "$1"; then echo "já instalado: $1"; return; fi
        echo "terminando de configurar: $1"
        (cd "$SETUP" && ./retropie_packages.sh "$1" configure) </dev/null || true
        configurado "$1" || FALHAS+=("$1")
        return
    fi
    echo "instalando: $1"
    # Um emulador que falha não impede os outros. A saída do RetroPie nem sempre
    # denuncia a falha, por isso a pasta é conferida
    (cd "$SETUP" && ./retropie_packages.sh "$1") </dev/null || true
    instalado "$1" || FALHAS+=("$1")
}

# O arquivo só entra na pasta se for exatamente o conferido por nós
baixar() {
    local destino="$ROMS/$1/$2" soma="$3" novo
    if [[ -e "$destino" ]]; then
        if [[ "$(sha256sum <"$destino")" == "$soma "* ]]; then echo "já instalado: $2"; return; fi
        echo "AVISO: $destino já existe e é outro arquivo; foi mantido" >&2
        return
    fi
    [[ -d "$ROMS/$1" ]] || { mkdir "$ROMS/$1"; [[ -n "$RAIZ" ]] || chown "$USUARIO:" "$ROMS/$1"; }
    novo="$(mktemp "$ROMS/$1/.baixando.XXXXXXXX")"
    if curl -fsSL --retry 3 -o "$novo" "$4" && [[ "$(sha256sum <"$novo")" == "$soma "* ]]; then
        chmod 644 "$novo"
        [[ -n "$RAIZ" ]] || chown "$USUARIO:" "$novo"
        mv "$novo" "$destino"
        echo "instalado: $2"
    else
        rm -f "$novo"
        FALHAS+=("$2")
    fi
}

mkdir -p "$SETUP/ext/carvalhoos/scriptmodules"
cp -r "$REPO/system/retropie/." "$SETUP/ext/carvalhoos/scriptmodules/"
[[ -n "$RAIZ" ]] || chown -R "$USUARIO:" "$SETUP/ext/carvalhoos"

# O SuperTuxKart usa uns 400 MB só na tela inicial: com 1 GB de RAM ele pode travar o console
MEM="$(awk '/^MemTotal:/{print $2}' "$RAIZ/proc/meminfo" 2>/dev/null || true)"
if [[ -n "$MEM" && "$MEM" -lt 1800000 ]] && ! instalado supertuxkart; then
    echo "pulado: supertuxkart (precisa de 2 GB de RAM)"
    MODULOS=("${MODULOS[@]/supertuxkart/}")
fi
for modulo in "${MODULOS[@]}"; do [[ -z "$modulo" ]] || instalar_modulo "$modulo"; done
if [[ "${1:-}" == --consoles ]]; then
    for modulo in "${CONSOLES[@]}"; do instalar_modulo "$modulo"; done
fi
while IFS='|' read -r pasta arquivo soma endereco; do
    [[ -z "$pasta" ]] || baixar "$pasta" "$arquivo" "$soma" "$endereco"
done <<<"$LIVRES"

# Sem emulador padrão, o RetroPie abre uma tela técnica na primeira partida.
# Escolhas já feitas são mantidas
padrao() {
    local cfg="$RETROPIE/configs/$1/emulators.cfg"
    if [[ ! -f "$cfg" ]] || ! grep -q "^$2 = " "$cfg" || grep -qE '^default = "[^"]+"' "$cfg"; then return; fi
    sed -i -e '/^default = /d' -e "/^$2 = /a default = \"$2\"" "$cfg"
    echo "emulador padrão de $1: $2"
}
padrao arcade lr-fbneo
padrao psp ppsspp
padrao sega32x lr-picodrive

# CPU no máximo só durante o jogo: o RetroPie devolve o ajuste anterior ao sair
if [[ -f "$RETROPIE/configs/all/runcommand.cfg" ]]; then
    sed -i 's/^governor = ""$/governor = "performance"/' "$RETROPIE/configs/all/runcommand.cfg"
fi

# Lista geral: um item "all games" no menu, junto dos consoles. O arquivo só existe
# depois que alguém muda uma opção no menu; escolhas já feitas são mantidas
MENU="$RETROPIE/configs/all/emulationstation"
if [[ -d "$MENU" ]] && ! grep -qs 'name="CollectionSystemsAuto" value="[^"]' "$MENU/es_settings.cfg"; then
    [[ -f "$MENU/es_settings.cfg" ]] || echo '<?xml version="1.0"?>' >"$MENU/es_settings.cfg"
    sed -i '/name="CollectionSystemsAuto"/d' "$MENU/es_settings.cfg"
    echo '<string name="CollectionSystemsAuto" value="all" />' >>"$MENU/es_settings.cfg"
    [[ -n "$RAIZ" ]] || chown "$USUARIO:" "$MENU/es_settings.cfg"
fi

[[ ${#FALHAS[@]} -eq 0 ]] || erro "não foi possível instalar: ${FALHAS[*]}. O resto foi instalado; rode de novo para tentar outra vez"
echo "Pronto. Reinicie o menu para os jogos aparecerem."

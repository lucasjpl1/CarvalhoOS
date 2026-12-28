#!/usr/bin/env bash
# Coloca o visual da Barbearia Carvalho no menu do RetroPie.
#   sudo bash scripts/instalar-tema.sh
#   sudo bash scripts/instalar-tema.sh --desfazer    (volta ao tema que estava antes)
# Reinicie o menu depois. Pode ser executado mais de uma vez.
set -Eeuo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RAIZ="${CARVALHO_RAIZ:-}" # só para testes: usa uma pasta no lugar de /

erro() { echo "ERRO: $*" >&2; exit 1; }

case "${1:-}" in
    "" | --desfazer) ;;
    *) erro "opção desconhecida: $1" ;;
esac
if [[ -z "$RAIZ" && $EUID -ne 0 ]]; then erro "rode com sudo"; fi
USUARIO="${SUDO_USER:-}"
[[ -n "$USUARIO" && "$USUARIO" != root ]] || erro "rode com sudo a partir do usuário do console, não como root"
MENU="$RAIZ/opt/retropie/configs/all/emulationstation"
[[ -d "$MENU" ]] || erro "menu do RetroPie não encontrado em $MENU"
AJUSTES="$MENU/es_settings.cfg"
ANTES="$MENU/carvalho/tema-anterior" # nome do tema de antes; vazio = o padrão do menu
TEMA="$MENU/themes/carvalho"

if [[ -n "$RAIZ" ]]; then CASA="$RAIZ/home/$USUARIO"; else CASA="$(getent passwd "$USUARIO" | cut -d: -f6 || true)"; fi

tema_atual() { [[ ! -f "$AJUSTES" ]] || sed -n 's/.*name="ThemeSet" value="\([^"]*\)".*/\1/p' "$AJUSTES" | tail -1; }
usar_tema() { # vazio = tira a escolha
    [[ -f "$AJUSTES" ]] || echo '<?xml version="1.0"?>' >"$AJUSTES"
    sed -i '/name="ThemeSet"/d' "$AJUSTES"
    [[ -z "$1" ]] || echo "<string name=\"ThemeSet\" value=\"$1\" />" >>"$AJUSTES"
}

if [[ "${1:-}" == --desfazer ]]; then
    # Se outro tema foi escolhido depois, a escolha fica
    if [[ "$(tema_atual)" == carvalho ]]; then usar_tema "$(cat "$ANTES" 2>/dev/null || true)"; fi
    rm -rf "$TEMA"
    rm -f "$ANTES"
    # O pendrive usa o mesmo programa
    [[ -f "$RAIZ/usr/local/lib/carvalhoos/pendrive.sh" ]] || rm -f "$RAIZ/usr/local/lib/carvalhoos/jogos.py"
    echo "Tema da Carvalho removido. As fichas dos jogos foram mantidas. Reinicie o menu."
    exit
fi

mkdir -p "$MENU/carvalho/telas" "$MENU/themes"
rm -rf "$TEMA"
cp -r "$REPO/system/tema/carvalho" "$TEMA"
cp "$REPO/assets/brand/logo-carvalho.png" "$TEMA/arte/"
cp "$REPO"/system/fichas/telas/*.png "$MENU/carvalho/telas/"

atual="$(tema_atual)"
if [[ "$atual" != carvalho ]]; then
    printf '%s' "$atual" >"$ANTES"
    usar_tema carvalho
fi

# Ficha dos jogos livres (nome, imagem e texto). Uma lista que já existe é mantida
for ficha in "$REPO"/system/fichas/*.xml; do
    console="$(basename "$ficha" .xml)"
    if [[ -e "$CASA/RetroPie/roms/$console/gamelist.xml" || -e "$MENU/gamelists/$console/gamelist.xml" ]]; then continue; fi
    mkdir -p "$MENU/gamelists/$console"
    cp "$ficha" "$MENU/gamelists/$console/gamelist.xml"
done
# Números de jogos nos cards. O console refaz a conta sempre que liga
mkdir -p "$RAIZ/usr/local/lib/carvalhoos"
cp "$REPO/system/jogos/jogos.py" "$RAIZ/usr/local/lib/carvalhoos/"
HOME="$CASA" python3 "$RAIZ/usr/local/lib/carvalhoos/jogos.py" contar
[[ -n "$RAIZ" ]] || chown -R "$USUARIO:" "$MENU/carvalho" "$MENU/themes" "$MENU/gamelists" "$AJUSTES"
echo "Tema instalado. Reinicie o menu para ver."

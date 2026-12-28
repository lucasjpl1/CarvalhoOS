#!/usr/bin/env bash
# Testa scripts/instalar-tema.sh em uma pasta falsa e confere os arquivos do tema. Não precisa de RetroPie.
#   bash tests/test-tema.sh
set -u
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"; RUIM=0
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
M="$T/opt/retropie/configs/all/emulationstation"; A="$M/es_settings.cfg"
ok() { if eval "$2"; then echo "ok    $1"; else echo "FALHA $1"; RUIM=1; fi; }
roda() { CARVALHO_RAIZ="$T" SUDO_USER=ze bash "$REPO/scripts/instalar-tema.sh" "$@" >/dev/null 2>&1; }
tema() { sed -n 's/.*"ThemeSet" value="\(.*\)" .*/\1/p' "$A"; }

roda; ok "sem o menu do RetroPie é erro" '[[ $? -ne 0 ]]'
mkdir -p "$M/themes/meu" "$T/home/ze/RetroPie/roms/nes"; echo minha >"$T/home/ze/RetroPie/roms/nes/gamelist.xml"

roda; roda
ok "tema escolhido uma vez só, com o arquivo criado do zero" '[[ "$(tema)" == carvalho && "$(head -1 "$A")" == "<?xml"* ]]'
ok "logo e telas copiados" '[[ -s "$M/themes/carvalho/arte/logo-carvalho.png" && -s "$M/carvalho/telas/2048.png" ]]'
ok "ficha criada onde não havia" '[[ -s "$M/gamelists/gb/gamelist.xml" ]]'
ok "lista de jogos do usuário mantida" '[[ ! -e "$M/gamelists/nes" && "$(cat "$T/home/ze/RetroPie/roms/nes/gamelist.xml")" == minha ]]'
roda --desfazer
ok "desfazer volta ao tema padrão" '[[ -z "$(tema)" && ! -e "$M/themes/carvalho" && -d "$M/themes/meu" ]]'

printf '<?xml version="1.0"?>\n<string name="ThemeSet" value="meu" />\n<bool name="Outra" value="true" />\n' >"$A"
roda; roda --desfazer
ok "desfazer volta ao tema que o usuário usava" '[[ "$(tema)" == meu ]] && grep -q Outra "$A"'
roda; sed -i 's/"carvalho"/"outro"/' "$A"; roda --desfazer
ok "tema trocado depois pelo usuário é mantido" '[[ "$(tema)" == outro ]]'
roda --errado; ok "opção errada recusada" '[[ $? -ne 0 ]]'

ok "tamanho do card em fração da tela" 'grep -qE "<logoSize>0\.[0-9]+ 0\.[0-9]+</logoSize>" "$REPO/system/tema/carvalho/theme.xml"'

# Todo arquivo citado precisa existir, senão o menu mostra um buraco
falta=""
while read -r p; do [[ "$p" == ./arte/logo-carvalho.png || -e "$REPO/system/tema/carvalho/$p" ]] || falta+=" $p"; done \
    < <(grep -oE '\./(arte|fontes)/[A-Za-z0-9.-]+' "$REPO/system/tema/carvalho/theme.xml" | sort -u)
while read -r p; do [[ -e "$REPO/system/fichas/telas/$p" ]] || falta+=" $p"; done \
    < <(sed -n 's|.*telas/\(.*\)</image>|\1|p' "$REPO"/system/fichas/*.xml)
# O menu apaga da memória o que não cabe: nada do tamanho da tela, e telas de jogo até 704x528
grande="$(cd "$REPO" && for f in system/fichas/telas/*.png system/tema/carvalho/arte/*.png; do
    read -r w h < <(od -An -tu1 -j16 -N8 "$f" | awk "{print \$3*256+\$4, \$7*256+\$8}")
    ((w * h <= 704 * 528)) || echo " $f"; done; grep -l "height=\"1080\"" system/tema/carvalho/arte/*.svg)"
ok "imagens leves$grande" '[[ -z "$grande" ]]'
ok "título não é reescrito pelo menu" '[[ -z "$(grep -L "name=\"titulo\" extra" "$REPO"/system/tema/carvalho/*/theme.xml)" ]]'
ok "nenhum arquivo citado está faltando$falta" '[[ -z "$falta" ]]'
exit "$RUIM"

#!/usr/bin/env bash
# Compara os jogos que estão no console com config/catalogo.txt. Só lê, não altera nada.
#   bash scripts/conferir-jogos.sh                 (resumo por console)
#   bash scripts/conferir-jogos.sh --faltando      (e a lista do que falta)
set -euo pipefail
export LC_ALL=C

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ROMS="${ROMS:-$HOME/RetroPie/roms}"
FALTANDO=0
case "${1:-}" in
    "") ;;
    --faltando) FALTANDO=1 ;;
    *) echo "ERRO: opção desconhecida: $1" >&2; exit 1 ;;
esac
[[ -d "$ROMS" ]] || { echo "ERRO: pasta de jogos não encontrada: $ROMS" >&2; exit 1; }

# Os arquivos entram como PASTA/NOME; saves, capas e discos soltos (.bin ao lado de um .cue) não atrapalham
{
    find -L "$ROMS" -mindepth 2 -maxdepth 3 -type f ! -name '.*' | sed "s|^${ROMS//|/\\|}/||"
    echo "===="
    cat "$REPO/config/catalogo.txt"
} | awk -v faltando="$FALTANDO" '
    # "Legend of Zelda, The - X (USA) [!].zip" e "The Legend of Zelda: X" viram a mesma coisa
    function norma(s) {
        s = tolower(s)
        gsub(/\([^)]*\)|\[[^]]*\]/, "", s)
        if (s ~ /, the( |$)/) sub(/, the/, "", s)
        sub(/^the /, "", s)
        gsub(/&/, " and ", s); gsub(/\047n\047?|n\047/, " n ", s)
        gsub(/[\047.!]/, "", s)
        gsub(/[^a-z0-9$]+/, " ", s)
        gsub(/^ +| +$/, "", s)
        return s
    }
    function fechar(   i) {
        if (nome == "") return
        printf "%-14s %3d de %3d\n", nome, achados, total
        if (faltando) for (i = 1; i <= nf; i++) print "    falta: " falta[i]
        tachados += achados; ttotal += total
        nome = ""
    }
    { sub(/\r$/, "") }
    $0 == "====" { catalogo = 1; next }
    !catalogo {
        pasta = $0; sub(/\/.*/, "", pasta)
        arq = $0; sub(/.*\//, "", arq)
        if (arq !~ /\./ || tolower(arq) ~ /\.(srm|state[0-9]*|auto|sav|txt|xml|png|jpg|mp4|cfg|nvmem|hi|dat|part)$/) next
        sub(/\.[^.]*$/, "", arq)
        tem[pasta, "=" tolower(arq)] = 1
        tem[pasta, norma(arq)] = 1
        next
    }
    /^#/ || /^[ \t]*$/ { next }
    /^\[/ { fechar(); gsub(/[][]/, ""); np = split($0, pastas, " "); nome = pastas[1]; achados = total = nf = 0; next }
    {
        jogo = $0; arcade = ""
        if (match(jogo, / = [a-z0-9]+$/)) { arcade = substr(jogo, RSTART + 3); jogo = substr(jogo, 1, RSTART - 1) }
        n = split(jogo, nomes, / \| /); ok = 0; total++
        for (p = 1; p <= np; p++) {
            if (arcade != "" && ((pastas[p], "=" arcade) in tem)) ok = 1
            for (i = 1; i <= n && arcade == ""; i++) if ((pastas[p], norma(nomes[i])) in tem) ok = 1
        }
        if (ok) achados++; else falta[++nf] = nomes[1] (arcade != "" ? " (" arcade ".zip)" : "")
    }
    END { fechar(); printf "%-14s %3d de %3d\n", "TOTAL", tachados, ttotal }'

#!/usr/bin/env bash
# Compara o vídeo do boot, a abertura arcade em MP4 e a mesma abertura em C++.
#   sudo ./comparar.sh [REPETICOES]     (cerca de 45 s por repetição)
# Usa a tela inteira: rode por SSH, com o menu fechado. Não altera o boot.
# PLAYER é o comando que toca vídeo; o arquivo entra no fim.
set -u
cd "$(dirname "$0")" || exit 1
[[ $EUID -eq 0 ]] || { echo "rode com sudo" >&2; exit 1; }
[[ -x arcade && -x medir ]] || { echo "compile antes: ver README.md" >&2; exit 1; }
BLENDER="${BLENDER:-../../../assets/brand/boot-splash.mp4}"
PLAYER="${PLAYER:-mpv --no-config --vo=drm --no-audio --no-input-terminal}"
NOME="${NOME:-${PLAYER%% *}}" # nome do processo que desenha na tela
command -v "${PLAYER%% *}" >/dev/null || { echo "${PLAYER%% *} não encontrado; defina PLAYER" >&2; exit 1; }
[[ -f "$BLENDER" ]] || { echo "$BLENDER não encontrado; defina BLENDER" >&2; exit 1; }
read -r -a tocar <<<"$PLAYER"
[[ "$NOME" != mpv ]] || tocar+=('--term-status-msg=PERDIDOS:${frame-drop-count}/${decoder-frame-drop-count}')
falhou=0
erros="$(mktemp)"
trap 'rm -f "$erros"; systemctl start getty@tty1' EXIT
systemctl stop getty@tty1
sleep 1
for r in $(seq "${1:-3}"); do
    for caso in video_blender arcade_mp4 arcade_cpp30 arcade_cpp60; do
        sync; echo 3 >/proc/sys/vm/drop_caches; sleep 0.5 # cache frio, como no boot
        case $caso in
            video_blender) set -- "$NOME" "${tocar[@]}" "$BLENDER" ;;
            arcade_mp4) set -- "$NOME" "${tocar[@]}" arcade.mp4 ;;
            arcade_cpp30) set -- arcade ./arcade --fps 30 ;;
            arcade_cpp60) set -- arcade ./arcade --fps 60 ;;
        esac
        linha="$(./medir "$@" 2>"$erros" | tail -1 | sed 's/.*1a_/1a_/')"
        if [[ "$linha" == *1a_imagem=-1* || "$linha" != *saida=0 ]]; then
            echo "$caso r$r INVÁLIDO: $linha"
            grep -a . "$erros" | head -3
            falhou=1
            continue
        fi
        echo "$caso r$r $linha | $(tr '\r' '\n' <"$erros" | grep -aoE 'PERDIDOS:[0-9/]+|quadros=.*' | tail -1)"
    done
done
exit $falhou

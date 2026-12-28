#!/usr/bin/env bash
# Módulo do RetroPie-Setup para o 2048. Instalado em ext/carvalhoos por scripts/instalar-jogos.sh.

rp_module_id="lr-2048"
rp_module_desc="2048 - quebra-cabeça de números"
rp_module_help="Aparece em Ports. Não precisa de ROM."
rp_module_licence="Unlicense https://raw.githubusercontent.com/libretro/libretro-2048/master/COPYING"
rp_module_repo="git https://github.com/libretro/libretro-2048.git master 39333f7b13dc4daea7c151d9c38d22b961246343"
rp_module_section="exp"

function sources_lr-2048() {
    gitPullOrClone
}

function build_lr-2048() {
    make -f Makefile.libretro clean
    make -f Makefile.libretro
    md_ret_require="$md_build/2048_libretro.so"
}

function install_lr-2048() {
    md_ret_files=(
        '2048_libretro.so'
        'COPYING'
    )
}

function configure_lr-2048() {
    setConfigRoot "ports"

    addPort "$md_id" "2048" "2048" "$md_inst/2048_libretro.so"

    defaultRAConfig "2048"
}

#!/usr/bin/env bash
# Módulo do RetroPie-Setup para o SuperTuxKart. Instalado em ext/carvalhoos por scripts/instalar-jogos.sh.

rp_module_id="supertuxkart"
rp_module_desc="SuperTuxKart - corrida de kart"
rp_module_licence="GPL3 https://raw.githubusercontent.com/supertuxkart/stk-code/master/COPYING"
rp_module_section="exp"
rp_module_flags="!mali"

function install_bin_supertuxkart() {
    aptInstall supertuxkart
}

function remove_supertuxkart() {
    aptRemove supertuxkart supertuxkart-data
}

function configure_supertuxkart() {
    addPort "$md_id" "supertuxkart" "SuperTuxKart" "supertuxkart --fullscreen"
}

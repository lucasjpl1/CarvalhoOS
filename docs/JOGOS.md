# Jogos

> **Status:** em teste em máquina virtual. **Ainda não validado em um Raspberry Pi real**: o desempenho de cada console só pode ser medido no aparelho.

O RetroPie fornece o menu e os emuladores. Este repositório acrescenta um instalador de jogos livres, a lista de jogos desejados e um conferidor. **Nenhum jogo comercial ou BIOS acompanha o CarvalhoOS.**

## Instalar
O [instalar-tudo.sh](GUIA.md) já faz esta parte. Para repetir só ela:

```bash
sudo bash ~/CarvalhoOS/scripts/instalar-jogos.sh --consoles
sudo reboot
```

Sem o `--consoles`, instala só os jogos livres e o que eles precisam. O script pode ser repetido: pula o que já está instalado e mantém as suas escolhas. Ele também:

* define o emulador padrão de fliperama, PSP e 32X, que o RetroPie deixa sem escolha e por isso perguntaria na primeira partida;
* põe a CPU em desempenho máximo durante o jogo, se você não tiver escolhido outro ajuste;
* liga a lista geral no menu, com os jogos de todos os consoles juntos.

## Telas de seleção
O menu do RetroPie abre nos consoles. Ao entrar em um, aparecem só os jogos dele. O item **Todos os Jogos** é a lista geral. Console sem jogo não aparece.

O visual da Barbearia é instalado à parte: veja [Tema do menu](TEMA.md).

O SuperTuxKart só é instalado com 2 GB de RAM ou mais. Na primeira vez, ele pergunta sobre acesso à internet e cria um jogador. Abra-o uma vez antes de liberar o console ao público.

## Jogos livres
A licença destes não proíbe o uso em um comércio.

| Jogo | Aparece em | Licença |
|---|---|---|
| [Libbet and the Magic Floor](https://github.com/pinobatch/libbet) | Game Boy | Zlib |
| [µCity](https://github.com/AntonioND/ucity) | Game Boy Color | GPL-3.0 |
| [Concentration Room](https://github.com/pinobatch/croom-nes), 1-2P | NES | GPL-3.0 |
| [Thwaite](https://github.com/pinobatch/thwaite-nes) | NES | GPL-3.0 |
| [2048](https://github.com/libretro/libretro-2048) | Ports | Unlicense |
| [SuperTux](https://github.com/SuperTux/supertux) | Ports | GPL-3.0 e CC BY-SA |
| [SuperTuxKart](https://github.com/supertuxkart/stk-code) | Ports | GPL-3.0 e licenças livres nas artes |

O Thwaite usa efeitos que piscam, e o autor alerta para epilepsia fotossensível. Para uma sala de espera, considere apagar `~/RetroPie/roms/nes/Thwaite.nes`; ele volta se o instalador for repetido.

O [Tobu Tobu Girl](https://tangramgames.itch.io/tobutobugirl) também é livre (MIT e CC BY 4.0), mas o autor só o distribui pela página dele. Baixe por lá e copie para `~/RetroPie/roms/gb`.

## Colocar os seus jogos e BIOS
Pelo pendrive: veja o [Guia](GUIA.md#4-colocar-jogos-e-bios).

## Catálogo
A lista de desejos fica em [`config/catalogo.txt`](../config/catalogo.txt). Para saber o que já está no console:

```bash
bash ~/CarvalhoOS/scripts/conferir-jogos.sh
bash ~/CarvalhoOS/scripts/conferir-jogos.sh --faltando
```

A comparação é pelo nome do arquivo. Ela não verifica se o jogo funciona.

| Console | Pasta em `~/RetroPie/roms` | Emulador | BIOS em `~/RetroPie/BIOS` |
|---|---|---|---|
| Fliperama e Neo Geo | `arcade` | lr-fbneo | `neogeo.zip`, na própria pasta `arcade` |
| SNES | `snes` | lr-snes9x | |
| Mega Drive | `megadrive` | lr-genesis-plus-gx | |
| Sega CD | `segacd` | lr-genesis-plus-gx | `bios_CD_U.bin`, `bios_CD_E.bin`, `bios_CD_J.bin` |
| 32X | `sega32x` | lr-picodrive | |
| Master System | `mastersystem` | lr-genesis-plus-gx | |
| Game Gear | `gamegear` | lr-genesis-plus-gx | |
| PC Engine | `pcengine` | lr-beetle-pce-fast | `syscard3.pce`, só para CD |
| PlayStation | `psx` | lr-pcsx-rearmed | `SCPH1001.BIN` |
| Nintendo 64 | `n64` | lr-mupen64plus-next | |
| Atari 2600 | `atari2600` | lr-stella2014 | |
| NES | `nes` | lr-fceumm | |
| Game Boy e Color | `gb`, `gbc` | lr-gambatte | |
| Game Boy Advance | `gba` | lr-mgba | `gba_bios.bin`, recomendada |
| Neo Geo Pocket | `ngp`, `ngpc` | lr-beetle-ngp | |
| Dreamcast | `dreamcast` | lr-flycast | `dc/dc_boot.bin`, `dc/dc_flash.bin` |
| PSP | `psp` | ppsspp | |

**Fliperama:** o `.zip` precisa ser da versão que o emulador espera, e o nome do arquivo não pode mudar. Se um jogo não abrir no lr-fbneo, ele pode funcionar no lr-mame2003-plus.

**Direitos:** ter o cartucho ou o disco não garante o direito de oferecer o jogo ao público em um comércio. Confirme antes de usar jogos comerciais na barbearia.

## Conferir no Pi
- [ ] Cada jogo livre abre, responde ao controle e volta ao menu.
- [ ] 60 FPS estáveis em 8 e 16 bits, fliperama e PS1, sem falhas no som.
- [ ] N64, Dreamcast e PSP testados jogo a jogo. Os que travarem saem do catálogo.
- [ ] Temperatura abaixo de 80 °C depois de 30 minutos de jogo (`vcgencmd measure_temp`).

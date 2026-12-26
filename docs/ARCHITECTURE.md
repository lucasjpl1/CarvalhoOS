# Arquitetura — CarvalhoOS

Console retrô personalizado para a sala de espera da Barbearia Carvalho (`barbeariacarvalho.com.br`), com o monograma oficial "C" com folhas de carvalho em PNG transparente.

## Hardware alvo
Raspberry Pi 4 (GPU VideoCore VI, OpenGL ES 3.1).

* Overclock seguro com dissipador + cooler ativo (CPU ~2.0 GHz, GPU 600–750 MHz).
* SSD via USB 3.0 recomendado para reduzir tempo de boot e carregamento.
* Botão físico de Power/Reset seguro via GPIO (pinos 5 e 6 ou script Python/systemd).

## Escopo de emulação

| Desempenho | Sistemas |
| --- | --- |
| 100% fluido | Atari, NES, SNES, Mega Drive, Game Boy (GB/GBC/GBA), Fliperamas (MAME/FBA), PlayStation 1 |
| Muito bom (85–95%) | Nintendo 64, Dreamcast, Nintendo DS |
| Bom (70–85%) | PSP (jogos pesados exigem frameskip) |
| Fora de escopo | PlayStation 2 e GameCube (inviáveis no Pi 4) |

## Sistema operacional
Base pronta, separada da camada de customização versionada neste repositório: `/boot`, temas XML do EmulationStation, mapeamentos de controle, scripts de GPIO/power e `retroarch.cfg`.

**Decisão:** RetroPie sobre Raspberry Pi OS Lite 64-bit (Legacy, Debian 12 "Bookworm"). O RetroPie roda sobre um Linux comum com `systemd`, o que permite o modo quiosque descrito em `UI_RULES.md`. A Bookworm é a versão mais recente com pacotes prontos do RetroPie. Ver [INSTALACAO.md](INSTALACAO.md).

## Boot limpo e animação
* `/boot/config.txt`: `disable_splash=1` (remove a tela arco-íris).
* `/boot/cmdline.txt` (linha única): acrescentar `console=tty3 loglevel=3 quiet splash logo.nologo vt.global_cursor_default=0`. Preservar os parâmetros existentes, como `root=`: sem eles o Pi não inicia.
* `~/.hushlogin` para ocultar o texto de login.
* Vídeo de boot em `.mp4` (H.264, 720p/1080p, 8–15s) com o monograma 3D pré-renderizado.

Nas versões do Raspberry Pi OS a partir do Bookworm, esses arquivos ficam em `/boot/firmware/`.

## Fluxo de versionamento
* `main`: estável.
* `dev`: integração.
* `feat/*`, `fix/*`, `design/*`: branches curtas.
* Tags semânticas (`v1.0.0`).
* Deploy e rollback via `rsync`/SSH.

# Arquitetura — CarvalhoOS

Console retrô personalizado para a sala de espera da Barbearia Carvalho (`barbeariacarvalho.com.br`), com o monograma oficial "C" com folhas de carvalho em PNG transparente.

> **Status:** hoje o repositório contém o boot limpo com a abertura arcade, o instalador de emuladores e jogos livres, o tema do menu, o pendrive de jogos, a memória comprimida, o modo quiosque, os testes e a documentação. Os itens marcados como *planejado* ainda não existem aqui.

## Hardware alvo
Raspberry Pi 4 com 1 GB de RAM (GPU VideoCore VI, OpenGL ES 3.1).

* *Planejado:* overclock seguro com dissipador + cooler ativo (CPU ~2.0 GHz, GPU 600–750 MHz).
* SSD via USB 3.0 recomendado para reduzir tempo de boot e carregamento.
* *Planejado:* botão físico de Power/Reset seguro via GPIO (pinos 5 e 6 ou script Python/systemd).

## Escopo de emulação

| Desempenho | Sistemas |
| --- | --- |
| 100% fluido | Atari, NES, SNES, Mega Drive, Game Boy (GB/GBC/GBA), Fliperamas (MAME/FBA), PlayStation 1 |
| Muito bom (85–95%) | Nintendo 64, Dreamcast, Nintendo DS |
| Bom (70–85%) | PSP (jogos pesados exigem frameskip) |
| Fora de escopo | PlayStation 2 e GameCube (inviáveis no Pi 4) |

## Sistema operacional
Base pronta, separada da camada de customização versionada neste repositório:

* **Existe:** tudo o que o `scripts/instalar-tudo.sh` aplica: boot, emuladores, tema, pendrive, memória e modo quiosque, com reinício automático do menu.
* **Planejado:** mapeamentos de controle, scripts de GPIO/power e OverlayFS.

**Decisão:** RetroPie sobre Raspberry Pi OS Lite 64-bit (Legacy, Debian 12 "Bookworm"). O RetroPie roda sobre um Linux comum com `systemd`, o que permite o [modo quiosque](QUIOSQUE.md). A Bookworm é a versão mais recente com pacotes prontos do RetroPie. Ver [INSTALACAO.md](INSTALACAO.md).

## Boot limpo e animação
Na Bookworm, os arquivos de boot ficam em `/boot/firmware/`; em versões anteriores, em `/boot/`. O script aceita os dois.

* `/boot/firmware/config.txt`: `disable_splash=1` (remove a tela arco-íris).
* `/boot/firmware/cmdline.txt` (linha única): acrescentar `console=tty3 quiet loglevel=3 splash logo.nologo vt.global_cursor_default=0 plymouth.enable=0`. A ordem importa: `quiet` redefine o `loglevel` para 4, então `loglevel=3` vem depois. Preservar os parâmetros existentes, como `root=`: sem eles o Pi não inicia.
* `~/.hushlogin` para ocultar o texto de login.
* Abertura arcade em C++ (`system/boot/arcade/`), desenhada em tempo real direto na tela, por 10 s. Um complemento do `asplashscreen.service` chama `system/boot/abertura.sh` no lugar do script do RetroPie, sem editar os arquivos dele.
* Vídeo do monograma 3D em `.mp4` (H.264, 720p/1080p, 8–15s) como reserva: toca se a abertura arcade falhar, ou sempre, com `instalar-boot.sh --video`.

## Fluxo de versionamento
* `main`: estável.
* `dev`: integração.
* `feat/*`, `fix/*`, `design/*`: branches curtas.
* *Planejado:* tags semânticas (`v1.0.0`).
* *Planejado:* deploy e rollback via `rsync`/SSH.

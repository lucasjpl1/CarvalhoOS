# Abertura arcade em C++ (experimental)

> **Status:** protótipo opcional. O boot do CarvalhoOS continua sendo o vídeo do logo 3D. Nada aqui é instalado pelo `scripts/instalar-boot.sh`, e nada foi testado em um Raspberry Pi real.

Animação original no estilo fliperama: uma bolota barbeira corre e pula tufos de cabelo, e folhas douradas formam o "C" da Carvalho. Dura 10 s e é desenhada em tempo real, sem GPU, sem ambiente gráfico e sem som.

![Quadros da abertura](previa.png)

Prévia em vídeo: [arcade.mp4](arcade.mp4) (30 fps).

## Arquivos
| Arquivo | O que é |
| --- | --- |
| `arcade.cpp`, `logo.h` | A animação. Desenha em 480x270 e amplia por número inteiro (4x em 1080p) |
| `arcade.mp4`, `previa.png` | Prévia, gerada a partir dos quadros do próprio programa |
| `medir.cpp`, `comparar.sh` | Medição contra o vídeo atual |
| `ferramentas/` | Geram `logo.h` (PowerShell, no Windows) e `arcade.mp4` (Blender) |

## Compilar
No Debian ou Raspberry Pi OS, com `g++`, `pkg-config` e `libdrm-dev`:

```bash
cd experimentos/arcade
g++ -std=c++17 -O2 -Wall -Wextra arcade.cpp $(pkg-config --cflags --libs libdrm) -o arcade
g++ -std=c++17 -O2 -Wall -Wextra medir.cpp -o medir
```

## Ver
O programa precisa da tela inteira. Feche o menu e rode por SSH, com um usuário do grupo `video`:

```bash
sudo systemctl stop getty@tty1
./arcade --fps 60
sudo systemctl start getty@tty1
```

Opções: `--fps 1-120`, `--seg 4-60` (duração) e `--quadros PASTA` (grava os quadros em BMP, sem usar a tela).

## Medir
```bash
sudo ./comparar.sh 3
```

Toca, com cache frio e em ordem intercalada, o vídeo atual, esta abertura em MP4 e a versão em C++ a 30 e 60 fps. O tocador padrão é o `mpv`; `PLAYER` e `NOME` trocam o comando e o nome do processo. Uma linha `INVÁLIDO` indica que o tocador falhou. Se a tela não for encontrada, informe a placa:

```bash
sudo PLAYER="mpv --no-config --vo=drm --drm-device=/dev/dri/card0 --no-audio --no-input-terminal" ./comparar.sh 3
```

## Refazer a prévia
```bash
mkdir quadros && ./arcade --quadros quadros --fps 30
blender -b -P ferramentas/mp4.py -- quadros
```

## Resultados na VM (26/12/2026)
Hyper-V no PC, Debian 12, 4 vCPU, 1920x1080, vídeo tocado pelo `mpv`. Faixa das repetições.

**Só a abertura, 5 repetições, cache frio:**

| | Vídeo atual | Esta abertura em MP4 | C++ 30 fps | C++ 60 fps |
| --- | --- | --- | --- | --- |
| Primeira imagem | 0,59 a 0,69 s | 0,58 a 0,93 s | 0,02 s | 0,02 a 0,03 s |
| CPU por abertura | 6,0 a 6,4 s | 5,7 a 6,1 s | 0,45 a 0,49 s | 0,89 a 0,92 s |
| Memória de pico | 123 a 125 MB | 122 a 125 MB | 3,7 MB | 3,7 a 3,8 MB |
| Quadros perdidos | 0 | 0 | 0 | 0 |

**Boot inteiro, 3 repetições, contado de fora da VM (precisão de cerca de 0,4 s):**

| | Vídeo atual | C++ 60 fps |
| --- | --- | --- |
| Primeira imagem da abertura | 6,2 a 6,7 s | 4,6 a 5,5 s |
| Menu na tela | 17,4 a 18,1 s | 15,7 a 16,5 s |

O custo do vídeo vem do tocador, não do desenho: a mesma animação em MP4 pesa quase igual ao vídeo do logo.

## Limitações
* **A VM não prevê o resultado no Pi.** Ela decodifica o vídeo por CPU, e o Pi 4 tem [decodificador H.264 em hardware até 1080p60](https://datasheets.raspberrypi.com/rpi4/raspberry-pi-4-product-brief.pdf). O RetroPie também usa outro tocador (VLC). A vantagem em CPU pode encolher bastante. Já o C++ roda em um processador mais fraco e escreve cerca de 8 MB por quadro na memória.
* **Falta medir no Pi 4:** abertura, CPU, quadros perdidos a 60 fps em 1080p, comportamento em TV 4K e o encontro com o menu.
* A TV é usada no modo que ela indica como preferido, sem escolher outro. Se ele não for de 60 Hz, a cadência pode ficar irregular.
* Precisa de tela de pelo menos 480x270. Fora de múltiplos desse tamanho, sobram bordas pretas. Testado em 1920x1080 e 1024x768; em 640x480 rodou, mas a imagem não foi conferida.
* Só uma tela, sem som, e o programa precisa ser compilado no aparelho.

## Para virar o boot de verdade
Só depois da medição no Pi. Faltaria o instalador compilar e instalar o programa, chamá-lo no lugar do vídeo e desfazer isso, com os mesmos testes do boot atual.

# Modo quiosque

> **Status:** testado em máquina virtual, com teclado. **Falta validar no Raspberry Pi**, com controle.

O cliente escolhe um jogo, joga e volta ao menu, mas não muda ajustes, não desliga e não chega ao terminal.

Ligue por último, com os jogos, o tema e **o controle já configurados**:

```bash
sudo bash ~/CarvalhoOS/scripts/instalar-quiosque.sh
sudo reboot
```

## O que acontece sozinho
* **Menu parado por 2 minutos:** entra a tela de descanso, com a Bolota barbeira, o "C" da Carvalho e "FREE PLAY • APERTE START". Qualquer botão volta ao menu.
* **Memória no fim:** o jogo é fechado na hora e o menu volta, para o console não travar.
* **Jogo parado por 10 minutos:** o jogo fecha e o menu volta. O jogo recebe um pedido para sair antes de ser encerrado, mas o que não foi salvo na partida se perde.

Um analógico gasto, que treme sozinho, não conta como alguém jogando. Na dúvida o jogo fica aberto: se nenhum controle pode ser lido, ou se outro programa o usa com exclusividade.

Os tempos estão em `scripts/instalar-quiosque.sh`: `ScreenSaverTime` (em milésimos de segundo) e o `600` de `CHAMADA` (em segundos).

### Refazer o vídeo de descanso
As imagens vêm de `system/descanso/descanso.cpp`, que reaproveita as peças da [abertura](../system/boot/arcade/README.md). No Debian, com `g++`, `pkg-config` e `libdrm-dev`; o segundo passo usa o Blender:

```bash
cd system/descanso && mkdir /tmp/quadros
g++ -std=c++17 -O2 descanso.cpp $(pkg-config --cflags --libs libdrm) -o /tmp/descanso && /tmp/descanso /tmp/quadros
blender -b -P ../boot/arcade/ferramentas/mp4.py -- /tmp/quadros descanso.mp4 2
```

## Manutenção
O controle não destrava o quiosque. Deixe o **SSH ativo** antes de ligar e, de outro computador na mesma rede:

* **Destravar:** `sudo bash ~/CarvalhoOS/scripts/instalar-quiosque.sh --desfazer` e depois `sudo reboot`. Cada ajuste volta ao que era; o que você mudou depois é mantido.
* **Desligar:** `sudo poweroff`.

## O que fica travado
| Tentativa | Resultado |
| --- | --- |
| Start ou Select no menu | Nada acontece |
| Senha padrão do menu, que é pública | Nada acontece |
| F4 no teclado, ou falha do menu | O menu reabre sozinho |
| Apertar botões enquanto o jogo abre | O jogo abre normalmente |
| Menu durante o jogo (RetroArch) | Só Continuar, Reiniciar e Fechar, que volta à lista de jogos |
| Ctrl+C, Ctrl+Alt+F2 e Ctrl+Alt+Del | Nada acontece |

Voltando mais uma tela no menu durante o jogo, "Configurações" ainda aparece, porque o RetroArch 1.19.1 não permite escondê-la, mas abre vazia.

## Limites
* **SuperTux e SuperTuxKart** têm menus próprios, que não são travados. Sair deles volta ao menu.
* **Outros emuladores fora do RetroArch**, como o PPSSPP, também têm menu próprio e ainda não foram testados.
* **Trocar de controle** exige destravar antes, para configurar o novo.

## Ainda não feito
Gesto secreto no controle, volume máximo e proteção do cartão contra corte de energia (OverlayFS). Até lá, desligue por SSH: puxar da tomada pode corromper o cartão.

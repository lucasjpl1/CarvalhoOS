# Guia: do zero ao console funcionando

> **Status:** o processo foi ensaiado em máquina virtual com 1 GB de RAM. **Nada foi testado em um Raspberry Pi real.**

## 1. O que ter em mãos
- [ ] Raspberry Pi 4 (1 GB)
- [ ] Fonte USB-C de 5,1 V e 3 A, de boa qualidade. Fonte fraca causa travamentos.
- [ ] Dissipador com ventoinha
- [ ] Cartão microSD A2 de 64 GB ou mais
- [ ] Cabo micro-HDMI para HDMI e a TV
- [ ] Um ou dois controles USB
- [ ] Internet, por cabo ou Wi-Fi
- [ ] Um computador com leitor de cartão
- [ ] Um pendrive FAT32 ou exFAT só para os jogos

## 2. Gravar o cartão
No [Raspberry Pi Imager](https://www.raspberrypi.com/software/):

1. Dispositivo: **Raspberry Pi 4**.
2. Sistema: **Raspberry Pi OS (Other) → Raspberry Pi OS (Legacy, 64-bit) Lite**. A versão atual não serve: o RetroPie só tem pacotes prontos até esta.
3. Em editar configurações: usuário `pi`, uma senha sua, o Wi-Fi e, em Serviços, **ativar SSH**.
4. Grave, coloque no Pi, conecte a TV e o controle e ligue.

## 3. Instalar
No computador, abra o PowerShell e entre no Pi. A senha é a que você criou:

```bash
ssh pi@raspberrypi.local
```

Depois, já dentro do Pi:

```bash
sudo apt update && sudo apt install -y git
git clone -b dev https://github.com/lucasjpl1/CarvalhoOS.git ~/CarvalhoOS
sudo bash ~/CarvalhoOS/scripts/instalar-tudo.sh
```

Se a internet cair ou algo parar, rode a última linha de novo: ela pula o que já está pronto.

### Controle
O quiosque impede mudar o controle, por isso ele vem antes:

1. `sudo reboot`
2. Na TV, segure um botão do controle e siga a tela. Quando ela pedir **Hotkey**, use o **Select**.
3. Entre de novo por SSH e repita `sudo bash ~/CarvalhoOS/scripts/instalar-tudo.sh`. Agora ele liga o quiosque.
4. `sudo reboot`

## 4. Colocar jogos e BIOS
### Só na primeira vez
Com o pendrive no Pi, por SSH:

```bash
sudo bash ~/CarvalhoOS/scripts/instalar-pendrive.sh --preparar
```

Isso cria as pastas e uma chave no pendrive, sem apagar o que já está nele. Pendrive sem a chave é ignorado, então um cliente não instala nada.

### Sempre que quiser
1. No computador, abra a pasta `CarvalhoOS` do pendrive.
2. Coloque cada jogo em `Jogos`, na pasta do console: `Super Nintendo`, `Fliperama`, `PlayStation`…
3. Coloque as BIOS em `BIOS`. **O nome do arquivo não importa**, com exceção de `dc_flash.bin` e `neogeo.zip`: as outras são reconhecidas pelo conteúdo.
4. Espete no console ligado. Quando o menu fechar e abrir de novo, acabou.
5. O `RELATORIO.txt` no pendrive diz o que entrou, o que foi recusado e por quê, quais BIOS faltam e quais jogos do catálogo faltam.

Para a imagem aparecer no menu, coloque ao lado do jogo um PNG ou JPG com o mesmo nome, de até 1280 x 1280.

O CarvalhoOS não traz nem indica onde baixar jogos comerciais ou BIOS. Use só o que você tem o direito de usar, lembrando que ter o cartucho não garante o direito de oferecê-lo ao público em um comércio.

### BIOS
| Console | Arquivo | Precisa? |
|---|---|---|
| Neo Geo | `neogeo.zip` | Sim |
| Sega CD | `bios_CD_U.bin`, `bios_CD_E.bin`, `bios_CD_J.bin` | Sim, a da região do jogo |
| PC Engine CD | `syscard3.pce` | Só para jogos em CD |
| PlayStation | Uma entre `scph1001`, `scph5501`, `scph7001` e `scph101` `.bin` | Recomendada: sem ela, alguns jogos falham |
| Dreamcast | `dc_boot.bin`, `dc_flash.bin` | Recomendada |
| Game Boy Advance | `gba_bios.bin` | Opcional |

Os outros consoles não usam BIOS.

## 5. O que esperar com 1 GB de RAM
Medido na máquina virtual com 1 GB:

| Situação | Memória livre |
|---|---|
| Menu | de 370 a 510 MB |
| Jogo no RetroArch (2048, Game Boy) | de 310 a 430 MB |
| SuperTux | cerca de 400 MB |
| SuperTuxKart, só na tela inicial | cerca de 210 MB |

No Pi sobra menos, porque o vídeo usa a mesma memória. Por isso:

* **SuperTuxKart não é instalado** em aparelhos com menos de 2 GB.
* **Memória comprimida (zram)** fica ligada e dá uma folga sem gastar o cartão.
* **Se um jogo esgotar a memória**, ele é fechado e o menu volta, em vez de o console travar. Isso foi provocado duas vezes na máquina virtual, e o menu voltou nas duas. O `conferir-console.sh` mostra se isso aconteceu.

| Grupo | Expectativa, **a confirmar no Pi** |
|---|---|
| Atari, NES, SNES, Mega Drive, Master System, Game Boy, GBA, PC Engine, Neo Geo Pocket | Tranquilo |
| Fliperama, Neo Geo e PlayStation | Tranquilo na maioria. Testar os Neo Geo maiores, como KOF 2002 e Garou |
| Nintendo 64, Dreamcast e PSP | Jogo a jogo. O limite costuma ser o processador, não a memória |

Prefira discos em `.chd`: ocupam menos espaço e carregam mais rápido.

## 6. Conferir
```bash
bash ~/CarvalhoOS/scripts/conferir-console.sh
```

Mostra com `[ok]`, `[FALTA]` ou `[ver]`: memória, cartão, temperatura, fonte, menu, controle, quiosque, emuladores, BIOS e jogos.

Depois, na TV:

- [ ] A abertura toca inteira e o menu aparece sem texto do Linux.
- [ ] Os cards dos consoles e os textos dão para ler a 2,5 m.
- [ ] Um jogo de cada console abre, tem som, responde ao controle e volta ao menu.
- [ ] Em jogo do RetroArch, Select + X (o botão de cima) abre o menu com Continuar, Reiniciar e Fechar, e Select + Start sai.
- [ ] Depois de 2 minutos parado, entra a tela de descanso, e qualquer botão volta.
- [ ] Um jogo largado fecha sozinho em 10 minutos.
- [ ] Depois de 30 minutos de jogo, a temperatura está abaixo de 80 °C.
- [ ] O console aguenta um dia inteiro ligado.

## 7. No dia a dia
* **Desligar:** por SSH, `sudo poweroff`. Puxar da tomada pode corromper o cartão. O botão de desligar ainda será feito.
* **Mudar ajustes ou trocar de controle:** [desligue o quiosque](QUIOSQUE.md#manutenção) antes.
* **Cópia de segurança:** com tudo pronto e testado, faça uma imagem do cartão no computador. Se ele estragar, basta gravar em outro.

## Se der errado
| Problema | O que fazer |
|---|---|
| Pendrive não faz nada | Veja se ele é FAT32 ou exFAT e se o `chave.txt` está na pasta `CarvalhoOS`. O motivo aparece em `journalctl -b -u 'carvalho-pendrive@*'` |
| Jogo de fliperama não abre | O `.zip` precisa ser da versão que o emulador espera, com o nome original |
| Jogo fecha sozinho | Rode o `conferir-console.sh`: ele avisa quando foi falta de memória |
| Raio amarelo na tela, ou lentidão | Fonte fraca |
| Problemas na abertura ou para iniciar | Veja [Instalação](INSTALACAO.md#se-algo-der-errado) |

# Instalação no Raspberry Pi 4

## 1. Gravar o sistema
No Raspberry Pi Imager, escolha **Raspberry Pi OS (Legacy, 64-bit) Lite**, baseado no Debian 12 "Bookworm".

Não use a versão atual (Trixie): o RetroPie só oferece pacotes prontos até a Bookworm, e na Trixie os emuladores precisam ser compilados no próprio Pi.

Nas configurações do Imager, defina usuário, senha e Wi-Fi e ative o SSH. O SSH é a sua porta de manutenção quando o console estiver sem terminal visível.

## 2. Instalar o RetroPie
Por SSH, no Pi:

```bash
sudo apt update && sudo apt full-upgrade -y
sudo apt install -y git
git clone --depth=1 https://github.com/RetroPie/RetroPie-Setup.git ~/RetroPie-Setup
cd ~/RetroPie-Setup
sudo ./retropie_packages.sh setup basic_install
sudo ./retropie_packages.sh autostart enable
sudo reboot
```

Confirme que o EmulationStation abre antes de seguir.

## 3. Aplicar o boot do CarvalhoOS

```bash
git clone https://github.com/lucasjpl1/CarvalhoOS.git ~/CarvalhoOS
sudo bash ~/CarvalhoOS/scripts/instalar-boot.sh
sudo reboot
```

O script pode ser executado de novo sem problema, por exemplo depois de trocar o vídeo. Ele:

* acrescenta os parâmetros de boot silencioso ao `cmdline.txt`, preservando os existentes;
* desliga a tela arco-íris no `config.txt`;
* define `boot-splash.mp4` como vídeo de abertura e espera ele terminar antes de abrir o menu;
* esconde os textos do login automático.

## 4. Conferir
- [ ] Nenhum texto do Linux aparece entre ligar e o menu.
- [ ] O vídeo toca inteiro, sem travar nem ser cortado.
- [ ] `systemd-analyze` abaixo de 25 s.

## Se algo der errado
Por SSH:

```bash
sudo bash ~/CarvalhoOS/scripts/instalar-boot.sh --desfazer
sudo reboot
```

Se o Pi não iniciar, coloque o cartão no computador e, na partição de boot, substitua `cmdline.txt` e `config.txt` pelas cópias terminadas em `.carvalho.bak`.

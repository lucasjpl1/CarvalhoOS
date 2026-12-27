# Instalação no Raspberry Pi 4

> **Status:** testado só em máquina virtual (Debian 12, com mpv no lugar do VLC) e em testes simulados. **Ainda não validado em um Raspberry Pi real.** Falta conferir no Pi: o vídeo tocando no VLC, a tela arco-íris (`config.txt`), o tempo real de boot e o corte de energia com o cartão SD.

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
git clone -b dev https://github.com/lucasjpl1/CarvalhoOS.git ~/CarvalhoOS
sudo bash ~/CarvalhoOS/scripts/instalar-boot.sh
sudo reboot
```

O `-b dev` é necessário enquanto os scripts não estiverem na `main`. Depois do merge de `dev` em `main`, ele sai do comando.

O script pode ser executado de novo sem problema, por exemplo depois de trocar o vídeo. Ele:

* acrescenta os parâmetros de boot silencioso ao `cmdline.txt`, preservando os existentes;
* desliga a tela arco-íris no `config.txt`;
* define `boot-splash.mp4` como vídeo de abertura e espera ele terminar antes de abrir o menu;
* esconde os textos do login automático;
* faz os avisos de abertura do menu saírem em preto sobre preto. Eles não vão para um arquivo de log.

### Depois de mudar o início automático
* **Reativou o autostart no RetroPie?** Ele volta a gravar a linha simples do menu, e os avisos reaparecem. Execute o `instalar-boot.sh` de novo.
* **Quer exigir login no console?** Execute antes o script com `--desfazer`, porque ele configura o login automático. Depois mude a opção no `raspi-config`. Instalar de novo reativa o login automático.

## 4. Conferir
- [ ] Nenhum texto do Linux aparece entre ligar e o menu.
- [ ] O vídeo toca inteiro, sem travar nem ser cortado.
- [ ] `systemd-analyze` abaixo de 25 s (meta do projeto). Ele não conta a espera do vídeo.
- [ ] Tempo total entre ligar o Pi e o menu aparecer, medido com cronômetro e anotado.

## Se algo der errado
Por SSH:

```bash
sudo bash ~/CarvalhoOS/scripts/instalar-boot.sh --desfazer
sudo reboot
```

O `--desfazer` remove só o que o script acrescentou e devolve o que ele tirou. Mudanças feitas depois por você nos arquivos de boot são mantidas.

Se ninguém editou o `cmdline.txt` depois da instalação, ele volta idêntico ao original. Se alguém editou, as opções voltam, mas talvez em outra ordem, e o script avisa. Nesse caso, confira a ordem dos `console=`: o último é o principal.

### Registro perdido
O script guarda em `/var/lib/carvalhoos` o que mudou do boot original. Se essa pasta sumir ou ficar incompleta, ele se recusa a instalar e a desfazer, porque não tem como saber qual era o original. Para resolver à mão, por SSH:

1. No `/boot/firmware/cmdline.txt`, apague `console=tty3 quiet loglevel=3 splash logo.nologo vt.global_cursor_default=0 plymouth.enable=0` e recoloque o console que você usava. O padrão do Raspberry Pi OS é `console=tty1`. Mantenha o resto em uma única linha, principalmente `root=`.
2. No `/boot/firmware/config.txt`, apague as linhas entre `# >>> CarvalhoOS` e `# <<< CarvalhoOS`, incluindo essas duas.
3. Apague `/etc/profile.d/04-carvalho-splash.sh` e `/etc/systemd/system/getty@tty1.service.d/carvalho.conf`.
4. No `/etc/splashscreen.list`, troque a linha que termina em `carvalho-boot.mp4` pela abertura que você usava. A padrão do RetroPie é `/opt/retropie/supplementary/splashscreen/retropie-default.png`.
5. No `/opt/retropie/configs/all/autostart.sh`, troque a linha que contém `emulationstation` por `emulationstation #auto`.
6. Apague `~/RetroPie/splashscreens/carvalho-boot.mp4`. Se quiser de volta as mensagens de login no console, apague também `~/.hushlogin`.
7. Apague o que restar do registro: `sudo rm -rf /var/lib/carvalhoos`.

Depois disso o script volta a funcionar.

### Execução interrompida
Se a instalação ou o `--desfazer` parar no meio, rode o comando de novo: ele continua de onde parou. A exceção é quando o `cmdline.txt` foi editado depois da parada e não dá mais para saber se ele já tinha voltado ao original. Aí o script recusa e não altera nada. Para resolver, por SSH:

1. Veja a linha original com `sudo cat /var/lib/carvalhoos/cmdline.voltando`. Se esse arquivo não existir, use `cmdline.original`, na mesma pasta. Se nenhum dos dois existir, siga "Registro perdido".
2. Copie essa linha para o `/boot/firmware/cmdline.txt`, em uma única linha. Confira se o `root=` é o que o Pi usa hoje.
3. Rode `sudo bash ~/CarvalhoOS/scripts/instalar-boot.sh --desfazer`.
4. Refaça no `cmdline.txt` as mudanças que você tinha feito.

### O Pi não inicia
Coloque o cartão no computador e edite, na partição de boot:

* `cmdline.txt`: troque `console=tty3` por `console=tty1` e apague `quiet loglevel=3 splash logo.nologo vt.global_cursor_default=0 plymouth.enable=0`. Mantenha o resto, principalmente `root=`, tudo em uma única linha.
* `config.txt`: apague o bloco entre `# >>> CarvalhoOS` e `# <<< CarvalhoOS`, incluindo essas duas linhas.

# Tema do menu

> **Status:** visto em máquina virtual, com teclado. **Falta validar no Raspberry Pi:** leitura na TV a 2,5 m, controle físico e fluidez.

Visual da Barbearia Carvalho para o menu do RetroPie (EmulationStation), seguindo as [Regras de UI](UI_RULES.md).

```bash
sudo bash ~/CarvalhoOS/scripts/instalar-tema.sh
sudo reboot
```

Para voltar ao tema que estava antes: `sudo bash ~/CarvalhoOS/scripts/instalar-tema.sh --desfazer`.

O instalador também cria a ficha dos [jogos livres](JOGOS.md): nome, imagem, número de jogadores e texto em português. Se um console já tem a sua lista de jogos (`gamelist.xml`), ela é mantida.

## Diferenças para as regras
O menu do RetroPie não permite tudo o que está nas regras:

* **Número de jogadores:** aparece abaixo da imagem, não como selo ao lado de cada nome.
* **Contador `1 / 24`:** não existe no menu.
* **Quantidade de jogos por console:** o menu só a mostra em inglês. O tema usa a própria contagem, refeita quando o console liga, com o quiosque, ou quando entra jogo pelo pendrive.
* **Menu de opções (Start):** só existe em inglês. O [modo quiosque](QUIOSQUE.md) o bloqueia.
* **Tela de descanso:** faz parte do [modo quiosque](QUIOSQUE.md).
* **Menu durante o jogo:** é o do RetroArch, em português e nas cores da Barbearia, com Continuar, Reiniciar e Fechar. Título, letras e a tela cheia são dele: não dá para pôr o logo nem "Sair para o Menu".

Jogo sem imagem mostra o monograma "C" dentro da moldura.

## Mudar o desenho
* Posições, cores e tamanhos: `system/tema/carvalho/theme.xml`. Os tamanhos são em pixels de uma tela 1920 x 1080, menos o `logoSize`, que é fração da tela.
* Desenho dos consoles: `system/tema/consoles.js`.
* Menu durante o jogo: `system/quiosque/menu-do-jogo.cfg`.
* Molduras, rodapés, selos e nomes dos consoles: edite `system/tema/gerar.js` e rode `node system/tema/gerar.js`.

## Licenças
A arte é própria. As fontes são livres e as licenças estão em `system/tema/carvalho/fontes`: Playfair Display, Inter e Silkscreen, todas OFL, do Google Fonts. As telas em `system/fichas/telas` são capturas dos jogos livres e seguem a licença de cada um, com os endereços em [Jogos](JOGOS.md).

O tema Carbon, que vem com o RetroPie, é CC BY-NC-SA: não permite uso comercial.

# Direção de arte da UI

> **Status:** direção de design. O [tema do menu](TEMA.md) já usa a paleta do `UI_RULES.md`; a Bolota barbeira aparece na abertura e na tela de descanso. O protótipo é uma referência visual, não a UI instalada.

Complementa o [UI_RULES.md](UI_RULES.md), que continua valendo para telas, medidas, navegação e modo quiosque.

## Identidade de partida
O site [barbeariacarvalho.com.br](https://barbeariacarvalho.com.br) (Araçoiaba da Serra) usa monograma claro, dourado/tan, fundo escuro e verde-oliva. O protótipo combina com ele na paleta principal. O vermelho não vem do site: é acento arcade.

| Papel | Site (CSS, dez/2026) | `UI_RULES.md` |
| --- | --- | --- |
| Fundo | `#262001` | `#121212` / `#181818` |
| Dourado | `#A68549` | `#C5A059` / `#D4AF37` |
| Verde | `#736F36` (oliva) | `#16221C` (musgo escuro) |
| Acento arcade | não usa | `#B83A2D` |

Os tons são da mesma família, mas não idênticos. **Em aberto:** manter os do `UI_RULES.md` ou aproximar do site, principalmente o verde.

**Contraste calculado:** sobre `#121212`, o creme (15,7:1) e os dourados (7,6:1 e 5,4:1) servem para texto. O oliva do site (3,6:1) e o vermelho (3,3:1) ficam abaixo de 4,5:1, então são cores de fundo, borda ou selo com texto creme por cima. O cálculo não substitui o teste na TV.

## Personagens
Explorar antropomorfismo com linguagem de personagem de fliperama: silhueta forte, poucas cores, pose e expressão legíveis de longe, animação curta em loop.

Referências indicadas:
* **Dotzinho:** personagem mascote.
* **Grok boot:** animação de abertura.
* **[Retro Gaming Club | Logo & Brand Identity](https://www.behance.net/gallery/259303855/Retro-Gaming-Club-Logo-Brand-Identity)**, de Lidiia Dudnik (Behance): linguagem de personagem pixel/arcade. Só inspiração: não copiar a arte nem a paleta.

**Em aberto:** anexar imagens ou links do Dotzinho e do Grok boot e anotar o que interessa em cada referência (forma, movimento, ritmo ou humor).

### Regras
* **Arte original.** As referências orientam o espírito, não o desenho. Não copiar personagem, traço, pose característica, nome, logotipo ou animação delas, nem de personagens de jogos.
* **A identidade Carvalho vem primeiro.** O personagem nasce de elementos da marca (folha de carvalho, bolota, ferramentas de barbearia) e usa a paleta oficial.
* **O monograma "C" não muda.** Não ganha rosto, braços nem deformação; o personagem convive com ele.
* **Vermelho só como acento**, em selos e na ação principal.
* **O personagem não disputa atenção com a escolha do jogo.** Lugares naturais: abertura, tela de descanso, carregamento e lista vazia.

### Ideias para explorar
* Bolota barbeira, com a cúpula da bolota como cabelo ou boina.
* Folha de carvalho com bigode, usando os recortes da folha como silhueta.
* Poste de barbeiro nas cores da marca, como personagem secundário.

## Precisa de teste antes de aprovar
- [ ] Legibilidade na TV a 2,5 m, com a iluminação real da barbearia: textos, foco e personagem.
- [ ] Navegação completa com o controle físico.
- [ ] Desempenho das animações no Raspberry Pi 4.
- [ ] Reação de clientes: o personagem é entendido como da Carvalho?

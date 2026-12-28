# CarvalhoOS
Sistema Operacional personalizado - para jogos

Console retrô da sala de espera da Barbearia Carvalho, rodando em Raspberry Pi 4.

## Documentação
* **[Guia: do zero ao console funcionando](docs/GUIA.md)**: comece por aqui.
* [Arquitetura](docs/ARCHITECTURE.md): hardware, emulação, boot e fluxo de versionamento.
* [Instalação](docs/INSTALACAO.md): passo a passo no Raspberry Pi.
* [Jogos](docs/JOGOS.md): jogos livres, catálogo e emulador de cada console.
* [Tema do menu](docs/TEMA.md): o visual da Barbearia no RetroPie.
* [Modo quiosque](docs/QUIOSQUE.md): impede o cliente de sair do menu.
* [Regras de UI](docs/UI_RULES.md): identidade visual, telas, modo quiosque e QA.
* [Direção de arte da UI](docs/UI_DIRECAO.md): referências e personagens, ainda em estudo.
* [Assets](assets/README.md): estrutura e formato das imagens e vídeos.
* [Abertura arcade](system/boot/arcade/README.md): a animação do boot, em C++.

## Testes
```bash
bash tests/test-boot.sh
bash tests/test-jogos.sh
bash tests/test-tema.sh
bash tests/test-quiosque.sh
bash tests/test-pendrive.sh
```

## Licença
A [Apache-2.0](LICENSE) cobre o código e não concede direitos sobre o nome nem o logo da Barbearia Carvalho.

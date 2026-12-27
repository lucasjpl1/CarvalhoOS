# CarvalhoOS
Sistema Operacional personalizado - para jogos

Console retrô da sala de espera da Barbearia Carvalho, rodando em Raspberry Pi 4.

## Documentação
* [Arquitetura](docs/ARCHITECTURE.md): hardware, emulação, boot e fluxo de versionamento.
* [Instalação](docs/INSTALACAO.md): passo a passo no Raspberry Pi.
* [Regras de UI](docs/UI_RULES.md): identidade visual, telas, modo quiosque e QA.
* [Direção de arte da UI](docs/UI_DIRECAO.md): referências e personagens, ainda em estudo.
* [Assets](assets/README.md): estrutura e formato das imagens e vídeos.
* [Abertura arcade](experimentos/arcade/README.md): protótipo opcional em C++, fora do boot atual.

## Testes
```bash
bash tests/test-boot.sh
```

## Licença
A [Apache-2.0](LICENSE) cobre o código e não concede direitos sobre o nome nem o logo da Barbearia Carvalho.
